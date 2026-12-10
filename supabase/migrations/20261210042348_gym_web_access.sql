alter table gym.profiles add column is_active boolean not null default true;
alter table gym.branches add column contact text, add column is_active boolean not null default true;
alter table gym.staff_branches add column revoked_at timestamptz;
drop index gym.one_current_staff_role;
create unique index one_current_staff_role on gym.staff_branches(staff_id,branch_id,role)
where ended_on is null and revoked_at is null;

create function private.active_account() returns boolean
language sql stable security definer set search_path = '' as $$
  select exists(select 1 from gym.profiles where id=auth.uid() and is_active)
$$;
revoke execute on function private.active_account() from public, anon;
grant execute on function private.active_account() to authenticated;

create or replace function private.owner() returns boolean
language sql stable security definer set search_path = '' as $$
  select exists(select 1 from gym.profiles where id=auth.uid() and is_owner and is_active)
$$;

create or replace function private.operates(branch uuid, required_role text default null) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists(select 1 from gym.staff s join gym.staff_branches a on a.staff_id=s.id
    join gym.branches b on b.id=a.branch_id
    where s.profile_id=auth.uid() and a.branch_id=branch and b.is_active and private.active_account()
      and a.revoked_at is null and (required_role is null or a.role=required_role)
      and private.today() between a.started_on and coalesce(a.ended_on,'infinity'::date))
$$;

do $$
declare table_name text;
begin
  for table_name in select tablename from pg_tables where schemaname='gym' loop
    execute format('create policy active_session on gym.%I as restrictive for all to authenticated using ((select private.active_account())) with check ((select private.active_account()))',table_name);
  end loop;
end $$;

create trigger audit_change after insert or update or delete on gym.branches
for each row execute function private.audit_change();

-- La administración pasa por las operaciones controladas, incluso si gym se expone.
revoke insert, update on gym.profiles, gym.branches, gym.staff_branches from authenticated;
-- La confirmación y la revisión usan funciones privilegiadas. Se exige en ellas
-- un perfil activo porque sus propietarios son roles con bypass de RLS.
create or replace function private.owns(client uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select private.active_account() and exists(select 1 from gym.clients where id=client and profile_id=auth.uid())
$$;

create or replace function private.review_recommendation(recommendation_id uuid, decision text) returns void
language plpgsql security definer set search_path = '' as $$
declare reviewer uuid;
begin
  if decision is null or decision not in ('approved','rejected') then raise check_violation; end if;
  select a.id into reviewer from gym.recommendations r
    join gym.staff_branches a on a.branch_id=r.branch_id join gym.staff s on s.id=a.staff_id
    where r.id=recommendation_id and s.profile_id=auth.uid() and a.role='trainer' and a.revoked_at is null
      and private.operates(a.branch_id,'trainer')
      and private.today() between a.started_on and coalesce(a.ended_on,'infinity'::date)
    order by a.started_on desc,a.id limit 1;
  if reviewer is null then raise insufficient_privilege; end if;
  update gym.recommendations set status=decision,reviewed_by=reviewer,reviewed_at=now()
    where id=recommendation_id and status='pending';
  if not found then raise check_violation using message='La recomendación ya fue revisada'; end if;
end $$;

create function private.require_owner() returns void
language plpgsql security invoker set search_path = '' as $$
begin
  if not private.owner() then raise insufficient_privilege; end if;
end $$;
revoke execute on function private.require_owner() from public, anon, authenticated;

create function private.portal_context() returns jsonb
language sql stable security definer set search_path = '' as $$
select jsonb_build_object('id',p.id,'name',p.full_name,'active',p.is_active,'owner',p.is_owner,
  'client',exists(select 1 from gym.clients where profile_id=p.id),
  'branches',coalesce((select jsonb_agg(jsonb_build_object('id', b.id, 'code', b.code, 'name', b.name, 'address', b.address,
    'contact', b.contact, 'active', b.is_active,
    'roles', array(select distinct a.role from gym.staff s join gym.staff_branches a on s.id=a.staff_id
      where s.profile_id=p.id and a.branch_id=b.id and a.revoked_at is null
        and private.today() between a.started_on and coalesce(a.ended_on,'infinity'::date) order by a.role))
    order by b.name,b.id) from gym.branches b
    where p.is_owner or (b.is_active and (private.operates(b.id) or
      exists(select 1 from gym.clients c join gym.client_assignments a on c.id=a.client_id
        where c.profile_id=p.id and a.branch_id=b.id
          and private.today() between a.started_on and coalesce(a.ended_on,'infinity'::date))))),'[]'::jsonb))
  from gym.profiles p where p.id=auth.uid() and p.is_active
$$;
create function public.portal_context() returns jsonb
language sql stable security invoker set search_path = '' as $$
  select private.portal_context()
$$;
revoke all on function private.portal_context(), public.portal_context() from public, anon;
grant execute on function private.portal_context(), public.portal_context() to authenticated;

create function private.portal_users(query_text text, role_filter text, state_filter text, page_number integer) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
begin
  perform private.require_owner();
  return (
    with directory as (
      select p.id, p.full_name as name, u.email, p.is_active as active, p.is_owner as owner,
        exists(select 1 from gym.clients c where c.profile_id=p.id) as client,
        coalesce((select jsonb_agg(jsonb_build_object('id',a.id,'branch_id',a.branch_id,'role',a.role)
          order by a.branch_id,a.role) from gym.staff s join gym.staff_branches a on a.staff_id=s.id
          where s.profile_id=p.id and a.revoked_at is null
          and private.today() between a.started_on and coalesce(a.ended_on,'infinity'::date)),'[]'::jsonb) assignments
      from gym.profiles p join auth.users u on p.id=u.id
      where position(lower(coalesce(query_text,'')) in lower(p.full_name || ' ' || coalesce(u.email,'')))>0
        and (state_filter='' or p.is_active=(state_filter='active'))
    ), filtered as (
      select * from directory where role_filter='' or (role_filter='owner' and owner)
        or (role_filter='client' and client) or assignments @> jsonb_build_array(jsonb_build_object('role',role_filter))
    )
    select jsonb_build_object('total',(select count(*) from filtered),'rows',
      coalesce((select jsonb_agg(to_jsonb(page) order by name,id) from (
        select * from filtered order by name,id limit 25 offset ((greatest(1,least(page_number,10000))-1)*25)
      ) page),'[]'::jsonb))
  );
end;
$$;
create function public.portal_users(query_text text, role_filter text, state_filter text, page_number integer) returns jsonb
language sql stable security invoker set search_path = '' as $$
  select private.portal_users(query_text,role_filter,state_filter,page_number)
$$;
revoke all on function private.portal_users(text,text,text,integer), public.portal_users(text,text,text,integer) from public, anon;
grant execute on function private.portal_users(text,text,text,integer), public.portal_users(text,text,text,integer) to authenticated;

create function private.portal_save_branch(branch_id uuid, branch_code text, branch_name text, branch_address text, branch_contact text, branch_active boolean) returns uuid
language plpgsql security definer set search_path = '' as $$
declare result uuid;
begin
  perform private.require_owner();
  if upper(btrim(branch_code)) !~ '^[A-Z0-9_-]{2,24}$'
    or char_length(btrim(branch_name)) not between 2 and 100
    or char_length(btrim(branch_address)) not between 4 and 180
    or char_length(btrim(branch_contact)) > 120 then raise check_violation; end if;
  if branch_id is null then
    insert into gym.branches(code,name,address,contact,is_active)
    values(upper(btrim(branch_code)),btrim(branch_name),btrim(branch_address),nullif(btrim(branch_contact),''),branch_active)
    returning id into result;
  else
    update gym.branches b set code=upper(btrim(branch_code)),name=btrim(branch_name),address=btrim(branch_address),
      contact=nullif(btrim(branch_contact),''),is_active=branch_active where b.id=branch_id returning id into result;
    if not found then raise no_data_found; end if;
  end if;
  return result;
end;
$$;
create function public.portal_save_branch(branch_id uuid, branch_code text, branch_name text, branch_address text, branch_contact text, branch_active boolean) returns uuid
language sql security invoker set search_path = '' as $$
  select private.portal_save_branch(branch_id,branch_code,branch_name,branch_address,branch_contact,branch_active)
$$;
revoke all on function private.portal_save_branch(uuid,text,text,text,text,boolean), public.portal_save_branch(uuid,text,text,text,text,boolean) from public, anon;
grant execute on function private.portal_save_branch(uuid,text,text,text,text,boolean), public.portal_save_branch(uuid,text,text,text,text,boolean) to authenticated;

create function private.portal_update_user(target_id uuid, target_name text, target_active boolean, target_owner boolean) returns void
language plpgsql security definer set search_path = '' as $$
begin
  perform pg_advisory_xact_lock(9122002);
  perform private.require_owner();
  if char_length(btrim(target_name)) not between 2 and 120 then raise check_violation; end if;
  if target_id=auth.uid() and (not target_active or not target_owner)
  then raise check_violation using message='El dueño no puede revocar su propio acceso'; end if;
  update gym.profiles set full_name=btrim(target_name),is_active=target_active,is_owner=target_owner
  where id=target_id;
  if not found then raise no_data_found; end if;
end;
$$;
create function public.portal_update_user(target_id uuid, target_name text, target_active boolean, target_owner boolean) returns void
language sql security invoker set search_path = '' as $$
  select private.portal_update_user(target_id,target_name,target_active,target_owner)
$$;
revoke all on function private.portal_update_user(uuid,text,boolean,boolean), public.portal_update_user(uuid,text,boolean,boolean) from public, anon;
grant execute on function private.portal_update_user(uuid,text,boolean,boolean), public.portal_update_user(uuid,text,boolean,boolean) to authenticated;

create function private.portal_assign_staff(target_id uuid, location_id uuid, staff_role text) returns void
language plpgsql security definer set search_path = '' as $$
declare employee_id uuid;
begin
  perform pg_advisory_xact_lock(9122002);
  perform private.require_owner();
  if staff_role not in ('reception','trainer') or staff_role is null then raise check_violation; end if;
  if not exists(select 1 from gym.profiles where id=target_id and is_active)
    or not exists(select 1 from gym.branches where id=location_id and is_active) then raise check_violation; end if;
  insert into gym.staff(profile_id,job_title) values(target_id,'Personal')
    on conflict(profile_id) do nothing;
  select id into employee_id from gym.staff where profile_id=target_id;
  if not exists(select 1 from gym.staff_branches where staff_id=employee_id and branch_id=location_id
    and role=staff_role and revoked_at is null
    and private.today() between started_on and coalesce(ended_on,'infinity'::date)) then
    insert into gym.staff_branches(staff_id,branch_id,role) values(employee_id,location_id,staff_role);
  end if;
end;
$$;
create function public.portal_assign_staff(target_id uuid, location_id uuid, staff_role text) returns void
language sql security invoker set search_path = '' as $$
  select private.portal_assign_staff(target_id,location_id,staff_role)
$$;
revoke all on function private.portal_assign_staff(uuid,uuid,text), public.portal_assign_staff(uuid,uuid,text) from public, anon;
grant execute on function private.portal_assign_staff(uuid,uuid,text), public.portal_assign_staff(uuid,uuid,text) to authenticated;

create function private.portal_revoke_assignment(assignment_id uuid) returns void
language plpgsql security definer set search_path = '' as $$
begin
  perform pg_advisory_xact_lock(9122002);
  perform private.require_owner();
  update gym.staff_branches set revoked_at=clock_timestamp()
  where id=assignment_id and revoked_at is null;
  if not found then raise no_data_found; end if;
end;
$$;
create function public.portal_revoke_assignment(assignment_id uuid) returns void
language sql security invoker set search_path = '' as $$
  select private.portal_revoke_assignment(assignment_id)
$$;
revoke all on function private.portal_revoke_assignment(uuid), public.portal_revoke_assignment(uuid) from public, anon;
grant execute on function private.portal_revoke_assignment(uuid), public.portal_revoke_assignment(uuid) to authenticated;

notify pgrst, 'reload schema';
