set search_path = gym, pg_catalog;

create table roles (
  code text primary key,
  name text not null unique,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create table permissions (
  code text primary key,
  name text not null unique,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create table role_permissions (
  role_code text not null references roles(code),
  permission_code text not null references permissions(code),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  primary key (role_code, permission_code)
);
create index role_permissions_permission on role_permissions(permission_code);
insert into roles(code,name) values
  ('owner','Dueño'),('reception','Recepción'),('trainer','Entrenador'),('client','Cliente');
insert into permissions(code,name) values
  ('cash.manage','Operar caja'),('routine.schedule','Planificar rutinas');
insert into role_permissions(role_code,permission_code) values
  ('owner','cash.manage'),('owner','routine.schedule'),
  ('reception','cash.manage'),('trainer','routine.schedule');
alter table staff_branches add constraint staff_branches_role_catalog_fk
  foreign key (role) references roles(code);
create index staff_branches_role_catalog on staff_branches(role);

create function private.has_branch_permission(branch uuid, capability text) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from gym.role_permissions p
    where p.permission_code = capability and (
      (p.role_code = 'owner' and private.owner()) or
      (p.role_code in ('reception','trainer') and private.operates(branch, p.role_code))
    )
  )
$$;
revoke execute on function private.has_branch_permission(uuid,text) from public, anon;
grant execute on function private.has_branch_permission(uuid,text) to authenticated;

-- Caja operativa. Los movimientos históricos conservan su referencia si aún no
-- se conoce la sesión original. Las altas requieren una caja abierta.
create table cash_sessions (
  id uuid primary key default gen_random_uuid(),
  branch_id uuid not null references branches(id),
  opened_by uuid not null references profiles(id),
  opened_at timestamptz not null default now(),
  opening_amount numeric(12,2) not null default 0 check (opening_amount >= 0),
  closed_by uuid references profiles(id),
  closed_at timestamptz,
  counted_amount numeric(12,2) check (counted_amount >= 0),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (id, branch_id),
  check (closed_at >= opened_at),
  check ((closed_by is null and closed_at is null and counted_amount is null)
      or (closed_by is not null and closed_at is not null and counted_amount is not null))
);
create unique index cash_sessions_one_open_per_branch on cash_sessions(branch_id) where closed_at is null;
create index cash_sessions_branch_opened on cash_sessions(branch_id, opened_at desc);
create index cash_sessions_opened_by on cash_sessions(opened_by);
create index cash_sessions_closed_by on cash_sessions(closed_by);
alter table cash_movements add column cash_session_id uuid;
alter table cash_movements add constraint cash_movements_session_branch_fk
  foreign key (cash_session_id, branch_id) references cash_sessions(id, branch_id);
create index cash_movements_session on cash_movements(cash_session_id);

create function private.validate_cash_movement() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  session_row gym.cash_sessions%rowtype;
  linked_amount numeric(12,2);
begin
  if tg_op = 'UPDATE' and old.cash_session_id is not null then
    raise check_violation using message = 'El movimiento asignado a caja es definitivo';
  end if;
  if new.cash_session_id is null then
    raise check_violation using message = 'El movimiento requiere una sesión de caja';
  end if;
  select * into session_row from gym.cash_sessions
    where id = new.cash_session_id and branch_id = new.branch_id for update;
  if not found or session_row.closed_at is not null or new.occurred_at < session_row.opened_at
      or new.occurred_at > clock_timestamp() then
    raise check_violation using message = 'La caja debe estar abierta en la sucursal del movimiento';
  end if;
  if new.payment_id is not null then
    select amount into linked_amount from gym.payments where id = new.payment_id and branch_id = new.branch_id;
    if linked_amount is distinct from new.amount then
      raise check_violation using message = 'El movimiento debe coincidir con el importe del pago';
    end if;
  end if;
  return new;
end $$;
create trigger validate_cash_movement before insert or update on cash_movements
  for each row execute function private.validate_cash_movement();

create function private.set_cash_closing_time() returns trigger
language plpgsql set search_path = '' as $$
begin
  if old.closed_at is not null then
    raise check_violation using message = 'El cierre de caja es definitivo';
  end if;
  new.closed_at := clock_timestamp();
  return new;
end $$;
create trigger set_cash_closing_time before update of closed_at on cash_sessions
  for each row execute function private.set_cash_closing_time();

create function gym.close_cash_session(session_id uuid, counted numeric) returns void
language plpgsql security invoker set search_path = '' as $$
begin
  update gym.cash_sessions
    set closed_at = clock_timestamp(), closed_by = auth.uid(), counted_amount = counted
    where id = session_id and closed_at is null;
  if not found then raise insufficient_privilege using message = 'Caja abierta no disponible'; end if;
end $$;
revoke all on function gym.close_cash_session(uuid,numeric) from public, anon;
grant execute on function gym.close_cash_session(uuid,numeric) to authenticated;

create view gym.cash_session_balances with (security_invoker = true) as
select s.id, s.branch_id, s.opened_at, s.closed_at, s.opening_amount, s.counted_amount,
  s.opening_amount + coalesce(sum(case m.direction when 'income' then m.amount else -m.amount end), 0) as expected_amount
from gym.cash_sessions s left join gym.cash_movements m on m.cash_session_id = s.id
group by s.id;

-- El catálogo usa el nombre como clave natural para preservar el contrato
-- existente de exercises.muscle_group.
create table muscle_groups (
  name text primary key check (btrim(name) <> ''),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
insert into muscle_groups(name)
select distinct muscle_group from exercises;
alter table exercises add constraint exercises_muscle_group_fk
  foreign key (muscle_group) references muscle_groups(name) on update cascade;
create index exercises_muscle_group on exercises(muscle_group);

create table routine_days (
  id uuid primary key default gen_random_uuid(),
  routine_id uuid not null references routines(id),
  day_number integer not null check (day_number > 0),
  label text not null check (btrim(label) <> ''),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (id, routine_id),
  unique (routine_id, day_number)
);
insert into routine_days(id, routine_id, day_number, label)
select id, id, 1, 'Día 1' from routines;

alter table routine_exercises add column routine_day_id uuid;
update routine_exercises set routine_day_id = routine_id;
alter table routine_exercises alter column routine_day_id set not null;
alter table routine_exercises add constraint routine_exercises_day_routine_fk
  foreign key (routine_day_id, routine_id) references routine_days(id, routine_id);
alter table routine_exercises drop constraint routine_exercises_routine_id_position_key;
alter table routine_exercises add unique (routine_day_id, position);

create function private.add_first_routine_day() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  insert into gym.routine_days(id, routine_id, day_number, label)
  values (new.id, new.id, 1, 'Día 1');
  return new;
end $$;
create trigger add_first_routine_day after insert on routines
  for each row execute function private.add_first_routine_day();

create function private.default_routine_day() returns trigger
language plpgsql set search_path = '' as $$
begin
  new.routine_day_id := coalesce(new.routine_day_id, new.routine_id);
  return new;
end $$;
create trigger default_routine_day before insert on routine_exercises
  for each row execute function private.default_routine_day();

alter table routines add column assigned_from date,
  add column assigned_until date,
  add constraint routines_assignment_dates check (
    assigned_until is null or (assigned_from is not null and assigned_until >= assigned_from)
  );

create table technique_metrics (
  id uuid primary key default gen_random_uuid(),
  detection_id uuid not null references vision_detections(id),
  metric_code text not null check (metric_code ~ '^[a-z][a-z0-9_]*$'),
  measured_value numeric(12,4) not null,
  unit text not null check (btrim(unit) <> ''),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (detection_id, metric_code)
);

create view gym.routine_assignments with (security_invoker = true) as
select id as routine_id, client_id, branch_id, trainer_assignment_id,
  coalesce(assigned_from, (created_at at time zone 'America/La_Paz')::date) as assigned_from,
  assigned_until
from gym.routines;

create view gym.user_branch_roles with (security_invoker = true) as
select s.profile_id, a.branch_id, a.role as role_code, a.started_on, a.ended_on
from gym.staff_branches a join gym.staff s on s.id = a.staff_id
where (select private.owner()) or s.profile_id = (select auth.uid())
union all
select c.profile_id, a.branch_id, 'client'::text, a.started_on, a.ended_on
from gym.client_assignments a join gym.clients c on c.id = a.client_id
where (select private.owner()) or c.profile_id = (select auth.uid());

create view gym.workout_exercises with (security_invoker = true) as
select workout_id, exercise_id, count(*) as performed_sets, sum(actual_reps) as total_reps
from gym.workout_sets group by workout_id, exercise_id;

create view gym.recommendation_decisions with (security_invoker = true) as
select id as recommendation_id, branch_id, status, reviewed_by, reviewed_at
from gym.recommendations where reviewed_at is not null;

create view gym.membership_promotions with (security_invoker = true) as
select id as membership_id, promotion_id from gym.memberships where promotion_id is not null;

-- Fuentes explícitas para integraciones futuras. El linaje debe excluir tanto
-- una sesión de prueba como un artefacto marcado de prueba individualmente.
create view gym.training_evidence with (security_invoker = true) as
select w.id as workout_id, s.id as workout_set_id, s.exercise_id,
  s.actual_reps, s.actual_weight_kg, s.rir, s.rpe
from gym.workouts w join gym.workout_sets s on s.workout_id = w.id
where not w.is_test and w.confirmed_at is not null;

create view gym.technique_evidence with (security_invoker = true) as
select e.workout_id, e.workout_set_id, m.detection_id, m.metric_code, m.measured_value, m.unit
from gym.training_evidence e join gym.vision_detections d on d.workout_set_id = e.workout_set_id
join gym.technique_metrics m on m.detection_id = d.id
where not d.is_test and d.client_confirmed_at is not null;

alter table cash_sessions enable row level security;
revoke all on cash_sessions from public, anon;
grant select on cash_sessions to authenticated;
grant select, insert, update, delete on cash_sessions to service_role;
create trigger touch_updated_at before update on cash_sessions for each row execute function private.touch_updated_at();
alter table muscle_groups enable row level security;
revoke all on muscle_groups from public, anon;
grant select on muscle_groups to authenticated;
grant select, insert, update, delete on muscle_groups to service_role;
create trigger touch_updated_at before update on muscle_groups for each row execute function private.touch_updated_at();
alter table routine_days enable row level security;
revoke all on routine_days from public, anon;
grant select on routine_days to authenticated;
grant select, insert, update, delete on routine_days to service_role;
create trigger touch_updated_at before update on routine_days for each row execute function private.touch_updated_at();
alter table technique_metrics enable row level security;
revoke all on technique_metrics from public, anon;
grant select on technique_metrics to authenticated;
grant select, insert, update, delete on technique_metrics to service_role;
create trigger touch_updated_at before update on technique_metrics for each row execute function private.touch_updated_at();
alter table roles enable row level security;
revoke all on roles from public, anon;
grant select on roles to authenticated, service_role;
create policy read_catalog on roles for select to authenticated using (true);
create trigger touch_updated_at before update on roles for each row execute function private.touch_updated_at();
alter table permissions enable row level security;
revoke all on permissions from public, anon;
grant select on permissions to authenticated, service_role;
create policy read_catalog on permissions for select to authenticated using (true);
create trigger touch_updated_at before update on permissions for each row execute function private.touch_updated_at();
alter table role_permissions enable row level security;
revoke all on role_permissions from public, anon;
grant select on role_permissions to authenticated, service_role;
create policy read_catalog on role_permissions for select to authenticated using (true);
create trigger touch_updated_at before update on role_permissions for each row execute function private.touch_updated_at();
create trigger audit_change after insert or update or delete on cash_sessions
  for each row execute function private.audit_change();
create trigger audit_change after update on routines
  for each row execute function private.audit_change();

create policy read_cash_sessions on cash_sessions for select to authenticated
using (private.has_branch_permission(branch_id, 'cash.manage'));
grant insert (branch_id, opened_by, opening_amount), update (closed_by, closed_at, counted_amount)
  on cash_sessions to authenticated;
create policy open_cash_session on cash_sessions for insert to authenticated
with check (opened_by = (select auth.uid()) and private.has_branch_permission(branch_id, 'cash.manage'));
create policy close_cash_session on cash_sessions for update to authenticated
using (closed_at is null and private.has_branch_permission(branch_id, 'cash.manage'))
with check (closed_at is not null and closed_by = (select auth.uid())
  and private.has_branch_permission(branch_id, 'cash.manage'));

create policy read_muscle_groups on muscle_groups for select to authenticated using (true);
grant insert, update on muscle_groups to authenticated;
create policy manage_muscle_groups on muscle_groups for all to authenticated
using ((select private.owner())) with check ((select private.owner()));

create policy read_routine_days on routine_days for select to authenticated
using (exists (select 1 from gym.routines r where r.id = routine_id));
grant insert on routine_days to authenticated;
create policy create_routine_days on routine_days for insert to authenticated
with check (exists (select 1 from gym.routines r where r.id = routine_id
  and private.has_branch_permission(r.branch_id, 'routine.schedule')));

grant update (assigned_from, assigned_until) on routines to authenticated;
create policy schedule_routine on routines for update to authenticated
using (private.has_branch_permission(branch_id, 'routine.schedule'))
with check (private.has_branch_permission(branch_id, 'routine.schedule'));

create policy read_technique_metrics on technique_metrics for select to authenticated
using (exists (select 1 from gym.vision_detections d where d.id = detection_id));

grant select on cash_session_balances, routine_assignments, user_branch_roles, workout_exercises,
  recommendation_decisions, membership_promotions to authenticated, service_role;
revoke all on training_evidence, technique_evidence from public, anon, authenticated;
grant select on training_evidence, technique_evidence to service_role;

revoke execute on function private.validate_cash_movement(), private.add_first_routine_day(),
  private.default_routine_day(), private.set_cash_closing_time() from public, anon, authenticated;
reset search_path;
notify pgrst, 'reload schema';
