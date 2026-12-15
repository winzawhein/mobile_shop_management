(function (scope) {
  'use strict';
  const statuses = ['Pending','Repairing','Waiting Parts','Completed','Delivered','Cancel'];
  const paymentMethods = ['Cash','KPay','WavePay','Other'];
  const condition = ['အသစ်','အဆင့် က','အဆင့် ခ','အဆင့် ဂ'];
  const checks = ['မစစ်ရသေး','ကောင်း','ချို့ယွင်း','မပါဝင်'];
  const partGroups = ['မျက်နှာပြင်','ဘက်ထရီ','အားသွင်းပေါက် / ဖလက်စ်ကြိုး','အိုင်စီ','နောက်ဖုံး / နောက်မှန်','ကြိုး / အားသွင်းခေါင်း','ဖုန်းအိတ်','အခြား'];
  const expenseGroups = ['ဆိုင်လခ','လျှပ်စစ်မီတာ','အင်တာနက် / ဖုန်းဘေလ်','ဝန်ထမ်းစရိတ်','ပစ္စည်းသယ်ယူစရိတ်','အထွေထွေ'];
  const digits = '၀၁၂၃၄၅၆၇၈၉';
  const mm = value => String(value).replace(/[0-9]/g, n => digits[n]);
  const latin = value => String(value ?? '').replace(/[၀-၉]/g, n => String(digits.indexOf(n)));
  const yangon = new Intl.DateTimeFormat('en-CA', {timeZone:'Asia/Yangon',year:'numeric',month:'2-digit',day:'2-digit'});
  function date(now = new Date()) {
    const parts=Object.fromEntries(yangon.formatToParts(now).map(part=>[part.type,part.value]));
    return parts.year+'-'+parts.month+'-'+parts.day;
  }
  const copy = value => JSON.parse(JSON.stringify(value));
  const empty = () => ({schema:1, version:0, sequences:{sale:0, repair:0, stock:0}, jobs:[], sales:[], products:[], expenses:[], otherIncome:[], capital:[], movements:[], audit:[]});
  const fail = (code) => {const error = new Error(code);error.code=code;throw error;};
  const ensure = (condition,code='invalid') => {if(!condition)fail(code);};
  function str(value, max=120, required=false) {
    ensure(value===undefined||value===null||typeof value==='string');
    const text=String(value??'').trim();
    ensure(text.length<=max&&(!required||text.length>0));
    return text;
  }
  function integer(value, minimum=0, maximum=1e12) {
    ensure(typeof value==='number'||typeof value==='string'||value===undefined);
    if(typeof value==='string')ensure(/^[-၀-၉0-9]*$/.test(value.trim()));
    const number=Number(latin(value));
    ensure(Number.isSafeInteger(number)&&number>=minimum&&number<=maximum);
    return number;
  }
  const choice = (value, values) => {ensure(values.includes(value));return value;};
  function day(value,today) {
    const stamp=str(value||today,10,true);
    ensure(/^\d{4}-\d{2}-\d{2}$/.test(stamp));
    const parsed=new Date(stamp+'T00:00:00Z');
    ensure(!Number.isNaN(+parsed)&&parsed.toISOString().startsWith(stamp)&&stamp<=today);
    return stamp;
  }
  const find = (items,id) => {const item=items.find(x=>x.id===id);ensure(item,'missing');return item;};
  const owner = actor => ensure(actor.role==='manager','forbidden');
  const revision = (item, value) => ensure(item.revision===value,'conflict');
  function id(state, key) {
    const prefix={sale:'ရ',repair:'ပ',stock:'လ'}[key];
    return prefix+'-'+mm(String(++state.sequences[key]).padStart(5,'0'));
  }
  function move(state, product, quantity, note, stamp) {
    ensure(product.stock+quantity>=0,'stock');
    ensure(product.type==='Part'||product.stock+quantity<=1,'serial');
    product.stock+=quantity;
    product.revision++;
    state.movements.unshift({product:product.id,title:product.title,quantity,note,date:stamp});
  }
  function photo(command, storePhoto) {
    const uri=command.photo;
    ensure(typeof uri==='string'&&/^data:image\/jpeg;base64,[A-Za-z0-9+/=]+$/.test(uri)&&uri.length<=420000,'photo');
    const ref=storePhoto(uri);
    ensure(typeof ref==='string'&&/^[a-z0-9-]{10,80}$/.test(ref));
    return ref;
  }
  function phoneProduct(state,d,cost) {
    const imei=latin(str(d.imei,65,true)).toUpperCase();
    ensure(!state.products.some(p=>p.imei===imei),'serial');
    const brand=str(d.brand,48,true), model=str(d.model,85,true), storage=str(d.storage,55), color=str(d.color,42);
    const grade=choice(d.condition||'အသစ်',condition);
    return {id:id(state,'stock'),revision:0,type:'Phone',title:brand+' '+model,note:[storage,color,grade].filter(Boolean).join(' · '),
      brand,model,storage,color,condition:grade,imei,cost,prepCost:integer(d.prepCost),price:integer(d.price),stock:0,limit:0};
  }
  function addProduct(state,d,stamp){
    const type=choice(d.type,['Phone','Part']);
    const cost=integer(d.cost);
    const product=type==='Phone'?phoneProduct(state,d,cost):{
      id:id(state,'stock'),revision:0,type,title:str(d.model,110,true),note:choice(d.note,partGroups),
      cost,price:integer(d.price),stock:0,limit:integer(d.limit,0,9999),prepCost:0
    };
    state.products.unshift(product);
    move(state,product,type==='Phone'?1:integer(d.qty,1,999999),str(d.noteText,280)||'ပစ္စည်းအသစ်',stamp);
    return product;
  }
  function partUse(state,d,stamp,ticket){
    if(!d.part)return null;
    const part=find(state.products,d.part);
    ensure(part.type==='Part');
    const quantity=integer(d.qty,1,999999);
    move(state,part,-quantity,'ပြင်ဆင်မှု '+ticket,stamp);
    return {part:part.id,title:part.title,qty:quantity,cost:part.cost*quantity,date:stamp};
  }
  function recordSale(state,d,actor,stamp,storePhoto) {
    const kind=choice(d.kind,['Phone','Part','Buy-in']);
    const customer=str(d.customer,110), phone=str(d.phone,42), payment=choice(d.payment,paymentMethods);
    const warranty=str(d.warranty,360);
    const saleId=id(state,'sale');
    if(kind==='Buy-in'){
      owner(actor);
      const value=integer(d.price), difference=integer(d.difference,-1e12);
      ensure(d.tradeProduct||difference===0);
      const incoming=phoneProduct(state,{...d,price:d.resalePrice??0},value);
      const outgoing=d.tradeProduct?find(state.products,d.tradeProduct):null;
      if(outgoing)ensure(outgoing.type==='Phone'&&outgoing.stock===1,'stock');
      const amount=outgoing?integer(value+difference):0;
      const ref=photo(d,storePhoto);
      state.products.unshift(incoming);
      move(state,incoming,1,'ဖုန်းဝယ်ယူမှု '+saleId,stamp);
      if(outgoing){
        const outgoingSale=id(state,'sale');
        move(state,outgoing,-1,'အလဲအထပ် '+outgoingSale,stamp);
        state.sales.unshift({id:outgoingSale, title:outgoing.title, customer, phone, payment, type:'Phone', product:outgoing.id, qty:1, amount,
          cost:outgoing.cost+outgoing.prepCost, date:stamp, photo:ref, trade:saleId, imei:outgoing.imei, createdBy:actor.id,warranty});
      }
      state.sales.unshift({id:saleId,title:incoming.title,customer,phone,payment,type:'Buy-in',product:incoming.id,qty:1,amount:value,
        cost:value,difference,tradeOut:outgoing?.title??'',date:stamp,photo:ref,imei:incoming.imei,createdBy:actor.id,warranty});
      return saleId;
    }
    const product=find(state.products,d.product);
    ensure(product.type===kind);
    const quantity=integer(d.qty,1,kind==='Phone'?1:999999);
    const unitPrice=actor.role==='manager'?integer(d.price):product.price;
    const ref=photo(d,storePhoto);
    move(state,product,-quantity,'အရောင်း '+saleId,stamp);
    state.sales.unshift({id:saleId,title:product.title+(quantity>1?' × '+mm(quantity):''),customer,phone,payment,type:kind,product:product.id,qty:quantity,
      amount:integer(quantity*unitPrice),cost:integer(quantity*(product.cost+(product.prepCost||0))),date:stamp,photo:ref,imei:product.imei||'',
      createdBy:actor.id,warranty});
    return saleId;
  }
  function repairNew(state,d,actor,stamp,today,storePhoto) {
    const ticket=id(state,'repair');
    const ref=photo(d,storePhoto);
    const part=partUse(state,d,today,ticket);
    state.jobs.unshift({id:ticket,revision:1,title:str(d.model,100,true),customer:str(d.customer,110,true),phone:str(d.phone,42,true),
      imei:str(d.imei,65),note:str(d.issue,700,true),status:choice(d.status||'Pending',statuses.slice(0,4)),
      inspection:Array.from({length:8},(_,i)=>choice(d['check'+i]||checks[0],checks)),labor:integer(d.labor),charge:integer(d.price),
      parts:part?[part]:[],cost:part?.cost||0,date:stamp,photo:ref,createdBy:actor.id});
    return ticket;
  }
  function editRepair(state, type, d, actor, today, storePhoto) {
    const job=find(state.jobs,d.id);
    revision(job,d.revision);
    ensure(!['Delivered','Cancel'].includes(job.status),'closed');
    if(type==='repairStatus'){
      const allowed=actor.role==='manager'?statuses.filter(s=>s!=='Delivered'):statuses.slice(0,4);
      job.status=choice(d.status,allowed);
      if(job.status==='Cancel'&&d.returnParts===true){
        for(const part of job.parts)move(state,find(state.products,part.part),part.qty,'ပြန်သွင်းမှု '+job.id,today);
        job.partsReturned=true;
        job.cost=0;
      }
    } else if(type==='repairWork'){
      const part=partUse(state,d,today,job.id);
      if(part){job.parts.push(part);job.cost=integer(job.cost+part.cost);}
      job.labor=integer(d.labor);
      job.charge=integer(d.price);
      job.repairNote=str(d.repairNote,600);
    } else {
      job.deliveryPhoto=photo(d,storePhoto);
      job.charge=integer(d.price);
      job.payment=choice(d.payment,paymentMethods);
      job.warranty=str(d.warranty,360);
      job.status='Delivered';
      job.delivered=today;
    }
    job.revision++;
    return job.id;
  }
  function editStock(state,type,d,stamp){
    const product=find(state.products,d.product);
    revision(product,d.revision);
    if(type==='stockPrice'){
      product.price=integer(d.price);
      product.cost=integer(d.cost);
      product.prepCost=product.type==='Phone'?integer(d.prepCost):0;
      product.limit=product.type==='Part'?integer(d.limit,0,9999):0;
      product.revision++;
    }else{
      const direction=choice(d.direction,['in','out']);
      const amount=integer(d.qty,1,999999);
      if(direction==='in'&&product.type==='Part'&&d.unitCost!==undefined&&String(d.unitCost).trim()!==''){
        const cost=integer(d.unitCost);
        product.cost=Math.round((product.stock*product.cost+amount*cost)/(product.stock+amount));
      }
      move(state,product,direction==='in'?amount:-amount,str(d.noteText,280)||'လက်ကျန် ပြင်ဆင်ခြင်း',stamp);
    }
    return product.id;
  }
  function apply(previous, type, data, actor, clock, storePhoto){
    ensure(actor&&['manager','staff'].includes(actor.role),'forbidden');
    ensure(data&&typeof data==='object'&&!Array.isArray(data));
    const state=copy(previous);
    const today=date(clock);
    const stamp=day(data.date,today);
    let target='';
    if(type==='sale')target=recordSale(state,data,actor,today,storePhoto);
    else if(type==='repair')target=repairNew(state,data,actor,stamp,today,storePhoto);
    else if(['repairStatus','repairWork','delivery'].includes(type))target=editRepair(state,type,data,actor,today,storePhoto);
    else {
      owner(actor);
      if(type==='stockNew')target=addProduct(state,data,stamp).id;
      else if(['stockMove','stockPrice'].includes(type))target=editStock(state,type,data,stamp);
      else if(type==='cash'){
        const bucket=choice(data.kind,['expense','income','capital']);
        const entry={title:bucket==='expense'?choice(data.category,expenseGroups):str(data.category,100)|| (bucket==='capital'?'မတည်ရင်းနှီးငွေ':'အခြားဝင်ငွေ'),
          amount:integer(data.price,1),date:stamp,note:str(data.note,400),createdBy:actor.id};
        const list=bucket==='expense'?state.expenses:bucket==='income'?state.otherIncome:state.capital;
        list.unshift(entry);
        target=bucket;
      }else fail('request');
    }
    state.version++;
    state.audit.unshift({version:state.version, type, target, by:actor.id,byName:actor.name, at:clock.toISOString()});
    return {state,target};
  }
  function view(state,role){
    if(role==='manager')return state;
    const hide=({cost,prepCost,...rest})=>rest;
    return {schema:state.schema,version:state.version,jobs:state.jobs.map(job=>({...hide(job),parts:job.parts.map(hide)})),
      sales:state.sales.filter(s=>s.type!=='Buy-in').map(hide),products:state.products.map(hide),
      expenses:[],otherIncome:[],capital:[],movements:state.movements.slice(0,250),audit:[]};
  }
  function backupOkay(state) {
    if(!state||state.schema!==1||!Number.isSafeInteger(state.version)||state.version<0||!state.sequences)return false;
    if(!['jobs','sales','products','expenses','otherIncome','capital','movements','audit'].every(key=>Array.isArray(state[key])))return false;
    if(!['sale','repair','stock'].every(key=>Number.isSafeInteger(state.sequences[key])&&state.sequences[key]>=0))return false;
    if(state.products.some(p=>!p||typeof p.id!=='string'||!Number.isSafeInteger(p.stock)||p.stock<0||!Number.isSafeInteger(p.price)||!Number.isSafeInteger(p.cost)))return false;
    if(state.jobs.some(j=>!j||typeof j.id!=='string'||!Array.isArray(j.parts)||!Array.isArray(j.inspection)||!statuses.includes(j.status)))return false;
    if(state.sales.some(s=>!s||typeof s.id!=='string'||!Number.isSafeInteger(s.amount)||!Number.isSafeInteger(s.cost)))return false;
    return true;
  }
  const api={statuses,checks,paymentMethods,condition,partGroups,expenseGroups,date,mm,latin,empty,apply,view,backupOkay};
  if(typeof module==='object'&&module.exports)module.exports=api;
  else scope.ShopDomain=api;
})(typeof globalThis!=='undefined'?globalThis:this);
