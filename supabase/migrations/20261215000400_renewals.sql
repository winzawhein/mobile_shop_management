alter table public.ff_shops add column renewal jsonb;

-- Lock the shop so duplicate approvals cannot extend access twice.
create function public.ff_renew(a uuid, sid uuid, op text, days integer, ticket uuid, expected bigint)
returns jsonb language plpgsql security invoker set search_path='' as $$
declare s public.ff_shops%rowtype; r jsonb; delta int;
 today date:=(clock_timestamp() at time zone 'Asia/Yangon')::date;
begin
 if op in ('request','withdraw') then
   perform 1 from public.ff_members where id=a and shop=sid and role='manager' and enabled and not admin_blocked for share;
 elsif op in ('approve','reject') then
   perform 1 from public.ff_admins where id=a;
 else raise exception 'invalid'; end if;
 if not found then raise exception 'denied'; end if;
 select * into strict s from public.ff_shops where id=sid for update;
 if not s.enabled and op<>'reject' then raise exception 'denied'; end if;
 r:=s.renewal;
 if op='request' then
   if days is null or days not in (30,90,365) then raise exception 'invalid'; end if;
   if r->>'status'='pending' then return r; end if;
   r:=jsonb_build_object('id',gen_random_uuid(),'days',days,'status','pending','date',today);
 else
   if r->>'status' is distinct from 'pending' or ticket is null or (r->>'id')::uuid<>ticket then raise exception 'conflict'; end if;
   if op in ('approve','reject') and expected is distinct from s.admin_version then raise exception 'conflict'; end if;
   if op='approve' then
     delta:=(r->>'days')::int;
     s.valid_until:=greatest(today-1,coalesce(s.valid_until,today-1))+delta;
     s.plan:='subscription';
   end if;
   r:=r||jsonb_build_object('status',case op when 'approve' then 'approved' when 'withdraw' then 'withdrawn' else 'rejected' end);
 end if;
 update public.ff_shops set renewal=r,admin_version=admin_version+1,valid_until=s.valid_until,plan=s.plan where id=sid;
 insert into public.ff_admin_log(actor,shop,action,enabled,valid_until,detail) values(a,sid,op,s.enabled,s.valid_until,(r->>'days')||' ရက်');
 return r;
end $$;
revoke all on function public.ff_renew from public,anon,authenticated;
grant execute on function public.ff_renew to service_role;
