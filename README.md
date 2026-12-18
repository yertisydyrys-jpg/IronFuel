# Fuel Health

Fuel Health is a cross-platform sports nutrition and training equipment store
built with Flutter and Dart. Customers can browse the catalog, manage a cart
and favorites, and view product details. Administrators can manage products
and upload product images through Supabase.

## Features

- Supabase authentication, account profiles, and customer/admin roles.
- Product catalog with search, category filters, favorites, and product details.
- Shopping cart and local Store Operations journal.
- Admin product management and image uploads to Supabase Storage.
- Private store photo gallery, GPS/location tools, and map view.
- Persistent notes and light/dark theme preference.
- Help and support, including billing and subscriptions information.

## Architecture

- **UI:** Material 3 screens and reusable widgets under `lib/screens/` and
  `lib/widgets/`.
- **State:** Provider manages catalog, cart, theme, and local store operations;
  `AuthCubit` manages authentication state.
- **Models:** Product, note, store operation, and store photo models live in
  `lib/models/`.
- **Repositories:** Product catalog and store photo access are isolated in
  `lib/repositories/`.
- **Backend:** Supabase Auth, PostgreSQL (`profiles`, `products`, and
  `store_photos`), and Storage. Access is controlled by the project's
  row-level security policies.
- **Local persistence:** SharedPreferences stores notes, Store Operations,
  and the theme preference.

## Supabase setup

Create a Supabase project and apply the migrations described in
[`supabase/README.md`](supabase/README.md). Create a local
`supabase_config.json` in the project root with your project URL and
publishable key:

```json
{
  "SUPABASE_URL": "https://<project-ref>.supabase.co",
  "SUPABASE_PUBLISHABLE_KEY": "<your-publishable-key>"
}
```

For projects using a legacy anon key, use `SUPABASE_ANON_KEY` instead of
`SUPABASE_PUBLISHABLE_KEY`. Keep this local config out of source control and
never use a `service_role` key in the app.

## Run

```powershell
flutter pub get
flutter run --dart-define-from-file=supabase_config.json
```

## Checks

The project currently has **10 passing tests**.

```powershell
flutter analyze
flutter test
```
