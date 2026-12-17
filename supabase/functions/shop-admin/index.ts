import {push} from "./push.ts";
import {requestBrandCheck} from "./build.ts";
import {createClient} from "npm:@supabase/supabase-js@2.95.3";
const db=createClient(Deno.env.get("SUPABASE_URL")!,Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,{auth:{persistSession:false,autoRefreshToken:false}});
const headers={
 "Access-Control-Allow-Origin":"*",
 "Access-Control-Allow-Headers":"apikey,authorization,content-type",
 "Access-Control-Allow-Methods":"POST, OPTIONS",
 "Cache-Control":"no-store"
};
const reply=(data:unknown,status=200)=>Response.json(data,{status,headers});
const day=()=>new Date(Date.now()+390*60000).toISOString().slice(0,10);
function valid(date:unknown){
 if(date===null)return true;
 if(typeof date!=="string"||!/^\d{4}-\d{2}-\d{2}$/.test(date)||!Number.isFinite(Date.parse(date)))return false;
 return new Date(date).toISOString().slice(0,10)===date;
}
Deno.serve(async req=>{
 if(req.method==="OPTIONS")return new Response(null,{headers});
 if(req.method!=="POST")return reply({error:"method"},405);
 try{
 const token=req.headers.get("authorization")?.match(/^Bearer (.+)$/i)?.[1];
 if(!token)return reply({error:"login"},401);
 const {data:{user},error}=await db.auth.getUser(token);
 if(error||!user)return reply({error:"login"},401);
 const admin=await db.from("ff_admins").select("id").eq("id",user.id).maybeSingle();
 if(admin.error)throw admin.error;
 if(!admin.data)return reply({error:"denied"},403);
 const b=await req.json();
 const op=b.action;
 if(op==="notify"){
   const title=typeof b.title==="string"?b.title.trim():"";
   const message=typeof b.message==="string"?b.message.trim():"";
   if(!title||!message||title.length>80||message.length>500||
      (b.shop!=="all"&&(typeof b.shop!=="string"||!/^[0-9a-f-]{36}$/i.test(b.shop))))return reply({error:"invalid"},400);
   let tokens:string[]|null=null;
   if(b.shop!=="all"){
     const targets=await db.rpc("ff_push_targets",{sid:b.shop});
     if(targets.error)throw targets.error;
     tokens=targets.data.map((d:{token:string})=>d.token);
     if(!tokens?.length)return reply({error:"no_devices"},400);
   }
   const validate=b.validate===true;
   const {accepted,invalid}=await push(title,message,tokens,validate);
   if(!validate&&invalid.length)await db.from("ff_push_devices").delete().in("token",invalid);
   if(!accepted)return reply({error:"push_failed"},502);
   return reply({accepted,total:tokens?.length??1,validate});
 }
 if(op==="billing"){
   const prices:Record<string,number>={};
   for(const k of ["30","90","365"]){
     const n=b.prices?.[k];
     if(!Number.isSafeInteger(n)||n<0||n>1000000000)return reply({error:"invalid"},400);
     prices[k]=n;
   }
   if(!Number.isInteger(b.version)||!Array.isArray(b.accounts)||b.accounts.length>12)return reply({error:"invalid"},400);
   const accounts=[];
   for(const item of b.accounts){
     const {method,phone,name}=item;
     if(!["KPay","WavePay"].includes(method)||typeof phone!=="string"||!/^\+?[0-9]{7,15}$/.test(phone)||typeof name!=="string"||!name.trim()||name.length>80)return reply({error:"invalid"},400);
     accounts.push({method,phone,name:name.trim()});
   }
   const r=await db.rpc("ff_set_billing",{a:user.id,expected:b.version,rates:prices,wallets:accounts});
   if(r.error)return reply({error:r.error.message==="conflict"?"conflict":"invalid"},409);
   return reply({version:r.data});
 }
 if(op==="proof"){
   const r=await db.from("ff_transfers").select("jpeg").eq("ticket",b.ticket).eq("shop",b.id).single();
   if(r.error)return reply({error:"missing"},404);
   return reply({jpeg:r.data.jpeg});
 }
 if(op==="approve"||op==="reject"){
   const result=await db.rpc("ff_paid_renew",{config:null,wallet:null,image_data:null,a:user.id,sid:b.id,op,days:null,ticket:b.ticket,expected:b.version});
   if(result.error)return reply({error:result.error.message==="conflict"?"conflict":"invalid"},409);
   return reply({renewal:result.data});
 }
 if(op==="list"){
 const shops=[];
 for(let start=0;;start+=250){
 const r=await db.from("ff_shops").select("id,name,enabled,valid_until,admin_version,plan,renewal,features,ff_members(id,name,login,role,enabled,admin_blocked)").order("name").order("id").range(start,start+249);
 if(r.error)throw r.error;
 shops.push(...r.data);
 if(r.data.length<250)break;
 }
 const log=await db.from("ff_admin_log").select("action,detail,enabled,valid_until,created_at,ff_shops(name)").order("id",{ascending:false}).limit(50);
 if(log.error)throw log.error;
 const appearance=await db.from("ff_brand").select("version,settings").single();
 if(appearance.error)throw appearance.error;
 for(const s of shops)for(const m of s.ff_members)Object.assign(m,{self:m.id===user.id});
 const billing=await db.from("ff_billing").select("version,prices,accounts").single();
 if(billing.error)throw billing.error;
 return reply({billing:billing.data,shops,today:day(),log:log.data,appearance:appearance.data});
 }
 if(!["create","toggle","expiry","member","features","appearance"].includes(op)||!valid(b.until??null))return reply({error:"invalid"},400);
 if(op==="expiry"&&b.until===undefined)return reply({error:"invalid"},400);
 if(op==="toggle"&&typeof b.enabled!=="boolean")return reply({error:"invalid"},400);
 if(op!=="create"&&op!=="appearance"&&(!Number.isInteger(b.version)||typeof b.id!=="string"))return reply({error:"invalid"},400);
 const invalid=()=>reply({error:"invalid"},400);
 if(op==="appearance"){
   const v=b.settings;
   if(!v||typeof v.name!=="string"||!v.name.trim()||v.name.length>44||typeof v.notice!=="string"||v.notice.length>180||!Number.isInteger(v.radius)||v.radius<0||v.radius>32||!Number.isInteger(v.theme)||v.theme<0||v.theme>5||!Number.isInteger(b.version))return invalid();
   if(typeof v.logo!=="string"||v.logo.length>240000||v.logo&&!/^iVBORw0KGgo[A-Za-z0-9+/=]+$/.test(v.logo))return invalid();
   if(v.logo){
    const bytes=Uint8Array.from(atob(v.logo),c=>c.charCodeAt(0));
    if(bytes.length<33)return invalid();
    const view=new DataView(bytes.buffer);
    if(view.getUint32(16)>1024||view.getUint32(20)>1024)return invalid();
   }
   b.settings={name:v.name.trim(),notice:v.notice.trim(),radius:v.radius,theme:v.theme,logo:v.logo};
 }
 if(op==="features"&&(!b.features||!["sales","repairs","stock","cash","team","backup"].every(k=>typeof b.features[k]==="boolean")||Object.keys(b.features).length!==6))return invalid();
 if(op==="member"&&typeof b.blocked!=="boolean")return invalid();
 if(op==="create"||op==="expiry"){
   b.plan??=b.until?"subscription":"free";
   if(!["free","trial","subscription"].includes(b.plan)||(b.plan==="free")!==(!b.until))return invalid();
 }

 let id=null;
 const email=String(b.email??"").trim().toLowerCase(),store=String(b.shop??"").trim(),name=String(b.owner??"").trim();
 if(op==="create"){
 if(!store||!name||store.length>100||name.length>100||!email||typeof b.password!=="string"||b.password.length<10||new TextEncoder().encode(b.password).length>72||(b.until&&b.until<day()))return reply({error:"invalid"},400);
 const created=await db.auth.admin.createUser({email,password:b.password,email_confirm:true});
 if(created.error)return reply({error:created.error.code==="email_exists"?"exists":"invalid"},400);
 id=created.data.user.id;
 }
 delete b.password;
 const result=await db.rpc("ff_manage",{a:user.id,b,owner_id:id});
 if(result.error){
 // Compensate only a definite database rollback, never an ambiguous timeout.
 if(id&&/^[0-9A-Z]{5}$/.test(result.error.code))await db.auth.admin.deleteUser(id);
 if(result.error.message==="conflict")return reply({error:"conflict"},409);
 throw result.error;
 }
 if(op==="appearance"){
   const build=await requestBrandCheck(Deno.env.get("FF_BUILD_TOKEN"));
   return reply({id:result.data,build});
 }
 return reply({id:result.data});
 }catch{return reply({error:"operation"},500)}
});
