set search_path = gym, pg_catalog;
create function private.owner() returns boolean language sql stable security definer
set search_path = '' as $$
  select exists (select 1 from gym.profiles where id = (select auth.uid()) and is_owner)
$$;
create function private.owns(client uuid) returns boolean language sql stable security definer
set search_path = '' as $$
  select exists (select 1 from gym.clients where id = client and profile_id = (select auth.uid()))
$$;
create function private.operates(branch uuid, required_role text default null) returns boolean language sql stable security definer
set search_path = '' as $$
  select exists (
    select 1 from gym.staff s join gym.staff_branches a on a.staff_id = s.id
    where s.profile_id = (select auth.uid()) and a.branch_id = branch
      and (required_role is null or a.role = required_role)
      and private.today() between a.started_on and coalesce(a.ended_on, 'infinity'::date)
  )
$$;

revoke execute on all functions in schema private from public;
grant execute on function private.today(), private.owner(), private.owns(uuid), private.operates(uuid,text) to authenticated, service_role;
grant select on all tables in schema gym to authenticated;
grant select, insert, update, delete on all tables in schema gym to service_role;

alter table branches enable row level security;
create policy read_rows on branches for select to authenticated using ((select private.owner()) or (private.operates(id) or exists (select 1 from gym.client_assignments a where a.branch_id = branches.id and private.owns(a.client_id))));
alter table profiles enable row level security;
create policy read_rows on profiles for select to authenticated using ((select private.owner()) or (id = (select auth.uid())));
alter table staff enable row level security;
create policy read_rows on staff for select to authenticated using ((select private.owner()) or (profile_id = (select auth.uid())));
alter table staff_branches enable row level security;
create policy read_rows on staff_branches for select to authenticated using ((select private.owner()) or (exists (select 1 from gym.staff s where s.id = staff_id and s.profile_id = (select auth.uid()))));
alter table clients enable row level security;
create policy read_rows on clients for select to authenticated using ((select private.owner()) or (private.owns(id) or exists (select 1 from gym.client_assignments a where a.client_id = clients.id and private.operates(a.branch_id))));
alter table client_assignments enable row level security;
create policy read_rows on client_assignments for select to authenticated using ((select private.owner()) or (private.owns(client_id) or private.operates(branch_id)));
alter table plans enable row level security;
create policy read_rows on plans for select to authenticated using ((select private.owner()) or (enabled));
alter table plan_prices enable row level security;
create policy read_rows on plan_prices for select to authenticated using ((select private.owner()) or (exists (select 1 from gym.plans p where p.id = plan_id)));
alter table promotions enable row level security;
create policy read_rows on promotions for select to authenticated using ((select private.owner()) or (private.today() between starts_on and ends_on and (branch_id is null or private.operates(branch_id) or exists (select 1 from gym.client_assignments a where a.branch_id = promotions.branch_id and private.owns(a.client_id)))));
alter table memberships enable row level security;
create policy read_rows on memberships for select to authenticated using ((select private.owner()) or (private.owns(client_id) or private.operates(branch_id, 'reception')));
alter table payment_methods enable row level security;
create policy read_rows on payment_methods for select to authenticated using ((select private.owner()) or (enabled));
alter table payments enable row level security;
create policy read_rows on payments for select to authenticated using ((select private.owner()) or (private.owns(client_id) or private.operates(branch_id, 'reception')));
alter table receipts enable row level security;
create policy read_rows on receipts for select to authenticated using ((select private.owner()) or (exists (select 1 from gym.payments p where p.id = payment_id)));
alter table cash_movements enable row level security;
create policy read_rows on cash_movements for select to authenticated using ((select private.owner()) or (private.operates(branch_id, 'reception')));
alter table attendance enable row level security;
create policy read_rows on attendance for select to authenticated using ((select private.owner()) or (private.owns(client_id) or private.operates(branch_id)));
alter table equipment enable row level security;
create policy read_rows on equipment for select to authenticated using ((select private.owner()) or (private.operates(branch_id)));
alter table maintenance enable row level security;
create policy read_rows on maintenance for select to authenticated using ((select private.owner()) or (exists (select 1 from gym.equipment p where p.id = equipment_id)));
alter table assessments enable row level security;
create policy read_rows on assessments for select to authenticated using ((select private.owner()) or (private.owns(client_id) or private.operates(branch_id, 'trainer')));
alter table body_measurements enable row level security;
create policy read_rows on body_measurements for select to authenticated using ((select private.owner()) or (exists (select 1 from gym.assessments p where p.id = assessment_id)));
alter table goals enable row level security;
create policy read_rows on goals for select to authenticated using ((select private.owner()) or (private.owns(client_id) or private.operates(branch_id, 'trainer')));
alter table exercises enable row level security;
create policy read_rows on exercises for select to authenticated using ((select private.owner()) or (true));
alter table routines enable row level security;
create policy read_rows on routines for select to authenticated using ((select private.owner()) or (private.owns(client_id) or private.operates(branch_id, 'trainer')));
alter table routine_exercises enable row level security;
create policy read_rows on routine_exercises for select to authenticated using ((select private.owner()) or (exists (select 1 from gym.routines p where p.id = routine_id)));
alter table workouts enable row level security;
create policy read_rows on workouts for select to authenticated using ((select private.owner()) or (private.owns(client_id) or private.operates(branch_id, 'trainer')));
alter table workout_sets enable row level security;
create policy read_rows on workout_sets for select to authenticated using ((select private.owner()) or (exists (select 1 from gym.workouts p where p.id = workout_id)));
alter table vision_detections enable row level security;
create policy read_rows on vision_detections for select to authenticated using ((select private.owner()) or (exists (select 1 from gym.workout_sets p where p.id = workout_set_id)));
alter table recommendations enable row level security;
create policy read_rows on recommendations for select to authenticated using ((select private.owner()) or (private.operates(branch_id, 'trainer') or (private.owns(client_id) and status = 'approved')));
alter table notifications enable row level security;
create policy read_rows on notifications for select to authenticated using ((select private.owner()) or (profile_id = (select auth.uid())));
alter table settings enable row level security;
create policy read_rows on settings for select to authenticated using ((select private.owner()));
alter table audit_events enable row level security;
create policy read_rows on audit_events for select to authenticated using ((select private.owner()));
grant insert, update on branches to authenticated;
create policy owner_insert on branches for insert to authenticated with check ((select private.owner()));
create policy owner_update on branches for update to authenticated using ((select private.owner())) with check ((select private.owner()));
grant insert, update on profiles to authenticated;
create policy owner_insert on profiles for insert to authenticated with check ((select private.owner()));
create policy owner_update on profiles for update to authenticated using ((select private.owner())) with check ((select private.owner()));
grant insert, update on staff to authenticated;
create policy owner_insert on staff for insert to authenticated with check ((select private.owner()));
create policy owner_update on staff for update to authenticated using ((select private.owner())) with check ((select private.owner()));
grant insert, update on staff_branches to authenticated;
create policy owner_insert on staff_branches for insert to authenticated with check ((select private.owner()));
create policy owner_update on staff_branches for update to authenticated using ((select private.owner())) with check ((select private.owner()));
grant insert, update on clients to authenticated;
create policy owner_insert on clients for insert to authenticated with check ((select private.owner()));
create policy owner_update on clients for update to authenticated using ((select private.owner())) with check ((select private.owner()));
grant insert, update on client_assignments to authenticated;
create policy owner_insert on client_assignments for insert to authenticated with check ((select private.owner()));
create policy owner_update on client_assignments for update to authenticated using ((select private.owner())) with check ((select private.owner()));
grant insert, update on plans to authenticated;
create policy owner_insert on plans for insert to authenticated with check ((select private.owner()));
create policy owner_update on plans for update to authenticated using ((select private.owner())) with check ((select private.owner()));
grant insert, update on plan_prices to authenticated;
create policy owner_insert on plan_prices for insert to authenticated with check ((select private.owner()));
create policy owner_update on plan_prices for update to authenticated using ((select private.owner())) with check ((select private.owner()));
grant insert, update on promotions to authenticated;
create policy owner_insert on promotions for insert to authenticated with check ((select private.owner()));
create policy owner_update on promotions for update to authenticated using ((select private.owner())) with check ((select private.owner()));
grant insert, update on payment_methods to authenticated;
create policy owner_insert on payment_methods for insert to authenticated with check ((select private.owner()));
create policy owner_update on payment_methods for update to authenticated using ((select private.owner())) with check ((select private.owner()));
grant insert, update on equipment to authenticated;
create policy owner_insert on equipment for insert to authenticated with check ((select private.owner()));
create policy owner_update on equipment for update to authenticated using ((select private.owner())) with check ((select private.owner()));
grant insert, update on maintenance to authenticated;
create policy owner_insert on maintenance for insert to authenticated with check ((select private.owner()));
create policy owner_update on maintenance for update to authenticated using ((select private.owner())) with check ((select private.owner()));
grant insert, update on exercises to authenticated;
create policy owner_insert on exercises for insert to authenticated with check ((select private.owner()));
create policy owner_update on exercises for update to authenticated using ((select private.owner())) with check ((select private.owner()));
grant insert, update on settings to authenticated;
create policy owner_insert on settings for insert to authenticated with check ((select private.owner()));
create policy owner_update on settings for update to authenticated using ((select private.owner())) with check ((select private.owner()));
grant insert, update on notifications to authenticated;
create policy owner_insert on notifications for insert to authenticated with check ((select private.owner()));
create policy owner_update on notifications for update to authenticated using ((select private.owner())) with check ((select private.owner()));
grant insert on memberships to authenticated;
create policy create_record on memberships for insert to authenticated with check ((select private.owner()) or (private.operates(branch_id, 'reception')));
grant insert on payments to authenticated;
create policy create_record on payments for insert to authenticated with check ((select private.owner()) or (private.operates(branch_id, 'reception') and received_by = (select auth.uid())));
grant insert on cash_movements to authenticated;
create policy create_record on cash_movements for insert to authenticated with check ((select private.owner()) or (private.operates(branch_id, 'reception') and responsible_id = (select auth.uid())));
grant insert on attendance to authenticated;
create policy create_record on attendance for insert to authenticated with check ((select private.owner()) or (private.operates(branch_id, 'reception') and recorded_by = (select auth.uid())));
grant insert on assessments to authenticated;
create policy create_record on assessments for insert to authenticated with check ((select private.owner()) or (private.operates(branch_id, 'trainer')));
grant insert on goals to authenticated;
create policy create_record on goals for insert to authenticated with check ((select private.owner()) or (private.operates(branch_id, 'trainer')));
grant insert on routines to authenticated;
create policy create_record on routines for insert to authenticated with check ((select private.owner()) or (private.operates(branch_id, 'trainer')));

grant insert (routine_id, client_id, branch_id, performed_at) on workouts to authenticated;
create policy create_workout on workouts for insert to authenticated with check (
  private.owns(client_id) and exists (
    select 1 from client_assignments a where a.client_id = workouts.client_id
      and a.branch_id = workouts.branch_id and a.ended_on is null and a.started_on <= private.today()
  )
);
grant insert on workout_sets to authenticated;
create policy create_set on workout_sets for insert to authenticated with check (
  exists (select 1 from workouts w where w.id = workout_id and private.owns(w.client_id) and w.confirmed_at is null)
);
grant insert on routine_exercises to authenticated;
create policy prescribe_exercise on routine_exercises for insert to authenticated with check (
  exists (select 1 from routines r where r.id = routine_id
    and ((select private.owner()) or private.operates(r.branch_id, 'trainer')))
);
grant insert on receipts to authenticated;
create policy issue_receipt on receipts for insert to authenticated with check (
  exists (select 1 from payments p where p.id = payment_id
    and ((select private.owner()) or private.operates(p.branch_id, 'reception')))
);
grant insert on body_measurements to authenticated;
create policy record_measurement on body_measurements for insert to authenticated with check (
  exists (select 1 from assessments a where a.id = assessment_id
    and ((select private.owner()) or private.operates(a.branch_id, 'trainer')))
);

reset search_path;
