-- Run once after creating the owner in Authentication > Users.
do $$
declare uid uuid; address text; sid uuid;
begin
 select id, email into strict uid,address from auth.users
 where lower(email)=lower('REPLACE_WITH_OWNER_EMAIL');
 insert into public.ff_shops(name) values('FAST FIX') returning id into sid;
 insert into public.ff_members(id,shop,name,login,role)
 values(uid,sid,'ဆိုင်ရှင်',address,'manager');
end $$;
