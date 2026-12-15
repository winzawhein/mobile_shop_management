create table public.ff_shops (
 id uuid primary key default gen_random_uuid(),
 name text not null,
 ledger jsonb,
 revision bigint not null default 0
);
create table public.ff_members (
 id uuid primary key references auth.users on delete cascade,
 shop uuid not null references public.ff_shops,
 name text not null, login text not null,
 role text not null check(role in ('manager','staff')),
 enabled boolean not null default true
);
create table public.ff_operations (
 shop uuid references public.ff_shops, actor uuid, request_id uuid,
 target text not null, primary key(shop,actor,request_id)
);
alter table public.ff_shops enable row level security;
alter table public.ff_members enable row level security;
alter table public.ff_operations enable row level security;
revoke all on public.ff_shops,public.ff_members,public.ff_operations from public,anon,authenticated;
grant select,insert,update on public.ff_shops,public.ff_members,public.ff_operations to service_role;
insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
values ('ff-proof','ff-proof',false,320000,array['image/jpeg']);

-- Compare and swap the ledger and commit its retry key in one transaction.
create function public.ff_commit(p_shop uuid,p_actor uuid,p_role text,p_revision bigint,
 p_key uuid,p_target text,p_ledger jsonb) returns boolean
language plpgsql security invoker set search_path='' as $$
begin
 perform 1 from public.ff_members where shop=p_shop and id=p_actor and enabled and role=p_role for share;
 if not found then return false; end if;
 update public.ff_shops set ledger=p_ledger, revision=revision+1
 where id=p_shop and revision=p_revision and (p_ledger->>'version')::bigint=revision+1;
 if not found then return false; end if;
 insert into public.ff_operations values(p_shop,p_actor,p_key,p_target);
 return true;
end $$;
revoke all on function public.ff_commit from public,anon,authenticated;
grant execute on function public.ff_commit to service_role;
