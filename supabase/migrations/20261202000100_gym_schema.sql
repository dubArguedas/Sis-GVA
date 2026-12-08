create schema gym;
create schema private;
revoke all on schema private from public;
grant usage on schema gym, private to authenticated, service_role;
set search_path = gym, pg_catalog;

create function private.today() returns date language sql stable
set search_path = '' as $$ select (now() at time zone 'America/La_Paz')::date $$;

create table branches (
  id uuid primary key default gen_random_uuid(),
  code text not null unique,
  name text not null,
  address text not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);


create table profiles (
  id uuid primary key references auth.users(id),
  full_name text not null,
  is_owner boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);


create table staff (
  id uuid primary key default gen_random_uuid(),
  profile_id uuid not null unique references profiles(id),
  job_title text not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);


create table staff_branches (
  id uuid primary key default gen_random_uuid(),
  staff_id uuid not null references staff(id),
  branch_id uuid not null references branches(id),
  role text not null check (role in ('reception','trainer')),
  started_on date not null default private.today(),
  ended_on date,
  check (ended_on >= started_on),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table staff_branches add unique (id, branch_id);

create table clients (
  id uuid primary key default gen_random_uuid(),
  profile_id uuid not null unique references profiles(id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);


create table client_assignments (
  id uuid primary key default gen_random_uuid(),
  client_id uuid not null references clients(id),
  branch_id uuid not null references branches(id),
  trainer_assignment_id uuid,
  started_on date not null default private.today(),
  ended_on date,
  check (ended_on >= started_on),
  foreign key (trainer_assignment_id, branch_id) references staff_branches(id, branch_id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);


create table plans (
  id uuid primary key default gen_random_uuid(),
  name text not null unique,
  duration_unit text not null check (duration_unit in ('day','month')),
  duration_count integer not null check (duration_count between 1 and 120),
  enabled boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);


create table plan_prices (
  id uuid primary key default gen_random_uuid(),
  plan_id uuid not null references plans(id),
  amount numeric(12,2) not null check (amount >= 0),
  valid_from date not null,
  unique (plan_id, valid_from),
  unique (id, plan_id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);


create table promotions (
  id uuid primary key default gen_random_uuid(),
  code text not null unique,
  plan_id uuid references plans(id),
  branch_id uuid references branches(id),
  starts_on date not null,
  ends_on date not null,
  discount_pct numeric(5,2) not null check (discount_pct > 0 and discount_pct <= 100),
  check (ends_on >= starts_on),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);


create table memberships (
  id uuid primary key default gen_random_uuid(),
  client_id uuid not null references clients(id),
  branch_id uuid not null references branches(id),
  plan_id uuid not null references plans(id),
  price_id uuid not null,
  promotion_id uuid references promotions(id),
  renewed_from uuid unique,
  starts_on date not null,
  ends_on date not null,
  duration_unit text not null check (duration_unit in ('day','month')),
  duration_count integer not null check (duration_count between 1 and 120),
  contracted_amount numeric(12,2) not null check (contracted_amount >= 0),
  status text not null default 'pending' check (status in ('pending','approved','cancelled')),
  foreign key (price_id, plan_id) references plan_prices(id, plan_id),
  unique (id, client_id),
  unique (id, client_id, branch_id),
  foreign key (renewed_from, client_id) references memberships(id, client_id),
  check (renewed_from <> id),
  check (ends_on >= starts_on),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);


create table payment_methods (
  id uuid primary key default gen_random_uuid(),
  name text not null unique,
  enabled boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);


create table payments (
  id uuid primary key default gen_random_uuid(),
  membership_id uuid not null,
  client_id uuid not null references clients(id),
  branch_id uuid not null references branches(id),
  received_by uuid not null references profiles(id),
  method_id uuid not null references payment_methods(id),
  paid_at timestamptz not null default now(),
  amount numeric(12,2) not null check (amount > 0),
  foreign key (membership_id, client_id, branch_id) references memberships(id, client_id, branch_id),
  unique (id, branch_id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);


create table receipts (
  id uuid primary key default gen_random_uuid(),
  payment_id uuid not null unique references payments(id),
  receipt_number text not null unique,
  issued_at timestamptz not null default now(),
  storage_path text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);


create table cash_movements (
  id uuid primary key default gen_random_uuid(),
  branch_id uuid not null references branches(id),
  responsible_id uuid not null references profiles(id),
  payment_id uuid unique,
  direction text not null check (direction in ('income','expense')),
  amount numeric(12,2) not null check (amount > 0),
  occurred_at timestamptz not null default now(),
  description text not null,
  foreign key (payment_id, branch_id) references payments(id, branch_id),
  check (payment_id is null or direction = 'income'),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);


create table attendance (
  id uuid primary key default gen_random_uuid(),
  membership_id uuid not null,
  client_id uuid not null references clients(id),
  branch_id uuid not null references branches(id),
  recorded_by uuid not null references profiles(id),
  attended_on date not null default private.today(),
  foreign key (membership_id, client_id, branch_id) references memberships(id, client_id, branch_id),
  unique (membership_id, attended_on),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);


create table equipment (
  id uuid primary key default gen_random_uuid(),
  branch_id uuid not null references branches(id),
  inventory_code text not null,
  name text not null,
  status text not null check (status in ('operational','maintenance','retired')),
  unique (branch_id, inventory_code),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);


create table maintenance (
  id uuid primary key default gen_random_uuid(),
  equipment_id uuid not null references equipment(id),
  performed_by uuid not null references profiles(id),
  performed_on date not null,
  description text not null,
  cost numeric(12,2) check (cost >= 0),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);


create table assessments (
  id uuid primary key default gen_random_uuid(),
  client_id uuid not null references clients(id),
  branch_id uuid not null references branches(id),
  trainer_assignment_id uuid not null,
  assessed_on date not null default private.today(),
  weight_kg numeric(6,2) not null check (weight_kg > 0),
  height_cm numeric(5,2) not null check (height_cm > 0),
  body_fat_pct numeric(5,2) check (body_fat_pct between 0 and 100),
  bmi numeric generated always as (round(weight_kg * 10000 / (height_cm * height_cm), 2)) stored,
  notes text,
  foreign key (trainer_assignment_id, branch_id) references staff_branches(id, branch_id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);


create table body_measurements (
  id uuid primary key default gen_random_uuid(),
  assessment_id uuid not null references assessments(id),
  site text not null,
  circumference_cm numeric(6,2) not null check (circumference_cm > 0),
  unique (assessment_id, site),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);


create table goals (
  id uuid primary key default gen_random_uuid(),
  client_id uuid not null references clients(id),
  branch_id uuid not null references branches(id),
  description text not null,
  target_on date,
  status text not null check (status in ('open','achieved','cancelled')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);


create table exercises (
  id uuid primary key default gen_random_uuid(),
  name text not null unique,
  muscle_group text not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);


create table routines (
  id uuid primary key default gen_random_uuid(),
  client_id uuid not null references clients(id),
  branch_id uuid not null references branches(id),
  trainer_assignment_id uuid not null,
  name text not null,
  unique (id, client_id, branch_id),
  foreign key (trainer_assignment_id, branch_id) references staff_branches(id, branch_id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);


create table routine_exercises (
  id uuid primary key default gen_random_uuid(),
  routine_id uuid not null references routines(id),
  exercise_id uuid not null references exercises(id),
  position integer not null check (position > 0),
  prescribed_sets integer not null check (prescribed_sets > 0),
  prescribed_reps integer not null check (prescribed_reps > 0),
  prescribed_weight_kg numeric(6,2) check (prescribed_weight_kg >= 0),
  unique (routine_id, position),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);


create table workouts (
  id uuid primary key default gen_random_uuid(),
  routine_id uuid,
  client_id uuid not null references clients(id),
  branch_id uuid not null references branches(id),
  performed_at timestamptz not null default now(),
  confirmed_at timestamptz,
  is_test boolean not null default false,
  unique (id, client_id, branch_id),
  foreign key (routine_id, client_id, branch_id) references routines(id, client_id, branch_id),
  check (confirmed_at >= performed_at),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);


create table workout_sets (
  id uuid primary key default gen_random_uuid(),
  workout_id uuid not null references workouts(id),
  exercise_id uuid not null references exercises(id),
  set_number integer not null check (set_number > 0),
  actual_reps integer not null check (actual_reps >= 0),
  actual_weight_kg numeric(6,2) not null check (actual_weight_kg >= 0),
  rir integer check (rir >= 0),
  rpe numeric(3,1) check (rpe between 0 and 10),
  unique (workout_id, exercise_id, set_number),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);


create table vision_detections (
  id uuid primary key default gen_random_uuid(),
  workout_set_id uuid not null references workout_sets(id),
  model_version text not null,
  detected_reps integer not null check (detected_reps >= 0),
  confidence numeric(5,4) not null check (confidence between 0 and 1),
  client_confirmed_at timestamptz,
  is_test boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);


create table recommendations (
  id uuid primary key default gen_random_uuid(),
  workout_id uuid not null,
  client_id uuid not null references clients(id),
  branch_id uuid not null references branches(id),
  model_version text not null,
  recommendation text not null,
  evidence jsonb not null check (jsonb_typeof(evidence) = 'object'),
  is_test boolean not null default false,
  status text not null default 'pending' check (status in ('pending','approved','rejected')),
  reviewed_by uuid,
  reviewed_at timestamptz,
  foreign key (workout_id, client_id, branch_id) references workouts(id, client_id, branch_id),
  foreign key (reviewed_by, branch_id) references staff_branches(id, branch_id),
  check ((status = 'pending' and reviewed_by is null and reviewed_at is null) or (status <> 'pending' and reviewed_by is not null and reviewed_at is not null)),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);


create table notifications (
  id uuid primary key default gen_random_uuid(),
  profile_id uuid not null references profiles(id),
  subject text not null,
  message text not null,
  read_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);


create table settings (
  id uuid primary key default gen_random_uuid(),
  key text not null unique,
  value jsonb not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);


create table audit_events (
  id uuid primary key default gen_random_uuid(),
  actor_id uuid references auth.users(id) on delete set null,
  table_name text not null,
  row_id uuid not null,
  action text not null check (action in ('INSERT','UPDATE','DELETE')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create unique index one_current_client_assignment on client_assignments(client_id) where ended_on is null;
create unique index one_current_staff_role on staff_branches(staff_id, branch_id, role) where ended_on is null;
create index audit_target on audit_events(table_name, row_id, created_at);
create index membership_period on memberships(client_id, starts_on, ends_on);

-- Index leading foreign-key columns for joins and RLS predicates.
do $$
declare fk record;
begin
  for fk in
    select distinct c.conrelid::regclass as relation, a.attname as column_name
    from pg_constraint c
    join pg_attribute a on a.attrelid = c.conrelid and a.attnum = c.conkey[1]
    join pg_class t on t.oid = c.conrelid
    join pg_namespace s on s.oid = t.relnamespace
    where s.nspname = 'gym' and c.contype = 'f'
    and not exists (
      select 1 from pg_index i where i.indrelid = c.conrelid
        and i.indpred is null and i.indkey[0] = c.conkey[1]
    )
  loop
    execute format('create index on %s (%I)', fk.relation, fk.column_name);
  end loop;
end $$;
reset search_path;
