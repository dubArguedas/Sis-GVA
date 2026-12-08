set search_path = gym, pg_catalog;

create function private.membership_end(start_date date, unit text, quantity integer)
returns date language sql immutable strict set search_path = '' as $$
  select case unit when 'month' then
    (start_date + make_interval(months => quantity))::date - 1
  when 'day' then start_date + quantity - 1 end
$$;

create function private.contract_membership() returns trigger language plpgsql
set search_path = '' as $$
declare
  plan gym.plans%rowtype;
  price gym.plan_prices%rowtype;
  promo gym.promotions%rowtype;
begin
  select * into strict plan from gym.plans where id = new.plan_id and enabled;
  select * into strict price from gym.plan_prices
    where plan_id = new.plan_id and valid_from <= new.starts_on
    order by valid_from desc limit 1;
  new.price_id := price.id;
  new.duration_unit := plan.duration_unit;
  new.duration_count := plan.duration_count;
  new.ends_on := private.membership_end(new.starts_on, plan.duration_unit, plan.duration_count);
  new.contracted_amount := price.amount;
  if new.promotion_id is not null then
    select * into strict promo from gym.promotions where id = new.promotion_id
      and (plan_id is null or plan_id = new.plan_id)
      and (branch_id is null or branch_id = new.branch_id)
      and new.starts_on between starts_on and ends_on;
    new.contracted_amount := round(price.amount * (100 - promo.discount_pct) / 100, 2);
  end if;
  if new.renewed_from is not null and not exists (
    select 1 from gym.memberships m where m.id = new.renewed_from
      and m.client_id = new.client_id and m.ends_on < new.starts_on
  ) then raise check_violation using message = 'La renovación debe seguir al contrato anterior'; end if;
  return new;
end $$;
create trigger contract_membership before insert on memberships
for each row execute function private.contract_membership();

create function private.check_attendance() returns trigger language plpgsql
set search_path = '' as $$
begin
  if not exists (select 1 from gym.memberships m where m.id = new.membership_id
    and m.status = 'approved' and new.attended_on between m.starts_on and m.ends_on)
  then raise check_violation using message = 'Membresía no vigente para la fecha'; end if;
  return new;
end $$;
create trigger check_attendance before insert or update on attendance
for each row execute function private.check_attendance();

create function private.check_trainer() returns trigger language plpgsql security definer
set search_path = '' as $$
declare assignment_id uuid;
begin
  if tg_table_name = 'recommendations' then
    assignment_id := new.reviewed_by;
  else
    assignment_id := new.trainer_assignment_id;
  end if;
  if assignment_id is not null and not exists (
    select 1 from gym.staff_branches a join gym.staff s on s.id = a.staff_id
    where a.id = assignment_id and a.role = 'trainer'
      and (auth.uid() is null or private.owner() or s.profile_id = auth.uid())
  ) then raise check_violation using message = 'La asignación requiere un entrenador'; end if;
  return new;
end $$;

create trigger check_trainer before insert or update on assessments for each row execute function private.check_trainer();
create trigger check_trainer before insert or update on routines for each row execute function private.check_trainer();
create trigger check_trainer before insert or update on client_assignments for each row execute function private.check_trainer();
create trigger check_trainer before insert or update on recommendations for each row execute function private.check_trainer();

create function private.lock_workout_set() returns trigger language plpgsql security definer
set search_path = '' as $$
declare
  workout uuid;
  confirmation timestamptz;
begin
  if tg_op = 'UPDATE' and new.workout_id <> old.workout_id then
    raise check_violation using message = 'No se puede trasladar una serie de sesión';
  end if;
  workout := case when tg_op = 'DELETE' then old.workout_id else new.workout_id end;
  select confirmed_at into confirmation from gym.workouts where id = workout for update;
  if confirmation is not null then
    raise check_violation using message = 'Las series confirmadas son definitivas';
  end if;
  if tg_op = 'DELETE' then return old; end if;
  return new;
end $$;
create trigger lock_workout_set before insert or update or delete on workout_sets
for each row execute function private.lock_workout_set();

create function private.confirm_workout(workout uuid) returns timestamptz
language plpgsql security definer set search_path = '' as $$
declare
  result timestamptz;
begin
  select w.confirmed_at into result from gym.workouts w
    where w.id = workout and private.owns(w.client_id) for update;
  if not found then raise insufficient_privilege; end if;
  if result is not null then return result; end if;
  if not exists (select 1 from gym.workout_sets s where s.workout_id = workout)
  then raise check_violation using message = 'La sesión necesita al menos una serie'; end if;
  update gym.workouts set confirmed_at = clock_timestamp()
    where id = workout returning confirmed_at into result;
  return result;
end $$;

create function gym.confirm_workout(workout uuid) returns timestamptz
language sql set search_path = '' as $$ select private.confirm_workout(workout) $$;

create function private.review_recommendation(recommendation_id uuid, decision text) returns void
language plpgsql security definer set search_path = '' as $$
declare reviewer uuid;
begin
  if decision is null or decision not in ('approved','rejected') then raise check_violation; end if;
  select a.id into reviewer from gym.recommendations r
    join gym.staff_branches a on a.branch_id = r.branch_id
    join gym.staff s on s.id = a.staff_id
    where r.id = recommendation_id and s.profile_id = (select auth.uid())
      and a.role = 'trainer' and private.today() between a.started_on and coalesce(a.ended_on, 'infinity'::date)
    order by a.started_on desc, a.id limit 1;
  if reviewer is null then raise insufficient_privilege; end if;
  update gym.recommendations set status = decision, reviewed_by = reviewer, reviewed_at = now()
    where id = recommendation_id and status = 'pending';
  if not found then raise check_violation using message = 'La recomendación ya fue revisada'; end if;
end $$;

create function gym.review_recommendation(recommendation_id uuid, decision text) returns void
language sql set search_path = '' as $$ select private.review_recommendation(recommendation_id, decision) $$;

create function private.touch_updated_at() returns trigger language plpgsql
set search_path = '' as $$ begin new.updated_at := now(); return new; end $$;

create function private.audit_change() returns trigger language plpgsql security definer
set search_path = '' as $$
begin
  insert into gym.audit_events(actor_id, table_name, row_id, action)
  values (auth.uid(), tg_table_name, case when tg_op = 'DELETE' then old.id else new.id end, tg_op);
  return null;
end $$;

create trigger touch_updated_at before update on branches for each row execute function private.touch_updated_at();
create trigger touch_updated_at before update on profiles for each row execute function private.touch_updated_at();
create trigger touch_updated_at before update on staff for each row execute function private.touch_updated_at();
create trigger touch_updated_at before update on staff_branches for each row execute function private.touch_updated_at();
create trigger touch_updated_at before update on clients for each row execute function private.touch_updated_at();
create trigger touch_updated_at before update on client_assignments for each row execute function private.touch_updated_at();
create trigger touch_updated_at before update on plans for each row execute function private.touch_updated_at();
create trigger touch_updated_at before update on plan_prices for each row execute function private.touch_updated_at();
create trigger touch_updated_at before update on promotions for each row execute function private.touch_updated_at();
create trigger touch_updated_at before update on memberships for each row execute function private.touch_updated_at();
create trigger touch_updated_at before update on payment_methods for each row execute function private.touch_updated_at();
create trigger touch_updated_at before update on payments for each row execute function private.touch_updated_at();
create trigger touch_updated_at before update on receipts for each row execute function private.touch_updated_at();
create trigger touch_updated_at before update on cash_movements for each row execute function private.touch_updated_at();
create trigger touch_updated_at before update on attendance for each row execute function private.touch_updated_at();
create trigger touch_updated_at before update on equipment for each row execute function private.touch_updated_at();
create trigger touch_updated_at before update on maintenance for each row execute function private.touch_updated_at();
create trigger touch_updated_at before update on assessments for each row execute function private.touch_updated_at();
create trigger touch_updated_at before update on body_measurements for each row execute function private.touch_updated_at();
create trigger touch_updated_at before update on goals for each row execute function private.touch_updated_at();
create trigger touch_updated_at before update on exercises for each row execute function private.touch_updated_at();
create trigger touch_updated_at before update on routines for each row execute function private.touch_updated_at();
create trigger touch_updated_at before update on routine_exercises for each row execute function private.touch_updated_at();
create trigger touch_updated_at before update on workouts for each row execute function private.touch_updated_at();
create trigger touch_updated_at before update on workout_sets for each row execute function private.touch_updated_at();
create trigger touch_updated_at before update on vision_detections for each row execute function private.touch_updated_at();
create trigger touch_updated_at before update on recommendations for each row execute function private.touch_updated_at();
create trigger touch_updated_at before update on notifications for each row execute function private.touch_updated_at();
create trigger touch_updated_at before update on settings for each row execute function private.touch_updated_at();
create trigger audit_change after insert or update or delete on profiles for each row execute function private.audit_change();
create trigger audit_change after insert or update or delete on staff_branches for each row execute function private.audit_change();
create trigger audit_change after insert or update or delete on client_assignments for each row execute function private.audit_change();
create trigger audit_change after insert or update or delete on plan_prices for each row execute function private.audit_change();
create trigger audit_change after insert or update or delete on memberships for each row execute function private.audit_change();
create trigger audit_change after insert or update or delete on payments for each row execute function private.audit_change();
create trigger audit_change after insert or update or delete on receipts for each row execute function private.audit_change();
create trigger audit_change after insert or update or delete on cash_movements for each row execute function private.audit_change();
create trigger audit_change after insert or update or delete on assessments for each row execute function private.audit_change();
create trigger audit_change after insert or update or delete on workouts for each row execute function private.audit_change();
create trigger audit_change after insert or update or delete on recommendations for each row execute function private.audit_change();
create trigger audit_change after insert or update or delete on settings for each row execute function private.audit_change();

create view membership_status with (security_invoker = true) as
select m.*, case when status <> 'approved' then status
  when private.today() < starts_on then 'scheduled'
  when private.today() > ends_on then 'expired'
  else 'active' end as effective_status
from memberships m;

create view physical_progress with (security_invoker = true) as
select client_id, branch_id, assessed_on, weight_kg, bmi,
  weight_kg - lag(weight_kg) over (partition by client_id order by assessed_on, created_at, id) as weight_change_kg
from assessments;

create view cash_daily with (security_invoker = true) as
select branch_id, (occurred_at at time zone 'America/La_Paz')::date as business_date,
  sum(case when direction = 'income' then amount else -amount end) as net_amount
from cash_movements group by 1, 2;

revoke execute on all functions in schema private from public;
revoke execute on function gym.confirm_workout(uuid), gym.review_recommendation(uuid,text) from public, anon;
grant execute on function private.membership_end(date,text,integer) to authenticated, service_role;
grant execute on function gym.confirm_workout(uuid), private.confirm_workout(uuid),
  gym.review_recommendation(uuid,text), private.review_recommendation(uuid,text) to authenticated;
grant select on membership_status, physical_progress, cash_daily to authenticated, service_role;
reset search_path;
