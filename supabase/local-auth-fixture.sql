-- Solo para PostgreSQL embebido. Nunca ejecutar en un proyecto Supabase.
create role anon nologin;
create role authenticated nologin;
create role service_role nologin bypassrls;
create schema auth;
create table auth.users (id uuid primary key, email text not null unique);
create function auth.uid() returns uuid language sql stable set search_path = ''
as $$ select nullif(current_setting('request.jwt.claim.sub', true), '')::uuid $$;
grant usage on schema auth to authenticated, service_role;
insert into auth.users(id,email)
select md5('gym-sprint01-local:' || i)::uuid, format('gym-demo-%s@example.test',i)
from generate_series(1,23) i;
