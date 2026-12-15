create table public.ff_billing (
 singleton boolean primary key default true check(singleton),
 version bigint not null default 0,
 prices jsonb not null default '{}',
 accounts jsonb not null default '[]'
);
insert into public.ff_billing default values;
-- Kept out of the shop ledger, backup, profile, and all list responses.
create table public.ff_transfers (
 ticket uuid primary key, shop uuid not null references public.ff_shops,
 submitted_by uuid not null, snapshot jsonb not null, jpeg text not null,
 created_at timestamptz not null default now(),
 check(length(jpeg) between 100 and 420000 and jpeg like '/9j/%')
);
alter table public.ff_billing enable row level security;
alter table public.ff_transfers enable row level security;
revoke all on public.ff_billing,public.ff_transfers from public,anon,authenticated;
grant select,update on public.ff_billing to service_role;
grant insert,select on public.ff_transfers to service_role;
create function public.ff_set_billing(a uuid,expected bigint,rates jsonb,wallets jsonb)
returns bigint language plpgsql security invoker set search_path='' as $$
declare v bigint;
begin
 if not exists(select 1 from public.ff_admins where id=a) then raise exception 'denied';end if;
 update public.ff_billing set prices=rates,accounts=wallets,version=version+1
 where singleton and version=expected returning version into v;
 if not found then raise exception 'conflict';end if;
 insert into public.ff_admin_log(actor,action,enabled,detail) values(a,'billing',true,v::text);
 return v;
end $$;
revoke all on function public.ff_set_billing from public,anon,authenticated;
grant execute on function public.ff_set_billing to service_role;
-- Lock the shop so duplicate approvals cannot extend access twice.
create function public.ff_paid_renew(a uuid, sid uuid, op text, days integer, ticket uuid, expected bigint, config bigint, wallet integer, image_data text)
returns jsonb language plpgsql security invoker set search_path='' as $$
declare cfg public.ff_billing%rowtype; receiver jsonb; price bigint; s public.ff_shops%rowtype; r jsonb; delta int;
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
   select * into strict cfg from public.ff_billing where singleton for share;
   if config is distinct from cfg.version then raise exception 'billing_changed'; end if;
   price:=(cfg.prices->>days::text)::bigint;
   receiver:=cfg.accounts->wallet;
   if wallet is null or wallet<0 or receiver is null or price is null or price<=0 or image_data is null then raise exception 'invalid';end if;
   r:=jsonb_build_object('id',gen_random_uuid(),'days',days,'status','pending','date',today,
      'amount',price,'account',receiver,'billingVersion',config);
   insert into public.ff_transfers(ticket,shop,submitted_by,snapshot,jpeg)
   values((r->>'id')::uuid,sid,a,r,image_data);
 else
   if r->>'status' is distinct from 'pending' or ticket is null or (r->>'id')::uuid<>ticket then raise exception 'conflict'; end if;
   if op in ('approve','reject') and expected is distinct from s.admin_version then raise exception 'conflict'; end if;
   if op='approve' then
     if not exists(select 1 from public.ff_transfers where ff_transfers.ticket=ff_paid_renew.ticket and shop=sid)
       then raise exception 'proof_required';end if;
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
revoke all on function public.ff_paid_renew from public,anon,authenticated;
grant execute on function public.ff_paid_renew to service_role;

revoke execute on function public.ff_renew from service_role;
