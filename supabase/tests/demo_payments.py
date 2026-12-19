"""Exercise Fuel Health migrations in a disposable PostgreSQL 15+ cluster.

Run with Python 3.10+ as a regular user. Put PostgreSQL tools on PATH or set
PG_BIN to their directory. No Supabase URL, existing database or SDK required.
"""
import json
import os
from pathlib import Path
import secrets
import shutil
import socket
import subprocess
import tempfile
from concurrent.futures import ThreadPoolExecutor
from uuid import uuid4

MIGRATIONS = Path(__file__).resolve().parents[1] / "migrations"
BIN = Path(os.environ.get("PG_BIN", Path(shutil.which("initdb") or "").parent))
FLAGS = getattr(subprocess, "CREATE_NO_WINDOW", 0)

# Minimal Supabase interfaces used by the two existing migrations.
BOOTSTRAP = """
create role anon nologin;
create role authenticated nologin;
create schema auth;
create table auth.users(id uuid primary key, email text, raw_user_meta_data jsonb);
create function auth.uid() returns uuid language sql stable as $$
  select nullif(current_setting('request.jwt.claim.sub', true), '')::uuid
$$;
grant usage on schema auth to anon, authenticated;
create schema storage;
create table storage.buckets(id text primary key, name text, public boolean,
  file_size_limit bigint, allowed_mime_types text[]);
create table storage.objects(bucket_id text, name text);
create function storage.foldername(text) returns text[] language sql as $$
  select string_to_array($1,'/')
$$;
alter default privileges in schema public grant all on tables to anon, authenticated;
alter default privileges in schema public grant execute on functions to anon, authenticated;
"""


def run(env, tool, *args, sql=None, error=None):
    exe = BIN / (tool + (".exe" if os.name == "nt" else ""))
    proc = subprocess.run([str(exe), *args], input=sql, capture_output=True,
                          encoding="utf8", errors="replace", env=env,
                          creationflags=FLAGS, timeout=60)
    if error and proc.returncode and error in proc.stderr:
        return error
    if proc.returncode or error:
        raise RuntimeError(f"{tool}: expected {error or 'success'}\n{proc.stderr}")
    return proc.stdout.strip()


def main():
    if not __debug__:
        raise RuntimeError("Run without -O so that assertions are enabled")
    env = {k: v for k, v in os.environ.items() if not k.upper().startswith("PG")}
    env.update(PGPASSWORD=secrets.token_hex(32), PGCLIENTENCODING="UTF8", LC_ALL="C")
    with socket.socket() as s:
        s.bind(("127.0.0.1", 0))
        port = str(s.getsockname()[1])
    base = Path(tempfile.gettempdir()).resolve()
    with tempfile.TemporaryDirectory(prefix="fuel-db-", dir=base) as folder:
        tmp = Path(folder).resolve()
        assert tmp.parent == base and tmp.name.startswith("fuel-db-")
        data = str(tmp / "data")
        pw = tmp / "pw"
        pw.write_text(env["PGPASSWORD"] + "\n", encoding="ascii")
        run(env, "initdb", "-D", data, "-U", "postgres", "--auth=scram-sha-256",
            "--no-locale", "-E", "UTF8", "--pwfile", str(pw))
        pw.unlink()
        # On Windows postgres can inherit pg_ctl's pipes and prevent EOF.
        ctl = BIN / ("pg_ctl.exe" if os.name == "nt" else "pg_ctl")
        try:
            with (tmp / "ctl.log").open("wb") as log:
                subprocess.run([str(ctl), "-D", data, "-l", str(tmp / "postgres.log"),
                                "-o", f"-h 127.0.0.1 -p {port}", "-w", "start"],
                               stdin=subprocess.DEVNULL, stdout=log, stderr=log,
                               creationflags=FLAGS, env=env, check=True, timeout=75)
            def db(sql, error=None):
                return run(env, "psql", "-XqAtw", "-v", "VERBOSITY=verbose", "-h", "127.0.0.1", "-p", port,
                           "-U", "postgres", "-d", "postgres", "-v", "ON_ERROR_STOP=1",
                           sql="set statement_timeout='10s';\n" + sql, error=error)

            db(BOOTSTRAP)
            for name in ("20261212120000_ironfuel_catalog_auth.sql",
                         "20261212171500_store_photos.sql",
                         "20261219000000_demo_payments.sql"):
                db((MIGRATIONS / name).read_text(encoding="utf8"))
                print("OK", name, flush=True)
            exercise(db)
        finally:
            if (tmp / "data/postmaster.pid").exists():
                run(env, "pg_ctl", "-D", data, "-m", "fast", "-w", "stop")
    print("Temporary PostgreSQL cluster removed.")


def session(user):
    return f"set role authenticated; set request.jwt.claim.sub='{user}'; "


def checkout(items, key):
    return f"select public.create_demo_order('{json.dumps(items)}', '{key}');"


def confirm(intent, key):
    return f"select public.confirm_demo_payment('{intent}', '{key}');"


def one(product_id, quantity=1):
    return [{"product_id": product_id, "quantity": quantity}]


def exercise(db):
    a, b, c = [uuid4() for _ in range(3)]
    for user in (a, b, c):
        db(f"insert into auth.users(id,email) values ('{user}','{user}@example.org');")
    alice, bob, carol = map(session, (a, b, c))
    assert db("select count(*) from public.products;") == "18"
    assert db("select count(*) from public.profiles;") == "3"
    key = uuid4()
    cart = one(1, 2) + one(4)
    request = checkout(cart, key)
    db("set role anon;" + request, "42501")
    db("set role authenticated;" + request, "authentication_required")
    db(alice + "select public.create_demo_order('[]', null);", "missing_idempotency_key")
    for invalid in [None, [], {}, [1], one(0), one(1, -1), one(1, 0), one(1, 100),
                    one(1, 1.5), one(1, "2"), one(1) * 2, one(1) * 51,
                    one(9223372036854775808), [dict(one(1)[0], price=1)]]:
        db(alice + checkout(invalid, key), "invalid_cart")
    db(alice + checkout(one(99999), key), "product_unavailable")
    db(alice + checkout(one(1, 25), key), "product_unavailable")
    assert db("select count(*) from public.wallets;") == "0"
    print("OK invalid orders, no partial data")

    order = json.loads(db(alice + request))
    intent = order["payment_intent_id"]
    lookup = f"select public.get_demo_payment('{intent}');"
    db("set role anon;" + lookup, "42501")
    db("set role anon;" + confirm(intent, uuid4()), "42501")
    db("set role authenticated;" + confirm(intent, uuid4()), "authentication_required")
    assert order["status"] == "pending_payment" and order["receipt_id"] is None
    assert order["amount_cents"] == 14188 and order["balance_cents"] == 842030
    assert order["currency"] == "USD" and order["card_last4"] == "8842"
    assert order["items"][0]["unit_price_cents"] == 5499
    assert json.loads(db(alice + checkout(cart[::-1], key))) == order
    db(alice + checkout(one(4), key), "idempotency_conflict")
    db(bob + lookup, "payment_not_found")
    db(bob + confirm(intent, uuid4()), "payment_not_found")
    db(alice + "update public.wallets set balance_cents=999999;", "42501")
    db(alice + "update public.orders set status='paid';", "42501")
    assert db("""select count(*) from pg_class where relnamespace='public'::regnamespace
      and relname in ('wallets','orders','order_items','payment_intents',
                      'wallet_transactions','receipts') and relrowsecurity
      and not has_table_privilege('authenticated',oid,'INSERT,UPDATE,DELETE,TRUNCATE')
      and not has_table_privilege('anon',oid,'SELECT,INSERT,UPDATE,DELETE,TRUNCATE');""") == "6"
    print("OK server pricing, idempotent creation, permissions")

    pay_key = uuid4()
    pay = confirm(intent, pay_key)
    db(alice + f"select public.confirm_demo_payment('{intent}', null);",
       "missing_idempotency_key")
    # Force the very last write to fail, after the debit and inventory update.
    db("alter table public.receipts add constraint fail_test check (false);")
    db(alice + pay, "fail_test")
    db("alter table public.receipts drop constraint fail_test;")
    assert json.loads(db(alice + lookup)) == order
    assert db("select stock from public.products where id=1;") == "24"
    assert db("select count(*) from public.wallet_transactions;") == "0"
    assert db("select count(*) from public.receipts;") == "0"
    assert db("select stock from public.products where id=4;") == "32"
    print("OK rollback on receipt failure")

    paid = json.loads(db(alice + pay))
    assert paid["status"] == "paid" and paid["transaction_id"] and paid["receipt_id"]
    assert paid["balance_after_cents"] == 827842 and paid["balance_cents"] == 827842
    assert json.loads(db(alice + pay)) == paid
    assert json.loads(db(alice + confirm(intent, uuid4()))) == paid
    assert json.loads(db(alice + request)) == paid
    assert db("select stock from public.products where id in (1,4) order by id;") == "22\n31"
    assert db(bob + """select (select count(*) from public.wallets) +
      (select count(*) from public.orders) + (select count(*) from public.order_items) +
      (select count(*) from public.payment_intents) + (select count(*) from public.receipts) +
      (select count(*) from public.wallet_transactions);""") == "0"
    print("OK paid receipt, retries and owner-only reads")

    def create(who, product):
        return json.loads(db(who + checkout(one(product), uuid4())))["payment_intent_id"]

    expired = create(alice, 3)
    db(alice + confirm(expired, pay_key), "idempotency_conflict")
    db(f"update public.payment_intents set expires_at=now() where id='{expired}';")
    db(alice + confirm(expired, uuid4()), "payment_expired")
    assert json.loads(db(alice + f"select public.get_demo_payment('{expired}');"))["status"] == "expired"
    unavailable = create(alice, 5)
    db("update public.products set stock=0 where id=5;")
    db(alice + confirm(unavailable, uuid4()), "product_unavailable")
    changed = create(alice, 6)
    db("update public.products set price=price+1 where id=6;")
    db(alice + confirm(changed, uuid4()), "product_unavailable")
    deleted = create(alice, 7)
    db("delete from public.products where id in (1,7);")
    db(alice + confirm(deleted, uuid4()), "product_unavailable")
    assert json.loads(db(alice + lookup)) == paid
    assert db("select count(*) from public.receipts;") == "1"
    db(f"update public.payment_intents set expires_at=now() where id='{intent}';")
    replay = json.loads(db(alice + pay))
    assert replay["receipt_id"] == paid["receipt_id"] and replay["status"] == "paid"
    assert db(alice + "select balance_cents from public.wallets;") == "827842"
    print("OK expiry, key conflicts, stock, repricing and deletion")

    race_tests(db, alice, bob, carol, create)


def race_tests(db, alice, bob, carol, create):
    def race(first, second, expected_error=None):
        def worker(command):
            try:
                return json.loads(db("begin; " + command + " select pg_sleep(0.35); commit;"))
            except RuntimeError as err:
                if expected_error and expected_error in str(err):
                    return expected_error
                raise

        with ThreadPoolExecutor(max_workers=2) as pool:
            results = list(pool.map(worker, [first, second]))
        if expected_error:
            assert results.count(expected_error) == 1
            assert any(isinstance(r, dict) and r["status"] == "paid" for r in results)
        else:
            assert results[0] == results[1]
            return results[0]

    request = bob + checkout(one(8), uuid4())
    order = race(request, request)
    assert db(bob + "select count(*) from public.orders;") == "1"
    intent = order["payment_intent_id"]
    db(bob + confirm(create(alice, 2), uuid4()), "payment_not_found")
    pay = bob + confirm(intent, uuid4())
    assert race(pay, pay)["status"] == "paid"
    assert db(bob + "select count(*) from public.receipts;") == "1"
    assert db("select stock from public.products where id=8;") == "15"
    print("OK concurrent checkout and duplicate payment")

    db("update public.products set stock=1 where id=9;")
    race(alice + confirm(create(alice, 9), uuid4()),
         bob + confirm(create(bob, 9), uuid4()), "product_unavailable")
    assert db("select stock from public.products where id=9;") == "0"
    print("OK two accounts competing for the last item")

    first, second = create(carol, 10), create(carol, 10)
    db("update public.wallets set balance_cents=4499 where user_id="
       f"(select user_id from public.payment_intents where id='{first}');")
    race(carol + confirm(first, uuid4()), carol + confirm(second, uuid4()),
         "insufficient_balance")
    assert db(carol + "select balance_cents from public.wallets;") == "0"
    assert db("select stock from public.products where id=10;") == "20"
    assert db("select count(*) from public.receipts;") == "4"
    assert db("select count(*) from public.wallet_transactions;") == "4"
    assert db("select count(*) from public.orders where status='paid';") == "4"
    print("OK competing orders on one wallet, no overdraft")


if __name__ == "__main__":
    main()
