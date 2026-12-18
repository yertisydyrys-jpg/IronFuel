create table if not exists public.store_photos (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete cascade,
  storage_path text not null unique,
  captured_at timestamptz not null,
  created_at timestamptz not null default now()
);

alter table public.store_photos enable row level security;
grant select, insert on public.store_photos to authenticated;

create policy "Users can view their own store photos"
  on public.store_photos for select
  to authenticated
  using (user_id = (select auth.uid()));

create policy "Users can save their own store photos"
  on public.store_photos for insert
  to authenticated
  with check (user_id = (select auth.uid()));

insert into storage.buckets (
  id, name, public, file_size_limit, allowed_mime_types
)
values (
  'store-photos',
  'store-photos',
  false,
  10485760,
  array['image/jpeg', 'image/png', 'image/webp']
)
on conflict (id) do update
set public = false,
    file_size_limit = excluded.file_size_limit,
    allowed_mime_types = excluded.allowed_mime_types;

create policy "Users can view their own stored photos"
  on storage.objects for select
  to authenticated
  using (
    bucket_id = 'store-photos'
    and (storage.foldername(name))[1] = (select auth.uid()::text)
  );

create policy "Users can upload their own stored photos"
  on storage.objects for insert
  to authenticated
  with check (
    bucket_id = 'store-photos'
    and (storage.foldername(name))[1] = (select auth.uid()::text)
  );

create policy "Users can remove their own orphaned photo uploads"
  on storage.objects for delete
  to authenticated
  using (
    bucket_id = 'store-photos'
    and (storage.foldername(name))[1] = (select auth.uid()::text)
  );
