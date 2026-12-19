-- Fuel Health only. Virtual USD cents; no real payment credentials.
-- Run once as the migration owner. Keep fuel_payment_private outside the Data API.
-- All three RPCs require the buyer's Fuel Health session. Send only the intent
-- UUID through the deep link. Use a fresh UUID per checkout/confirmation and
-- persist it across network retries. A changed basket requires a new checkout.
-- create_demo_order([{"product_id":1,"quantity":2}], checkout_uuid)
-- get_demo_payment(intent_uuid) returns the effective status, including expiry.
-- confirm_demo_payment(intent_uuid, confirmation_uuid) returns the same fields.
-- Only 'paid' authorizes removing purchased quantities from the buyer's cart.
begin;
set local search_path = '';
set local lock_timeout = '5s';

-- Fail closed on a different catalog or a partially installed payment schema.
do $$
begin
  if not exists (
    select 1 from pg_catalog.pg_class c
    where c.oid = 'public.products'::regclass and c.relrowsecurity
      and c.relkind = 'r'
  ) or (
    select count(*) from pg_catalog.pg_attribute a
    where a.attrelid = 'public.products'::regclass and a.attnotnull
      and (a.attname, pg_catalog.format_type(a.atttypid, a.atttypmod)) in (
        ('id','bigint'), ('title','text'), ('price','numeric(12,2)'),
        ('stock','integer'), ('created_at','timestamp with time zone'),
        ('updated_at','timestamp with time zone')
      )
  ) <> 6 then
    raise exception 'fuel_catalog_schema_mismatch';
  end if;
end;
$$;

create schema fuel_payment_private;
revoke all on schema fuel_payment_private from public, anon, authenticated;
grant usage on schema fuel_payment_private to authenticated;

-- One opening demo balance per Fuel Health account, issued on first checkout.
create table public.wallets (
  user_id uuid primary key references auth.users(id) on delete cascade,
  currency text not null default 'USD' check (currency = 'USD'),
  balance_cents bigint not null default 842030 check (balance_cents >= 0),
  card_last4 text not null default '8842' check (card_last4 = '8842'),
  created_at timestamptz not null default now()
);

create table public.orders (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.wallets(user_id) on delete cascade,
  checkout_key uuid not null,
  merchant text not null default 'Fuel Health' check (merchant = 'Fuel Health'),
  currency text not null default 'USD' check (currency = 'USD'),
  amount_cents bigint not null check (amount_cents > 0),
  status text not null default 'pending_payment' check (status in ('pending_payment','paid')),
  created_at timestamptz not null default clock_timestamp(),
  paid_at timestamptz,
  check ((status = 'paid') = (paid_at is not null)),
  unique (user_id, checkout_key),
  unique (id, user_id)
);

-- Retain the purchased snapshot even if an admin later deletes a product.
create table public.order_items (
  order_id uuid not null references public.orders(id) on delete cascade,
  product_id bigint not null,
  product_created_at timestamptz not null,
  title text not null,
  quantity integer not null check (quantity between 1 and 99),
  unit_price_cents bigint not null check (unit_price_cents > 0),
  primary key (order_id, product_id)
);

create table public.payment_intents (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null unique,
  user_id uuid not null,
  expires_at timestamptz not null default (clock_timestamp() + interval '15 minutes'),
  foreign key (order_id, user_id) references public.orders(id, user_id) on delete cascade,
  unique (id, user_id)
);

create table public.wallet_transactions (
  id uuid primary key default gen_random_uuid(),
  payment_intent_id uuid not null unique,
  user_id uuid not null,
  idempotency_key uuid not null,
  currency text not null default 'USD' check (currency = 'USD'),
  debit_cents bigint not null check (debit_cents > 0),
  balance_after_cents bigint not null check (balance_after_cents >= 0),
  created_at timestamptz not null,
  foreign key (payment_intent_id, user_id)
    references public.payment_intents(id, user_id) on delete cascade,
  unique (user_id, idempotency_key),
  unique (id, user_id)
);

-- A receipt identifies one immutable debit and its order snapshot.
create table public.receipts (
  id uuid primary key default gen_random_uuid(),
  transaction_id uuid not null unique,
  user_id uuid not null,
  issued_at timestamptz not null,
  foreign key (transaction_id, user_id)
    references public.wallet_transactions(id, user_id) on delete cascade
);

create index orders_owner_time on public.orders(user_id, created_at desc);
create index intents_owner_expiry on public.payment_intents(user_id, expires_at desc);
create index transactions_owner_time on public.wallet_transactions(user_id, created_at desc);
create index receipts_owner_time on public.receipts(user_id, issued_at desc);

-- Supabase may have default table grants. Clients can only read their own rows.
revoke all on public.wallets, public.orders, public.order_items, public.payment_intents,
  public.wallet_transactions, public.receipts from public, anon, authenticated;
grant select on public.wallets, public.orders, public.order_items, public.payment_intents,
  public.wallet_transactions, public.receipts to authenticated;

alter table public.wallets enable row level security;
alter table public.orders enable row level security;
alter table public.order_items enable row level security;
alter table public.payment_intents enable row level security;
alter table public.wallet_transactions enable row level security;
alter table public.receipts enable row level security;

create policy read_own_wallet on public.wallets for select to authenticated
  using (user_id = (select auth.uid()));
create policy read_own_orders on public.orders for select to authenticated
  using (user_id = (select auth.uid()));
create policy read_own_items on public.order_items for select to authenticated
  using (exists (select 1 from public.orders o where o.id = order_id
                 and o.user_id = (select auth.uid())));
create policy read_own_intents on public.payment_intents for select to authenticated
  using (user_id = (select auth.uid()));
create policy read_own_transactions on public.wallet_transactions for select to authenticated
  using (user_id = (select auth.uid()));
create policy read_own_receipts on public.receipts for select to authenticated
  using (user_id = (select auth.uid()));

-- One response shape for checkout, manual lookup, resume and confirmation.
-- Expiry is derived; no scheduler is required. Paid receipts never expire.
create function public.get_demo_payment(p_payment_intent_id uuid)
returns jsonb language plpgsql security invoker set search_path = ''
as $$
declare
  v_user uuid := auth.uid();
  v_result jsonb;
begin
  if v_user is null then raise exception 'authentication_required'; end if;

  select jsonb_build_object(
    'payment_intent_id', i.id, 'order_id', o.id, 'merchant', o.merchant,
    'status', case when o.status = 'paid' then 'paid'
                   when i.expires_at <= clock_timestamp() then 'expired'
                   else 'pending_payment' end,
    'created_at', o.created_at, 'expires_at', i.expires_at, 'paid_at', o.paid_at,
    'amount_cents', o.amount_cents, 'currency', o.currency,
    'card_last4', w.card_last4, 'balance_cents', w.balance_cents,
    'transaction_id', t.id, 'balance_after_cents', t.balance_after_cents,
    'receipt_id', r.id, 'items', (
      select jsonb_agg(jsonb_build_object(
        'product_id', l.product_id, 'title', l.title, 'quantity', l.quantity,
        'unit_price_cents', l.unit_price_cents
      ) order by l.product_id)
      from public.order_items l where l.order_id = o.id
    )
  ) into v_result
  from public.payment_intents i
  join public.orders o on o.id = i.order_id
  join public.wallets w on w.user_id = i.user_id
  left join public.wallet_transactions t on t.payment_intent_id = i.id
  left join public.receipts r on r.transaction_id = t.id
  where i.id = p_payment_intent_id and i.user_id = v_user;

  if not found then raise exception 'payment_not_found'; end if;
  return v_result;
end;
$$;

create function fuel_payment_private.create_demo_order(
  p_items jsonb, p_idempotency_key uuid
) returns jsonb language plpgsql security definer set search_path = ''
as $$
declare
  v_user uuid := auth.uid();
  v_cart jsonb;
  v_snapshot jsonb;
  v_amount bigint;
  v_order uuid;
  v_intent uuid;
begin
  if v_user is null then raise exception 'authentication_required'; end if;
  if p_idempotency_key is null then raise exception 'missing_idempotency_key'; end if;
  if jsonb_typeof(p_items) is distinct from 'array' then raise exception 'invalid_cart'; end if;
  if jsonb_array_length(p_items) not between 1 and 50 then raise exception 'invalid_cart'; end if;

  -- Only IDs and quantities. Reject client prices, duplicate IDs, fractions and strings.
  if exists (select 1 from jsonb_array_elements(p_items) e
             where jsonb_typeof(e) <> 'object') then
    raise exception 'invalid_cart';
  end if;
  if exists (
    select 1 from jsonb_array_elements(p_items) e
    where e - 'product_id' - 'quantity' <> '{}'::jsonb
       or jsonb_typeof(e->'product_id') is distinct from 'number'
       or jsonb_typeof(e->'quantity') is distinct from 'number'
       or e->>'product_id' !~ '^[1-9][0-9]{0,18}$'
       or e->>'quantity' !~ '^[1-9][0-9]?$'
  ) then raise exception 'invalid_cart'; end if;
  if exists (
    select 1 from jsonb_array_elements(p_items) e
    group by (e->>'product_id')::numeric
    having count(*) > 1 or (e->>'product_id')::numeric > 9223372036854775807
  ) then raise exception 'invalid_cart'; end if;

  select jsonb_agg(e order by (e->>'product_id')::bigint) into v_cart
  from jsonb_array_elements(p_items) e;

  -- Serialize checkout retries for this account, including its first wallet.
  insert into public.wallets(user_id) values (v_user) on conflict (user_id) do nothing;
  perform 1 from public.wallets where user_id = v_user for update;
  select o.id, i.id into v_order, v_intent
  from public.orders o join public.payment_intents i on i.order_id = o.id
  where o.user_id = v_user and o.checkout_key = p_idempotency_key;
  if found then
    if v_cart is distinct from (
      select jsonb_agg(jsonb_build_object('product_id', product_id, 'quantity', quantity)
                       order by product_id)
      from public.order_items where order_id = v_order
    ) then raise exception 'idempotency_conflict'; end if;
    return public.get_demo_payment(v_intent);
  end if;

  -- A single catalog snapshot supplies both the amount and the receipt lines.
  -- Checkout does not reserve stock. Confirmation locks and revalidates it.
  select jsonb_agg(jsonb_build_object(
           'product_id', p.id, 'title', p.title, 'product_created_at', p.created_at,
           'quantity', c.quantity, 'unit_price_cents', (p.price * 100)::bigint
         )), sum((p.price * 100)::bigint * c.quantity)
    into v_snapshot, v_amount
  from jsonb_to_recordset(v_cart) c(product_id bigint, quantity integer)
  join public.products p on p.id = c.product_id
  where p.stock >= c.quantity and p.price < 'Infinity'::numeric;
  if jsonb_array_length(v_snapshot) is distinct from jsonb_array_length(v_cart) then
    raise exception 'product_unavailable';
  end if;

  insert into public.orders(user_id, checkout_key, amount_cents)
    values (v_user, p_idempotency_key, v_amount) returning id into v_order;
  insert into public.order_items(order_id, product_id, title, product_created_at,
                                quantity, unit_price_cents)
    select v_order, s.* from jsonb_to_recordset(v_snapshot) s(
      product_id bigint, title text, product_created_at timestamptz,
      quantity integer, unit_price_cents bigint
    );
  insert into public.payment_intents(order_id, user_id)
    values (v_order, v_user) returning id into v_intent;
  return public.get_demo_payment(v_intent);
end;
$$;

create function fuel_payment_private.confirm_demo_payment(
  p_payment_intent_id uuid, p_idempotency_key uuid
) returns jsonb language plpgsql security definer set search_path = ''
as $$
declare
  v_user uuid := auth.uid();
  v_order public.orders%rowtype;
  v_expiry timestamptz;
  v_existing uuid;
  v_balance bigint;
  v_paid_at timestamptz;
  v_transaction uuid;
  v_line record;
  v_total bigint := 0;
begin
  if v_user is null then raise exception 'authentication_required'; end if;
  if p_idempotency_key is null then raise exception 'missing_idempotency_key'; end if;

  -- Always take locks in this order: wallet, intent/order, products by ID.
  select balance_cents into v_balance from public.wallets
    where user_id = v_user for update;
  if not found then raise exception 'payment_not_found'; end if;

  select expires_at into v_expiry from public.payment_intents
    where id = p_payment_intent_id and user_id = v_user for update;
  if not found then raise exception 'payment_not_found'; end if;
  select o.* into strict v_order
    from public.orders o join public.payment_intents i on i.order_id = o.id
    where i.id = p_payment_intent_id and o.user_id = v_user for update of o;

  select payment_intent_id into v_existing from public.wallet_transactions
    where user_id = v_user and idempotency_key = p_idempotency_key;
  if found and v_existing <> p_payment_intent_id then
    raise exception 'idempotency_conflict';
  end if;
  -- Also protect a retry from a restarted app that lost its original key.
  if v_order.status = 'paid' then return public.get_demo_payment(p_payment_intent_id); end if;
  if v_order.status <> 'pending_payment' then raise exception 'invalid_order_status'; end if;
  if clock_timestamp() >= v_expiry then raise exception 'payment_expired'; end if;
  if v_balance < v_order.amount_cents then raise exception 'insufficient_balance'; end if;

  for v_line in
    select * from public.order_items where order_id = v_order.id order by product_id
  loop
    perform 1 from public.products p
      where p.id = v_line.product_id and p.created_at = v_line.product_created_at
        and p.title = v_line.title and p.price * 100 = v_line.unit_price_cents
        and p.stock >= v_line.quantity
      for update;
    if not found then raise exception 'product_unavailable'; end if;
    v_total := v_total + v_line.unit_price_cents * v_line.quantity;
  end loop;
  if v_total <> v_order.amount_cents then raise exception 'invalid_order_total'; end if;
  -- A lock wait can outlast the intent.
  v_paid_at := clock_timestamp();
  if v_paid_at >= v_expiry then raise exception 'payment_expired'; end if;

  update public.wallets set balance_cents = balance_cents - v_total
    where user_id = v_user returning balance_cents into strict v_balance;
  update public.products p set stock = p.stock - l.quantity, updated_at = v_paid_at
    from public.order_items l where l.order_id = v_order.id and l.product_id = p.id;
  insert into public.wallet_transactions(
    payment_intent_id, user_id, idempotency_key, debit_cents, balance_after_cents, created_at
  ) values (
    p_payment_intent_id, v_user, p_idempotency_key, v_total, v_balance, v_paid_at
  ) returning id into v_transaction;
  update public.orders set status = 'paid', paid_at = v_paid_at where id = v_order.id;
  insert into public.receipts(transaction_id, user_id, issued_at)
    values (v_transaction, v_user, v_paid_at);
  return public.get_demo_payment(p_payment_intent_id);
end;
$$;

-- Only invoker entry points in the exposed schema. The private implementations
-- check auth.uid() themselves, including when called without the wrappers.
create function public.create_demo_order(p_items jsonb, p_idempotency_key uuid)
returns jsonb language sql security invoker set search_path = ''
as $$ select fuel_payment_private.create_demo_order(p_items, p_idempotency_key) $$;

create function public.confirm_demo_payment(p_payment_intent_id uuid, p_idempotency_key uuid)
returns jsonb language sql security invoker set search_path = ''
as $$ select fuel_payment_private.confirm_demo_payment(p_payment_intent_id, p_idempotency_key) $$;

revoke all on function
  fuel_payment_private.create_demo_order(jsonb, uuid),
  fuel_payment_private.confirm_demo_payment(uuid, uuid),
  public.create_demo_order(jsonb, uuid), public.get_demo_payment(uuid),
  public.confirm_demo_payment(uuid, uuid)
from public, anon, authenticated;

grant execute on function
  fuel_payment_private.create_demo_order(jsonb, uuid),
  fuel_payment_private.confirm_demo_payment(uuid, uuid),
  public.create_demo_order(jsonb, uuid), public.get_demo_payment(uuid),
  public.confirm_demo_payment(uuid, uuid)
to authenticated;

commit;
