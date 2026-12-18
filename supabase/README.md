# IronFuel Supabase setup

The product catalog and uploaded product photos use Supabase. Photos taken or
selected in **Photos and Store Points** are saved privately per account in
Supabase Storage, with their capture time in PostgreSQL. Store operations and
notes remain in the existing local SharedPreferences storage.

## 1. Create the Supabase project

Create a project at https://supabase.com/dashboard. In **Project Settings →
API**, copy the Project URL and the publishable key. For a legacy anon key,
use `SUPABASE_ANON_KEY` instead of `SUPABASE_PUBLISHABLE_KEY` in the local
config file.
Never put the `service_role` key in this Flutter application.

## 2. Create the database schema

Open **SQL Editor** and run these migration files in order:

1. `migrations/20261212120000_ironfuel_catalog_auth.sql`
2. `migrations/20261212171500_store_photos.sql`

The first migration creates:

- the `products` table and the initial 18 demo products;
- `profiles` and a signup trigger for Supabase Auth;
- row-level policies for public catalog reads and admin-only changes;
- the `product-images` Storage bucket and its access policies.

The second migration creates the `store_photos` metadata table and private
`store-photos` bucket. RLS limits photo records and files to their owner.

## 3. Configure the first administrator

In the app, create an account using **Create an account**. Confirm the email if
email confirmation is enabled in Supabase. Then run this in the SQL Editor,
replacing the email with the account you registered:

```sql
update public.profiles
set role = 'admin'
where email = 'your-email@example.com';
```

Only profiles with the `admin` role can add, edit or delete products and upload
product images. Sign out and back in after promoting the account. Other
signed-in users can browse the catalog and save their own private photos.

## 4. Configure and run Flutter Web

Copy `supabase_config.example.json` to `supabase_config.json`, enter the project
URL and publishable/anon key, then run:

```powershell
.\run_ironfuel.ps1
```

Alternatively:

```powershell
flutter run -d edge --dart-define-from-file=supabase_config.json
```

The config file is git-ignored. The publishable/anon key is intended for client
apps; the database and Storage row-level policies are the security boundary.
Do not use a `service_role` key here.

After startup, the app fetches the catalog from Supabase. Product changes and
uploaded images are saved remotely and remain after page refreshes and app
restarts. The Flutter web app does not need a separate local API server.
