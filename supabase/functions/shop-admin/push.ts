import {importPKCS8,SignJWT} from "npm:jose@5.9.6";

async function access(){
 const key=JSON.parse(atob(Deno.env.get("FF_FCM_B64")!));
 if(key.project_id!=="mobileshop-73bf9")throw Error("project");
 const url="https://oauth2.googleapis.com/token";
 const assertion=await new SignJWT({scope:"https://www.googleapis.com/auth/firebase.messaging"})
 .setProtectedHeader({alg:"RS256"}).setIssuer(key.client_email).setAudience(url)
 .setIssuedAt().setExpirationTime("10m").sign(await importPKCS8(key.private_key,"RS256"));
 const result=await fetch(url,{method:"POST",body:new URLSearchParams({
 grant_type:"urn:ietf:params:oauth:grant-type:jwt-bearer",assertion
 }),signal:AbortSignal.timeout(10000)});
 if(!result.ok)throw Error("auth");
 return (await result.json()).access_token;
}

export async function push(title:string,body:string,tokens:string[]|null,validate:boolean){
 const auth=await access();
 const targets=tokens?tokens.map(token=>({token})):[{topic:"shop_announcements"}];
 let accepted=0;
 const invalid:string[]=[];
 for(let i=0;i<targets.length;i+=8){
 await Promise.all(targets.slice(i,i+8).map(async target=>{
 try{
 const res=await fetch("https://fcm.googleapis.com/v1/projects/mobileshop-73bf9/messages:send",{
 method:"POST",headers:{Authorization:"Bearer "+auth,"Content-Type":"application/json"},
 signal:AbortSignal.timeout(12000),
 body:JSON.stringify({validate_only:validate,message:{...target,notification:{title,body},android:{ttl:"86400s"}}})});
 const data=await res.json();
 if(res.ok)accepted++;
 else if("token" in target&&data.error?.details?.some((e:{errorCode:string})=>e.errorCode==="UNREGISTERED"))invalid.push(target.token);
 else console.warn("FCM status",res.status);
 }catch{console.warn("FCM unavailable")}
 }));
 }
 return {accepted,invalid};
}
