-- AURUM Jewelry — instalación / actualización segura
-- Ejecutar en Supabase > SQL Editor, dentro del proyecto exclusivo de AURUM.
-- No contiene claves secretas. La clave service_role nunca debe ir en el navegador.

create extension if not exists pgcrypto;

create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  role text not null default 'customer' check (role in ('admin','customer'))
);
create table if not exists public.categorias (
  id uuid primary key default gen_random_uuid(),
  nombre text not null,
  orden integer not null default 0,
  image_urls text[] not null default '{}'
);
create table if not exists public.productos (
  id uuid primary key default gen_random_uuid(),
  nombre text not null,
  sku text,
  precio numeric(12,2) not null default 0,
  stock integer not null default 0,
  descripcion text,
  publicado boolean not null default true,
  category_id uuid references public.categorias(id) on delete set null,
  image_urls text[] not null default '{}',
  orden integer not null default 0
);
create table if not exists public.manilla_opciones (
  id uuid primary key default gen_random_uuid(),
  categoria text not null default 'Otros',
  nombre text not null,
  precio numeric(12,2) not null default 0,
  stock integer not null default 0,
  activo boolean not null default true,
  image_urls text[] not null default '{}',
  orden integer not null default 0
);
create table if not exists public.ajustes (
  id integer primary key,
  datos jsonb not null default '{}'::jsonb
);

-- Añade columnas que pudieran faltar en instalaciones anteriores.
alter table public.categorias add column if not exists image_urls text[] not null default '{}';
alter table public.productos add column if not exists image_urls text[] not null default '{}';
alter table public.manilla_opciones add column if not exists image_urls text[] not null default '{}';
alter table public.manilla_opciones add column if not exists categoria text not null default 'Otros';
alter table public.ajustes add column if not exists datos jsonb not null default '{}'::jsonb;

create or replace function public.aurum_es_admin()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.profiles
    where id = (select auth.uid()) and role = 'admin'
  );
$$;
revoke all on function public.aurum_es_admin() from public;
grant execute on function public.aurum_es_admin() to authenticated;

alter table public.profiles enable row level security;
alter table public.categorias enable row level security;
alter table public.productos enable row level security;
alter table public.manilla_opciones enable row level security;
alter table public.ajustes enable row level security;

drop policy if exists "aurum_profile_read_self" on public.profiles;
create policy "aurum_profile_read_self" on public.profiles
for select to authenticated using (id = (select auth.uid()));

drop policy if exists "aurum_admin_profiles" on public.profiles;
create policy "aurum_admin_profiles" on public.profiles
for all to authenticated using (public.aurum_es_admin())
with check (public.aurum_es_admin());

drop policy if exists "aurum_public_categories" on public.categorias;
create policy "aurum_public_categories" on public.categorias
for select to anon, authenticated using (true);
drop policy if exists "aurum_admin_categories" on public.categorias;
create policy "aurum_admin_categories" on public.categorias
for all to authenticated using (public.aurum_es_admin())
with check (public.aurum_es_admin());

drop policy if exists "aurum_public_products" on public.productos;
create policy "aurum_public_products" on public.productos
for select to anon, authenticated using (publicado = true);
drop policy if exists "aurum_admin_products" on public.productos;
create policy "aurum_admin_products" on public.productos
for all to authenticated using (public.aurum_es_admin())
with check (public.aurum_es_admin());

drop policy if exists "aurum_public_materials" on public.manilla_opciones;
create policy "aurum_public_materials" on public.manilla_opciones
for select to anon, authenticated using (activo = true);
drop policy if exists "aurum_admin_materials" on public.manilla_opciones;
create policy "aurum_admin_materials" on public.manilla_opciones
for all to authenticated using (public.aurum_es_admin())
with check (public.aurum_es_admin());

drop policy if exists "aurum_public_settings" on public.ajustes;
create policy "aurum_public_settings" on public.ajustes
for select to anon, authenticated using (true);
drop policy if exists "aurum_admin_settings" on public.ajustes;
create policy "aurum_admin_settings" on public.ajustes
for all to authenticated using (public.aurum_es_admin())
with check (public.aurum_es_admin());

insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
values ('fotos','fotos',true,52428800,array['image/jpeg','image/png','image/webp','image/avif'])
on conflict (id) do update set public = true;

drop policy if exists "aurum_public_read_photos" on storage.objects;
create policy "aurum_public_read_photos" on storage.objects
for select to anon, authenticated using (bucket_id = 'fotos');

drop policy if exists "aurum_admin_upload_photos" on storage.objects;
create policy "aurum_admin_upload_photos" on storage.objects
for insert to authenticated with check (bucket_id = 'fotos' and public.aurum_es_admin());

drop policy if exists "aurum_admin_update_photos" on storage.objects;
create policy "aurum_admin_update_photos" on storage.objects
for update to authenticated using (bucket_id = 'fotos' and public.aurum_es_admin())
with check (bucket_id = 'fotos' and public.aurum_es_admin());

drop policy if exists "aurum_admin_delete_photos" on storage.objects;
create policy "aurum_admin_delete_photos" on storage.objects
for delete to authenticated using (bucket_id = 'fotos' and public.aurum_es_admin());

-- PASO FINAL: después de crear el usuario en Authentication > Users,
-- reemplaza el correo y ejecuta esta línea por separado:
-- insert into public.profiles (id, role)
-- select id, 'admin' from auth.users where email = 'TU_CORREO_ADMIN'
-- on conflict (id) do update set role = 'admin';
