create function public.gym_connection_status() returns jsonb
language sql stable security invoker set search_path = '' as $$
  select jsonb_build_object(
    'status', 'ok',
    'database', 'supabase'
  )
$$;

create function public.gym_system_overview() returns jsonb
language sql stable security invoker set search_path = '' as $$
  select jsonb_build_object(
    'counts', jsonb_build_object(
      'branches', (select count(*) from gym.branches),
      'clients', (select count(*) from gym.clients),
      'plans', (select count(*) from gym.plans),
      'memberships', (select count(*) from gym.memberships)
    ),
    'branches', coalesce((select jsonb_agg(jsonb_build_object('code', code, 'name', name) order by code)
      from gym.branches), '[]'::jsonb),
    'plans', coalesce((select jsonb_agg(jsonb_build_object('name', name, 'duration_unit', duration_unit,
      'duration_count', duration_count) order by duration_unit, duration_count, name)
      from gym.plans), '[]'::jsonb),
    'memberships', (select coalesce(jsonb_agg(to_jsonb(s) order by s.effective_status), '[]'::jsonb)
      from (select effective_status, count(*) as total from gym.membership_status group by effective_status) s)
  )
$$;

revoke all on function public.gym_connection_status() from public;
grant execute on function public.gym_connection_status() to anon, authenticated;
revoke all on function public.gym_system_overview() from public, anon;
grant execute on function public.gym_system_overview() to authenticated;

notify pgrst, 'reload schema';
