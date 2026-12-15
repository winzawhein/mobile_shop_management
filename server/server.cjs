'use strict';
const http=require('node:http');
const https=require('node:https');
const fs=require('node:fs');
const {createService}=require('./service.cjs');

const database=process.env.PHONE_SHOP_DATABASE||'phone-shop.sqlite';
const port=Number(process.env.PHONE_SHOP_PORT||8787);
const bind=process.env.PHONE_SHOP_BIND||'127.0.0.1';
const certificate=process.env.PHONE_SHOP_TLS_CERT,key=process.env.PHONE_SHOP_TLS_KEY;
if(!certificate!==!key)throw new Error('Set both TLS certificate and key.');
if(!certificate&&!['127.0.0.1','::1'].includes(bind))throw new Error('Use HTTPS for non-loopback binding.');
const service=createService(database);

function send(res,status,value){
 const bytes=Buffer.from(JSON.stringify(value));
 res.writeHead(status,{'Content-Type':'application/json; charset=utf-8','Content-Length':bytes.length,
   'Cache-Control':'no-store','X-Content-Type-Options':'nosniff'});
 res.end(bytes);
}
async function body(req){
 if(!String(req.headers['content-type']).startsWith('application/json'))throw Object.assign(new Error(),{status:415,code:'request'});
 const chunks=[];let length=0;
 for await(const chunk of req){
   length+=chunk.length;
   if(length>512000)throw Object.assign(new Error(),{status:413,code:'photo'});
   chunks.push(chunk);
 }
 try {
   const value=JSON.parse(Buffer.concat(chunks).toString('utf8'));
   if(!value||typeof value!=='object'||Array.isArray(value))throw new Error();
   return value;
 } catch {throw Object.assign(new Error(),{status:400,code:'invalid'});}
}
async function handler(req,res){
 try{
   const url=new URL(req.url,'https://service.local');
   const path=url.pathname;
   const post=req.method==='POST';
   if(req.method!=='GET'&&!post)return send(res,405,{error:'request'});
   if(!post&&path==='/api/health')return send(res,200,{ok:true});
   if(post&&path==='/api/login')return send(res,200,service.login(await body(req),req.socket.remoteAddress||'unknown'));
   const token=String(req.headers.authorization||'').replace(/^Bearer /,'');
   const actor=service.auth(token);
   if(!post&&path==='/api/state')return send(res,200,service.state(actor,Number(url.searchParams.get('version')??-1)));
   if(post&&path==='/api/change')return send(res,200,service.operate(actor,await body(req)));
   if(path==='/api/staff')return send(res,200,{staff:service.staff(actor,post?await body(req):undefined)});
   if(!post&&path==='/api/backup')return send(res,200,service.backup(actor));
   if(!post&&/^\/api\/photo\/[a-f0-9-]{36}$/.test(path))return send(res,200,{photo:service.photo(actor,path.split('/').at(-1))});
   if(post&&path==='/api/logout'){service.logout(token);return send(res,200,{ok:true});}
   return send(res,404,{error:'missing'});
 }catch(e){
   const status=e.status||({conflict:409,stock:409,serial:409,closed:409,forbidden:403,missing:404,invalid:400,photo:400,request:400})[e.code]||500;
   if(status>=500)console.error('Phone Shop server error',e.code||e.name);
   if(!res.headersSent)send(res,status,{error:status>=500?'operation':e.code});
 }
}
const server=certificate?https.createServer({cert:fs.readFileSync(certificate),key:fs.readFileSync(key)},handler):http.createServer(handler);
server.requestTimeout=20000;
server.listen(port,bind,()=>console.log('Phone Shop service ready on '+bind+':'+server.address().port));
