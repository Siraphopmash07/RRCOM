
-- =====================================================
-- PC CARE - COMPUTER REPAIR MANAGEMENT SYSTEM
-- SUPABASE DATABASE SETUP
-- =====================================================

-- 1. EXTENSIONS
create extension if not exists pgcrypto with schema extensions;

-- 2. SEQUENCE
create sequence if not exists public.repair_ticket_seq;

-- =====================================================
-- 3. PROFILES TABLE (ADMIN)
-- =====================================================

create table if not exists public.profiles (
  user_id uuid primary key references auth.users(id) on delete cascade,
  display_name text not null default 'ผู้ดูแลระบบ',
  role text not null default 'admin' check (role in ('admin')),
  created_at timestamptz not null default now()
);

create table if not exists public.system_settings (
  setting_key text primary key,
  setting_value jsonb not null default '{}'::jsonb,
  updated_at timestamptz not null default now(),
  updated_by uuid references auth.users(id) on delete set null
);

-- =====================================================
-- 4. REPAIR REQUESTS TABLE
-- =====================================================

create table if not exists public.repair_requests (
  id uuid primary key default gen_random_uuid(),

  ticket_no text not null unique default (
    'PC-' ||
    (extract(year from now() at time zone 'Asia/Bangkok')::integer + 543)::text ||
    '-' ||
    lpad(nextval('public.repair_ticket_seq')::text, 5, '0')
  ),

  reporter_name text not null
    check (length(trim(reporter_name)) between 2 and 120),

  room text not null
    check (length(trim(room)) between 1 and 80),

  device text not null
    check (length(trim(device)) between 1 and 80),

  contact text not null
    check (length(trim(contact)) between 3 and 160),

  symptom text not null
    check (length(trim(symptom)) between 3 and 500),

  details text not null default ''
    check (length(details) <= 3000),

  priority text not null default 'normal'
    check (priority in ('normal', 'soon', 'urgent')),

  status text not null default 'waiting'
    check (status in ('waiting', 'working', 'done', 'cancelled')),

  assigned_to text not null default '',
  attachment_paths text[] not null default '{}',

  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

alter table public.repair_requests
add column if not exists attachment_paths text[] not null default '{}';

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'pc-care-attachments',
  'pc-care-attachments',
  false,
  5242880,
  array['image/jpeg', 'image/png', 'image/webp']
)
on conflict (id) do update
set public = false,
    file_size_limit = 5242880,
    allowed_mime_types = array['image/jpeg', 'image/png', 'image/webp'];

-- =====================================================
-- 5. INDEXES
-- =====================================================

create index if not exists repair_requests_created_at_idx
on public.repair_requests (created_at desc);

create index if not exists repair_requests_status_idx
on public.repair_requests (status);

create index if not exists repair_requests_device_idx
on public.repair_requests (device);

-- =====================================================
-- 6. AUTO UPDATE TIMESTAMP
-- =====================================================

create or replace function public.touch_updated_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at := now();
  return new;
end;
$$;

drop trigger if exists repair_requests_touch_updated_at
on public.repair_requests;

create trigger repair_requests_touch_updated_at
before update on public.repair_requests
for each row
execute function public.touch_updated_at();

drop trigger if exists system_settings_touch_updated_at
on public.system_settings;

create trigger system_settings_touch_updated_at
before update on public.system_settings
for each row
execute function public.touch_updated_at();

-- =====================================================
-- 7. ADMIN CHECK FUNCTION
-- =====================================================

create or replace function public.is_pc_care_admin()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.profiles p
    where p.user_id = (select auth.uid())
      and p.role = 'admin'
  );
$$;

revoke all on function public.is_pc_care_admin() from public;

grant execute on function public.is_pc_care_admin()
to authenticated;

-- =====================================================
-- 8. ENABLE ROW LEVEL SECURITY
-- =====================================================

alter table public.profiles enable row level security;
alter table public.system_settings enable row level security;
alter table public.repair_requests enable row level security;

-- Remove direct access
revoke all on public.profiles, public.system_settings, public.repair_requests
from public, anon, authenticated;

-- =====================================================
-- 9. REMOVE OLD POLICIES
-- IMPORTANT: PREVENT DUPLICATE POLICY ERROR
-- =====================================================

drop policy if exists "admins read profiles"
on public.profiles;

drop policy if exists "admins read requests"
on public.repair_requests;

drop policy if exists "admins update requests"
on public.repair_requests;

drop policy if exists "admins read system settings"
on public.system_settings;

drop policy if exists "admins insert system settings"
on public.system_settings;

drop policy if exists "admins update system settings"
on public.system_settings;

drop policy if exists "public upload repair attachments"
on storage.objects;

drop policy if exists "admins read repair attachments"
on storage.objects;

-- =====================================================
-- 10. CREATE POLICIES
-- =====================================================

-- Admins can read profiles.
-- Users can read their own profile.

create policy "admins read profiles"
on public.profiles
for select
to authenticated
using (
  user_id = (select auth.uid())
  or public.is_pc_care_admin()
);

-- Admins can read all repair requests.

create policy "admins read requests"
on public.repair_requests
for select
to authenticated
using (
  public.is_pc_care_admin()
);

-- Admins can update repair requests.

create policy "admins update requests"
on public.repair_requests
for update
to authenticated
using (
  public.is_pc_care_admin()
)
with check (
  public.is_pc_care_admin()
);

create policy "admins read system settings"
on public.system_settings
for select
to authenticated
using (public.is_pc_care_admin());

create policy "admins insert system settings"
on public.system_settings
for insert
to authenticated
with check (public.is_pc_care_admin());

create policy "admins update system settings"
on public.system_settings
for update
to authenticated
using (public.is_pc_care_admin())
with check (public.is_pc_care_admin());

create policy "public upload repair attachments"
on storage.objects
for insert
to anon, authenticated
with check (
  bucket_id = 'pc-care-attachments'
  and split_part(name, '/', 1) = 'incoming'
  and array_length(string_to_array(name, '/'), 1) = 2
  and split_part(name, '/', 2) ~ '^[a-f0-9-]{36}\.(jpg|png|webp)$'
);

create policy "admins read repair attachments"
on storage.objects
for select
to authenticated
using (
  bucket_id = 'pc-care-attachments'
  and public.is_pc_care_admin()
);

-- =====================================================
-- 11. GRANT PERMISSIONS
-- =====================================================

grant select on public.profiles to authenticated;
grant select, insert, update on public.system_settings to authenticated;

grant select on public.repair_requests to authenticated;

grant update (status, assigned_to, details)
on public.repair_requests
to authenticated;

-- =====================================================
-- 12. SUBMIT REPAIR REQUEST FUNCTION
-- PUBLIC CAN SUBMIT WITHOUT LOGIN
-- =====================================================

drop function if exists public.submit_pc_care_request(
  text, text, text, text, text, text, text
);

create or replace function public.submit_pc_care_request(
  p_reporter_name text,
  p_room text,
  p_device text,
  p_contact text,
  p_symptom text,
  p_details text default '',
  p_priority text default 'normal',
  p_attachment_paths text[] default array[]::text[]
)
returns table(ticket_no text)
language plpgsql
security definer
set search_path = ''
as $$
begin
  if cardinality(coalesce(p_attachment_paths, array[]::text[])) > 3 then
    raise exception 'At most three attachments are allowed';
  end if;

  if exists (
    select 1
    from unnest(coalesce(p_attachment_paths, array[]::text[])) as paths(path)
    where path !~ '^incoming/[a-f0-9-]{36}\.(jpg|png|webp)$'
      or not exists (
        select 1
        from storage.objects o
        where o.bucket_id = 'pc-care-attachments'
          and o.name = path
      )
  ) then
    raise exception 'Invalid repair attachment';
  end if;

  return query
  insert into public.repair_requests (
    reporter_name,
    room,
    device,
    contact,
    symptom,
    details,
    priority,
    attachment_paths
  )
  values (
    trim(p_reporter_name),
    trim(p_room),
    trim(p_device),
    trim(p_contact),
    trim(p_symptom),
    coalesce(p_details, ''),
    p_priority,
    coalesce(p_attachment_paths, array[]::text[])
  )
  returning repair_requests.ticket_no;

end;
$$;

revoke all on function public.submit_pc_care_request(
  text, text, text, text, text, text, text, text[]
) from public;

grant execute on function public.submit_pc_care_request(
  text, text, text, text, text, text, text, text[]
) to anon, authenticated;

-- =====================================================
-- 13. TRACK REPAIR REQUEST FUNCTION
-- REQUIRE TICKET NUMBER + CONTACT
-- =====================================================

create or replace function public.track_pc_care_request(
  p_ticket_no text,
  p_contact text
)
returns table(
  ticket_no text,
  device text,
  symptom text,
  status text,
  created_at timestamptz,
  updated_at timestamptz
)
language sql
stable
security definer
set search_path = ''
as $$
  select
    r.ticket_no,
    r.device,
    r.symptom,
    r.status,
    r.created_at,
    r.updated_at
  from public.repair_requests r
  where upper(trim(r.ticket_no)) = upper(trim(p_ticket_no))
    and lower(trim(r.contact)) = lower(trim(p_contact))
  limit 1;
$$;

revoke all on function public.track_pc_care_request(
  text, text
) from public;

grant execute on function public.track_pc_care_request(
  text, text
) to anon, authenticated;

-- =====================================================
-- 14. FINISHED
-- =====================================================

-- IMPORTANT:
-- Create an administrator account through:
-- Supabase Dashboard > Authentication > Users
--
-- Then copy the user's UUID (Auth ID)
-- and run the following separately.
--
-- INSERT INTO public.profiles (user_id, display_name, role)
-- VALUES (
--   'YOUR-AUTH-USER-UUID',
--   'ชื่อผู้ดูแลระบบ',
--   'admin'
-- );

-- =====================================================
-- PC CARE DATABASE SETUP COMPLETED
-- =====================================================
