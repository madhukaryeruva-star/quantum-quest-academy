-- HostelDesk Supabase foundation (PostgreSQL)
-- Run in Supabase SQL Editor. Auth users own their buildings; RLS is enabled.
create extension if not exists pgcrypto;

create table if not exists public.hostel_buildings (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references auth.users(id) on delete cascade,
  name text not null check (length(trim(name)) between 1 and 120),
  building_type text not null check (building_type in ('Existing Building','New Building')),
  created_at timestamptz not null default now()
);

create table if not exists public.rooms (
  id uuid primary key default gen_random_uuid(),
  building_id uuid not null references public.hostel_buildings(id) on delete cascade,
  room_number text not null,
  capacity integer not null check (capacity > 0 and capacity <= 100),
  monthly_fee numeric(12,2) not null default 0 check (monthly_fee >= 0),
  unique(building_id, room_number)
);

create table if not exists public.students (
  id uuid primary key default gen_random_uuid(),
  building_id uuid not null references public.hostel_buildings(id) on delete cascade,
  room_id uuid references public.rooms(id) on delete set null,
  full_name text not null,
  phone text,
  college text,
  bed_label text,
  admission_date date not null default current_date,
  status text not null default 'Checked-in' check (status in ('Checked-in','Checked-out')),
  created_at timestamptz not null default now()
);

create table if not exists public.fee_payments (
  id uuid primary key default gen_random_uuid(),
  building_id uuid not null references public.hostel_buildings(id) on delete cascade,
  student_id uuid not null references public.students(id) on delete cascade,
  amount numeric(12,2) not null check (amount > 0),
  payment_date date not null default current_date,
  payment_mode text not null default 'Cash',
  receipt_no text,
  note text,
  created_at timestamptz not null default now()
);

create table if not exists public.expenses (
  id uuid primary key default gen_random_uuid(),
  building_id uuid not null references public.hostel_buildings(id) on delete cascade,
  amount numeric(12,2) not null check (amount > 0),
  expense_date date not null default current_date,
  category text not null,
  payment_mode text not null default 'Cash',
  note text,
  created_at timestamptz not null default now()
);

create table if not exists public.attendance (
  id uuid primary key default gen_random_uuid(),
  building_id uuid not null references public.hostel_buildings(id) on delete cascade,
  student_id uuid not null references public.students(id) on delete cascade,
  attendance_date date not null default current_date,
  status text not null check (status in ('Present','Absent','Leave')),
  note text,
  unique(student_id, attendance_date)
);

create table if not exists public.reservations (
  id uuid primary key default gen_random_uuid(),
  building_id uuid not null references public.hostel_buildings(id) on delete cascade,
  room_id uuid not null references public.rooms(id) on delete cascade,
  student_name text not null,
  phone text,
  bed_label text,
  start_date date not null,
  end_date date,
  status text not null default 'Active' check (status in ('Active','Cancelled','Completed')),
  created_at timestamptz not null default now(),
  check (end_date is null or end_date >= start_date)
);

create index if not exists students_building_idx on public.students(building_id);
create index if not exists payments_building_date_idx on public.fee_payments(building_id,payment_date);
create index if not exists expenses_building_date_idx on public.expenses(building_id,expense_date);
create index if not exists attendance_building_date_idx on public.attendance(building_id,attendance_date);

alter table public.hostel_buildings enable row level security;
alter table public.rooms enable row level security;
alter table public.students enable row level security;
alter table public.fee_payments enable row level security;
alter table public.expenses enable row level security;
alter table public.attendance enable row level security;
alter table public.reservations enable row level security;

drop policy if exists "owner manages own buildings" on public.hostel_buildings;
create policy "owner manages own buildings" on public.hostel_buildings
for all to authenticated using (owner_id = auth.uid()) with check (owner_id = auth.uid());

-- Child rows are visible/editable only when their parent building belongs to the signed-in user.
do $$
declare t text;
begin
 foreach t in array array['rooms','students','fee_payments','expenses','attendance','reservations'] loop
   execute format('drop policy if exists "building owner access" on public.%I',t);
   execute format(
     'create policy "building owner access" on public.%I for all to authenticated using (exists (select 1 from public.hostel_buildings b where b.id = building_id and b.owner_id = auth.uid())) with check (exists (select 1 from public.hostel_buildings b where b.id = building_id and b.owner_id = auth.uid()))',
     t);
 end loop;
end $$;

-- Do not expose service_role keys in browser code. Use only the project's public anon key
-- with RLS enforced, or a trusted server for privileged operations.

-- Encrypted-in-transit authenticated cloud snapshot for the existing localStorage MVP.
-- RLS ensures each signed-in user can read/write only their own snapshot.
create table if not exists public.hostel_snapshots (
  user_id uuid primary key references auth.users(id) on delete cascade,
  payload jsonb not null,
  updated_at timestamptz not null default now(),
  constraint snapshot_payload_object check (jsonb_typeof(payload) = 'object')
);
alter table public.hostel_snapshots enable row level security;
drop policy if exists "users manage own hostel snapshot" on public.hostel_snapshots;
create policy "users manage own hostel snapshot" on public.hostel_snapshots
for all to authenticated using (user_id = auth.uid()) with check (user_id = auth.uid());

-- Referential integrity: prevent records from linking to a different building's room/student.
-- Idempotent constraint creation for repeated SQL Editor runs.
do $$
begin
 if not exists(select 1 from pg_constraint where conname='rooms_id_building_unique') then
  alter table public.rooms add constraint rooms_id_building_unique unique(id,building_id);
 end if;
 if not exists(select 1 from pg_constraint where conname='students_id_building_unique') then
  alter table public.students add constraint students_id_building_unique unique(id,building_id);
 end if;
 if not exists(select 1 from pg_constraint where conname='students_room_same_building_fk') then
  alter table public.students add constraint students_room_same_building_fk
   foreign key(room_id,building_id) references public.rooms(id,building_id);
 end if;
 if not exists(select 1 from pg_constraint where conname='payments_student_same_building_fk') then
  alter table public.fee_payments add constraint payments_student_same_building_fk
   foreign key(student_id,building_id) references public.students(id,building_id) on delete cascade;
 end if;
 if not exists(select 1 from pg_constraint where conname='attendance_student_same_building_fk') then
  alter table public.attendance add constraint attendance_student_same_building_fk
   foreign key(student_id,building_id) references public.students(id,building_id) on delete cascade;
 end if;
 if not exists(select 1 from pg_constraint where conname='reservations_room_same_building_fk') then
  alter table public.reservations add constraint reservations_room_same_building_fk
   foreign key(room_id,building_id) references public.rooms(id,building_id) on delete cascade;
 end if;
end $$;
