alter table public.ff_members add column admin_blocked boolean not null default false;
alter table public.ff_shops add column plan text not null default 'free' check(plan in ('free','trial','subscription')),
 add column features jsonb not null default '{}';
update public.ff_shops set plan='subscription' where valid_until is not null;
alter table public.ff_admin_log alter column shop drop not null;
alter table public.ff_admin_log add column detail text;
create table public.ff_brand(singleton boolean primary key default true check(singleton),
 version bigint not null default 0, settings jsonb not null default '{}');
insert into public.ff_brand default values;
alter table public.ff_brand enable row level security;
revoke all on public.ff_brand from public,anon,authenticated;
grant select,update on public.ff_brand to service_role;
-- Only public appearance data is exposed before user login.
create function public.ff_appearance(known bigint) returns jsonb language sql stable
security definer set search_path='' as $$
 select jsonb_build_object('version',version,'settings',case when version<>known then settings end)
 from public.ff_brand where singleton
$$;
grant execute on function public.ff_appearance to anon,authenticated;

create function public.ff_manage(a uuid,b jsonb,owner_id uuid) returns uuid
language plpgsql security invoker set search_path='' as $$
declare op text:=b->>'action'; sid uuid:=(b->>'id')::uuid; v bigint:=(b->>'version')::bigint;
 s public.ff_shops%rowtype; label text; member_id uuid; p text:=b->>'plan';
begin
 if not exists(select 1 from public.ff_admins where id=a) then raise exception 'denied'; end if;
 if op='appearance' then
   update public.ff_brand set settings=b->'settings',version=version+1 where singleton and version=v;
   if not found then raise exception 'conflict'; end if;
   insert into public.ff_admin_log(actor,action,enabled,detail) values(a,op,true,b->'settings'->>'name');
   return a;
 end if;
 if op in ('create','expiry','toggle') then
   if op<>'toggle' and (p is null or (p='free')<>((b->>'until') is null)) then raise exception 'invalid'; end if;
   sid:=public.ff_admin_change(a,op,sid,v,(b->>'until')::date,(b->>'enabled')::boolean,owner_id,trim(b->>'shop'),trim(b->>'owner'),lower(trim(b->>'email')));
   if op<>'toggle' then
    update public.ff_shops set plan=p where id=sid;
    update public.ff_admin_log set detail=p where id=(select max(id) from public.ff_admin_log where shop=sid);
   end if;
   return sid;
 end if;
 if op='member' then
   member_id:=(b->>'member')::uuid;
   if exists(select 1 from public.ff_admins where id=member_id) then raise exception 'denied'; end if;
   update public.ff_members set admin_blocked=(b->>'blocked')::boolean where shop=sid and id=member_id returning login into label;
   if not found then raise exception 'invalid'; end if;
 elsif op<>'features' then raise exception 'invalid'; end if;
 update public.ff_shops set features=case when op='features' then b->'features' else features end,
 admin_version=admin_version+1 where id=sid and admin_version=v returning * into s;
 if not found then raise exception 'conflict'; end if;
 insert into public.ff_admin_log(actor,shop,action,enabled,valid_until,detail)
 values(a,sid,op,case when op='member' then not (b->>'blocked')::boolean else s.enabled end,s.valid_until,label);
 return sid;
end $$;
revoke all on function public.ff_manage from public,anon,authenticated;
grant execute on function public.ff_manage to service_role;
create or replace function public.ff_commit(p_shop uuid,p_actor uuid,p_role text,p_revision bigint,
 p_key uuid,p_target text,p_ledger jsonb) returns boolean
language plpgsql security invoker set search_path='' as $$
begin
 perform 1 from public.ff_members where shop=p_shop and id=p_actor and enabled and not admin_blocked and role=p_role for share;
 if not found then return false; end if;
 update public.ff_shops set ledger=p_ledger, revision=revision+1
 where id=p_shop and enabled and coalesce((features->>(case
 when p_ledger#>>'{audit,0,type}'='sale' then 'sales'
 when p_ledger#>>'{audit,0,type}' like 'stock%' then 'stock'
 when p_ledger#>>'{audit,0,type}'='cash' then 'cash' else 'repairs' end))::boolean,true) and (valid_until is null or valid_until >= (clock_timestamp() at time zone 'Asia/Yangon')::date) and revision=p_revision and (p_ledger->>'version')::bigint=revision+1;
 if not found then return false; end if;
 insert into public.ff_operations values(p_shop,p_actor,p_key,p_target);
 return true;
end $$;
revoke all on function public.ff_commit from public,anon,authenticated;
grant execute on function public.ff_commit to service_role;
