alter table public.ff_shops add column enabled boolean not null default true,
 add column valid_until date, add column admin_version bigint not null default 0;
create table public.ff_admins(id uuid primary key references auth.users on delete cascade);
create table public.ff_admin_log (
 id bigint generated always as identity primary key, actor uuid not null,
 shop uuid not null references public.ff_shops, action text not null, enabled boolean not null,
 valid_until date, created_at timestamptz default now() not null
);
alter table public.ff_admins enable row level security;
alter table public.ff_admin_log enable row level security;
revoke all on public.ff_admins,public.ff_admin_log from public,anon,authenticated;
grant select on public.ff_admins,public.ff_admin_log to service_role;
grant insert on public.ff_admin_log to service_role;

-- Grant only the verified, existing FAST FIX owner UUID.
insert into public.ff_admins select id from public.ff_members
 where id='5b73f247-9cb1-4453-910a-93028b560bed' and role='manager' and enabled;

create function public.ff_admin_change(a uuid, op text, sid uuid, expected bigint,
 until_day date, on_off boolean, owner_id uuid, store_name text, person text, email text)
returns uuid language plpgsql security invoker set search_path='' as $$
declare s public.ff_shops%rowtype;
begin
 if not exists(select 1 from public.ff_admins where id=a) then raise exception 'denied'; end if;
 if op='create' then
   insert into public.ff_shops(name,valid_until) values(store_name,until_day) returning * into s;
   insert into public.ff_members(id,shop,name,login,role) values(owner_id,s.id,person,email,'manager');
 elsif op in ('toggle','expiry') then
   update public.ff_shops set
   enabled=case when op='toggle' then on_off else enabled end,
   valid_until=case when op='expiry' then until_day else valid_until end,
   admin_version=admin_version+1
   where id=sid and admin_version=expected returning * into s;
   if not found then raise exception 'conflict'; end if;
 else raise exception 'invalid'; end if;
 insert into public.ff_admin_log(actor,shop,action,enabled,valid_until)
 values(a,s.id,op,s.enabled,s.valid_until);
 return s.id;
end $$;
revoke all on function public.ff_admin_change from public,anon,authenticated;
grant execute on function public.ff_admin_change to service_role;
create or replace function public.ff_commit(p_shop uuid,p_actor uuid,p_role text,p_revision bigint,
 p_key uuid,p_target text,p_ledger jsonb) returns boolean
language plpgsql security invoker set search_path='' as $$
begin
 perform 1 from public.ff_members where shop=p_shop and id=p_actor and enabled and role=p_role for share;
 if not found then return false; end if;
 update public.ff_shops set ledger=p_ledger, revision=revision+1
 where id=p_shop and enabled and (valid_until is null or valid_until >= (clock_timestamp() at time zone 'Asia/Yangon')::date) and revision=p_revision and (p_ledger->>'version')::bigint=revision+1;
 if not found then return false; end if;
 insert into public.ff_operations values(p_shop,p_actor,p_key,p_target);
 return true;
end $$;
revoke all on function public.ff_commit from public,anon,authenticated;
grant execute on function public.ff_commit to service_role;
