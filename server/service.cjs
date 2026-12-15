'use strict';
const {DatabaseSync}=require('node:sqlite');
const {randomBytes,randomUUID,scryptSync,timingSafeEqual,createHash}=require('node:crypto');
const domain=require('../server/domain.cjs');
const hour=60*60*1000;
const hash=value=>createHash('sha256').update(value).digest('hex');
const loginId=value=>domain.latin(value).trim().toLowerCase().replace(/(?<=\d)[ -](?=\d)/g,'');
function fail(code,status=400){const e=new Error(code);e.code=code;e.status=status;throw e;}
function passwordHash(password,salt){return scryptSync(password,salt,64).toString('hex');}
function credentials(login,password,name){
 const normalized=loginId(login);
 if(!/^(?:[a-z0-9._+%-]+@[a-z0-9.-]+\.[a-z]{2,}|\+?[0-9]{8,18})$/.test(normalized)||normalized.length>128)fail('login_id');
 if(typeof password!=='string'||password.length<10||password.length>128)fail('password');
 if(typeof name!=='string'||!name.trim()||name.trim().length>100)fail('invalid');
 return {normalized,name:name.trim()};
}
function createService(databaseFile, clock=()=>new Date()){
 const db=new DatabaseSync(databaseFile);
 db.exec(`PRAGMA journal_mode=WAL; PRAGMA foreign_keys=ON; PRAGMA busy_timeout=4000;
 CREATE TABLE IF NOT EXISTS shops (id TEXT PRIMARY KEY, name TEXT NOT NULL, payload TEXT NOT NULL);
 CREATE TABLE IF NOT EXISTS users (id TEXT PRIMARY KEY, shop TEXT NOT NULL REFERENCES shops(id), login TEXT NOT NULL UNIQUE,
 display_name TEXT NOT NULL, role TEXT NOT NULL CHECK(role IN ('manager','staff')), salt TEXT NOT NULL, password TEXT NOT NULL,
 enabled INTEGER NOT NULL DEFAULT 1);
 CREATE TABLE IF NOT EXISTS sessions (token TEXT PRIMARY KEY, user_id TEXT NOT NULL REFERENCES users(id), expires INTEGER NOT NULL);
 CREATE TABLE IF NOT EXISTS operations (shop TEXT NOT NULL REFERENCES shops(id), actor TEXT NOT NULL, key TEXT NOT NULL, target TEXT NOT NULL,
 PRIMARY KEY(shop,actor,key));
 CREATE TABLE IF NOT EXISTS photos (shop TEXT NOT NULL REFERENCES shops(id), id TEXT NOT NULL, content BLOB NOT NULL, PRIMARY KEY(shop,id));`);
 const sql=query=>db.prepare(query);
 const attempts=new Map();
 function transact(task){
   db.exec('BEGIN IMMEDIATE');
   try{const result=task();db.exec('COMMIT');return result;}
   catch(e){db.exec('ROLLBACK');throw e;}
 }
 function createUser(shop,login,password,name,role){
   const values=credentials(login,password,name);
   if(sql('SELECT 1 FROM users WHERE login=?').get(values.normalized))fail('login_exists',409);
   const salt=randomBytes(24).toString('hex'),id=randomUUID();
   sql('INSERT INTO users (id,shop,login,display_name,role,salt,password) VALUES (?,?,?,?,?,?,?)')
     .run(id,shop,values.normalized,values.name,role,salt,passwordHash(password,salt));
   return id;
 }
 function provision(login,password,displayName,shopName){
   if(typeof shopName!=='string'||!shopName.trim()||shopName.length>100)fail('invalid');
   return transact(()=>{
     const shop=randomUUID();
     sql('INSERT INTO shops VALUES (?,?,?)').run(shop,shopName.trim(),JSON.stringify(domain.empty()));
     return {shop,user:createUser(shop,login,password,displayName,'manager')};
   });
 }
 const publicUser=u=>({id:u.id,role:u.role,name:u.display_name,shop:u.shop,shopName:u.shop_name});
 function shopState(shop){return JSON.parse(sql('SELECT payload FROM shops WHERE id=?').get(shop).payload);}
 function auth(token){
   if(typeof token!=='string'||!/^[-_a-zA-Z0-9]{43}$/.test(token))fail('unauthorized',401);
   const row=sql(`SELECT u.*,s.name AS shop_name FROM sessions t JOIN users u ON u.id=t.user_id
     JOIN shops s ON u.shop=s.id WHERE t.token=? AND t.expires>? AND u.enabled=1`).get(hash(token),+clock());
   if(!row)fail('unauthorized',401);
   return publicUser(row);
 }
 function gateAttempt(key,max){
   const now=+clock(),old=attempts.get(key);
   if(attempts.size>15000)for(const [k,v] of attempts)if(v.until<=now)attempts.delete(k);
   if(!old||old.until<=now){
     if(attempts.size>=30000)fail('retry',429);
     attempts.set(key,{until:now+15*60000,count:1});
   }else if(++old.count>max)fail('retry',429);
 }
 function login(input,ip){
   const identifier=loginId(input.login);
   if(!identifier||identifier.length>128||typeof input.password!=='string'||input.password.length>128)fail('credentials',401);
   gateAttempt('ip:'+ip,120);
   gateAttempt('pair:'+ip+':'+identifier,10);
   const row=sql(`SELECT u.*, s.name AS shop_name FROM users u JOIN shops s ON u.shop=s.id WHERE u.login=?`).get(identifier);
   const candidate=passwordHash(input.password,row?.salt||'000000000000000000000000000000000000000000000000');
   if(!row||!timingSafeEqual(Buffer.from(row.password,'hex'),Buffer.from(candidate,'hex'))||!row.enabled)fail('credentials',401);
   attempts.delete('pair:'+ip+':'+identifier);
   const token=randomBytes(32).toString('base64url');
   sql('DELETE FROM sessions WHERE expires<=?').run(+clock());
   sql('INSERT INTO sessions VALUES (?,?,?)').run(hash(token),row.id,+clock()+30*24*hour);
   return {token,user:publicUser(row),state:domain.view(shopState(row.shop),row.role)};
 }
 function owner(actor){if(actor.role!=='manager')fail('forbidden',403);}
 function staff(actor,input){
   owner(actor);
   if(!input)return sql("SELECT id,login,display_name AS name,enabled FROM users WHERE shop=? AND role='staff' ORDER BY display_name").all(actor.shop);
   if(input.create===true){
     transact(()=>createUser(actor.shop,input.login,input.password,input.name,'staff'));
   }else{
     const target=sql("SELECT id FROM users WHERE id=? AND shop=? AND role='staff'").get(String(input.id),actor.shop);
     if(!target)fail('missing',404);
     if(input.enabled!==true&&input.enabled!==false&&input.reset!==true)fail('invalid');
     transact(()=>{
       if(input.reset===true){
         const staffRow=sql('SELECT login,display_name FROM users WHERE id=?').get(target.id);
         credentials(staffRow.login,input.password,staffRow.display_name);
         const salt=randomBytes(24).toString('hex');
         sql('UPDATE users SET salt=?,password=? WHERE id=?').run(salt,passwordHash(input.password,salt),target.id);
       }else sql('UPDATE users SET enabled=? WHERE id=?').run(input.enabled?1:0,target.id);
       if(input.enabled===false||input.reset===true)sql('DELETE FROM sessions WHERE user_id=?').run(target.id);
     });
   }
   return staff(actor);
 }
 function operate(actor,input){
   if(typeof input.key!=='string'||!/^[a-f0-9-]{36}$/.test(input.key))fail('request');
   return transact(()=>{
     const state=shopState(actor.shop);
     const existing=sql('SELECT target FROM operations WHERE shop=? AND actor=? AND key=?').get(actor.shop,actor.id,input.key);
     if(existing)return {target:existing.target,state:domain.view(state,actor.role)};
     const result=domain.apply(state,input.type,input.data,actor,clock(),uri=>{
       const data=Buffer.from(uri.slice('data:image/jpeg;base64,'.length),'base64');
       if(data.length<4||data[0]!==0xff||data[1]!==0xd8||data[data.length-2]!==0xff||data[data.length-1]!==0xd9)fail('photo');
       const ref=randomUUID();
       sql('INSERT INTO photos VALUES (?,?,?)').run(actor.shop,ref,data);
       return ref;
     });
     const payload=JSON.stringify(result.state);
     sql('UPDATE shops SET payload=? WHERE id=?').run(payload,actor.shop);
     sql('INSERT INTO operations VALUES (?,?,?,?)').run(actor.shop,actor.id,input.key,result.target);
     return {target:result.target,state:domain.view(result.state,actor.role)};
   });
 }
 function photo(actor,id){
   const state=shopState(actor.shop);
   const accessible=state.jobs.some(j=>j.photo===id||j.deliveryPhoto===id)||
     state.sales.some(s=>s.photo===id&&(s.type!=='Buy-in'||actor.role==='manager'));
   if(!accessible)fail('missing',404);
   const row=sql('SELECT content FROM photos WHERE shop=? AND id=?').get(actor.shop,id);
   if(!row)fail('missing',404);
   return 'data:image/jpeg;base64,'+Buffer.from(row.content).toString('base64');
 }
 function backup(actor){
   owner(actor);
   return transact(()=>{
     const photos={};
     let total=0;
     for(const row of sql('SELECT id,content FROM photos WHERE shop=?').iterate(actor.shop)){
       total+=row.content.length;
       if(total>31*1024*1024)fail('backup_size',413);
       photos[row.id]='data:image/jpeg;base64,'+Buffer.from(row.content).toString('base64');
     }
     return {format:'phone-shop-v1',state:shopState(actor.shop),photos};
   });
 }
 return {
   provision, login, auth, staff, operate, photo, backup,
   state:(actor,version)=>{const state=shopState(actor.shop);return state.version===version?{unchanged:true}:{state:domain.view(state,actor.role)};},
   logout:token=>sql('DELETE FROM sessions WHERE token=?').run(hash(token)),
   close:()=>db.close()
 };
}
module.exports={createService};
