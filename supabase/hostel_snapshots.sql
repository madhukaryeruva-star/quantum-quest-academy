-- HostelDesk secure user-owned cloud snapshot table
-- Run this entire script in Supabase Dashboard > SQL Editor > New query.
-- Uses Supabase Auth UUIDs and row-level security: each signed-in admin can
-- access only their own snapshot. Never disable RLS or expose service_role keys.

create table if not exists public.hostel_snapshots (
  user_id uuid primary key references auth.users(id) on delete cascade,
  payload jsonb not null,
  updated_at timestamptz not null default now(),
  constraint hostel_snapshots_payload_object check (jsonb_typeof(payload) = 'object')
);

alter table public.hostel_snapshots enable row level security;

-- Remove potentially permissive policies with these names before recreating.
drop policy if exists "Users read own HostelDesk snapshot" on public.hostel_snapshots;
drop policy if exists "Users insert own HostelDesk snapshot" on public.hostel_snapshots;
drop policy if exists "Users update own HostelDesk snapshot" on public.hostel_snapshots;

create policy "Users read own HostelDesk snapshot"
  on public.hostel_snapshots for select
  to authenticated
  using (auth.uid() = user_id);

create policy "Users insert own HostelDesk snapshot"
  on public.hostel_snapshots for insert
  to authenticated
  with check (auth.uid() = user_id);

create policy "Users update own HostelDesk snapshot"
  on public.hostel_snapshots for update
  to authenticated
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

grant select, insert, update on public.hostel_snapshots to authenticated;
revoke all on public.hostel_snapshots from anon;

