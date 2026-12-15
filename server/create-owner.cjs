'use strict';
const {createService}=require('./service.cjs');
const [login,name,shopName]=process.argv.slice(2);
if(!login||!name||!shopName||!process.env.PHONE_SHOP_OWNER_PASSWORD){
  console.error('Usage: set PHONE_SHOP_OWNER_PASSWORD, then node server/create-owner.cjs <email-or-phone> <name> <shop-name>');
  process.exit(2);
}
const service=createService(process.env.PHONE_SHOP_DATABASE||'phone-shop.sqlite');
try{const result=service.provision(login,process.env.PHONE_SHOP_OWNER_PASSWORD,name,shopName);console.log('Owner created for shop '+result.shop);}
catch(e){console.error('Owner creation failed:',e.code||'operation');process.exitCode=1;}
finally{service.close();}
