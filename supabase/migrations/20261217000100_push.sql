create table if not exists public.ff_push_devices (
 token text primary key,
 member uuid not null references public.ff_members(id) on delete cascade,
 session_id uuid not null,
 touched timestamptz not null default now()
);
alter table public.ff_push_devices enable row level security;
revoke all on public.ff_push_devices from anon,authenticated;
grant all on public.ff_push_devices to service_role;
create or replace function public.ff_push_targets(sid uuid) returns table(token text)
language sql security definer set search_path='' as $$
 select d.token from public.ff_push_devices d
 join public.ff_members m on m.id=d.member
 join public.ff_shops s on s.id=m.shop
 join auth.sessions a on a.id=d.session_id and a.user_id=m.id
 where s.id=sid and s.enabled and m.enabled and not coalesce(m.admin_blocked,false)
 and (a.not_after is null or a.not_after>now())
$$;
revoke all on function public.ff_push_targets(uuid) from public,anon,authenticated;
grant execute on function public.ff_push_targets(uuid) to service_role;
