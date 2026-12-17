import {createHash} from 'node:crypto';
import {readFileSync,writeFileSync,appendFileSync} from 'node:fs';
import {join} from 'node:path';
const {RUNNER_TEMP:dir,GITHUB_OUTPUT:out,GITHUB_REPOSITORY:repo,GH_TOKEN,FORCE}=process.env;
const source=readFileSync('lib/main.dart','utf8');
const cfg=JSON.parse(readFileSync('supabase.local.json','utf8'));
if(!source.includes(cfg.SUPABASE_URL)||!cfg.SUPABASE_PUBLISHABLE_KEY.startsWith('sb_publishable_')) throw Error('Unexpected public settings');
const response=await fetch(cfg.SUPABASE_URL+'/rest/v1/rpc/ff_appearance',{
 method:'POST',headers:{apikey:cfg.SUPABASE_PUBLISHABLE_KEY,'Content-Type':'application/json'},
 body:'{"known":-1}',signal:AbortSignal.timeout(20000)
});
if(!response.ok) throw Error('Unavailable branding');
const {settings}=await response.json();
const name=settings.name??'FAST FIX', logo=settings.logo??'';
if(typeof name!=='string'||!name.trim()||typeof logo!=='string'||logo.length>240000) throw Error('Invalid branding');
const snapshot=JSON.stringify({name,logo});
const brand=createHash('sha256').update(snapshot).digest('hex');
let previous={};
if(process.env.LOCAL_TEST==='yes'){
 try {previous=JSON.parse(readFileSync(join(dir,'update.json')))} catch(e){if(e.code!=='ENOENT') throw e}
}else{
 const latest=await fetch('https://api.github.com/repos/'+repo+'/releases/latest',{headers:{Authorization:'Bearer '+GH_TOKEN}});
 if(latest.ok){
  const release=await latest.json();
  const asset=release.assets.find(a=>a.name==='update.json');
  if(!asset || !release.assets.some(a=>a.name==='mobile-shop.apk')) throw Error('Unexpected latest release');
  const manifest=await fetch(asset.browser_download_url);
  if(!manifest.ok) throw Error('Cannot read previous manifest');
  previous=await manifest.json();
  if(!Number.isInteger(previous.code)||release.tag_name!=='android-'+previous.code) throw Error('Invalid previous version');
 }else if(latest.status!==404) throw Error('Cannot read releases');
}
const base=Number(readFileSync('pubspec.yaml','utf8').match(/^version: .*\+(\d+)$/m)[1]);
const build=base>(previous.code??0)||previous.brand!==brand||FORCE==='true';
if(build){
 const code=Math.max(base,(previous.code??0)+1);
 if(!Number.isSafeInteger(code)||code>2100000000) throw Error('Invalid code');
 writeFileSync(join(dir,'brand.json'),snapshot);
 writeFileSync(join(dir,'update.json'),JSON.stringify({package:'com.phoneyone.shop',code,brand}));
 appendFileSync(out,'code='+code+'\n');
}
appendFileSync(out,'build='+build+'\n');
