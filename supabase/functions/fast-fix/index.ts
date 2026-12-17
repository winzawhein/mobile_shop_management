import jpeg from "npm:jpeg-js@0.4.4";
import { createClient } from "npm:@supabase/supabase-js@2.95.3";
import domain from "./domain.mjs";
import { decodeBase64, encodeBase64 } from "jsr:@std/encoding@1/base64";

const url = Deno.env.get("SUPABASE_URL")!;
const secret = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const db = createClient(url, secret, {
  auth: { persistSession: false, autoRefreshToken: false },
});
const bucket = db.storage.from("ff-proof");
const prefix = "data:image/jpeg;base64,";
function fail(code: string): never {
  throw Object.assign(new Error(code), { code });
}
function value<T>(r: { data: T; error: unknown }): NonNullable<T> {
  if (r.error) fail("operation");
  if (!r.data) fail("missing");
  return r.data;
}
const response = (body: unknown, status = 200) =>
  Response.json(body, { status, headers: { "Cache-Control": "no-store" } });

Deno.serve(async (req) => {
  try {
    const token = req.headers.get("authorization")?.match(/^Bearer (.+)$/i)
      ?.[1];
    if (!token) fail("unauthorized");
    const { data: { user }, error } = await db.auth.getUser(token);
    if (error || !user) fail("unauthorized");
    const member = await db.from("ff_members").select("*").eq("id", user.id).eq(
      "enabled",
      true,
    ).maybeSingle();
    if (member.error) fail("operation");
    const actor = member.data;
    if (!actor || actor.admin_blocked) fail("unauthorized");
    const shop = actor.shop, manager = actor.role === "manager";
    const { pathname, searchParams } = new URL(req.url);
    const route = pathname.split("/fast-fix/").pop();
    const body = req.method === "POST" ? await req.json() : null;
    const current = async () =>
      value(await db.from("ff_shops").select("*").eq("id", shop).single());
    const row = await current();
    if (!row.enabled) fail("unauthorized");
    const expired = Boolean(row.valid_until && row.valid_until < domain.date());
    if (route === "push-device") {
      if(typeof body?.token!=="string"||!/^[A-Za-z0-9_:.-]{32,2048}$/.test(body.token))fail("invalid");
      // getUser above authenticated this exact bearer token.
      const session_id=JSON.parse(new TextDecoder().decode(decodeBase64(token.split(".")[1].replaceAll("-","+").replaceAll("_","/")))).session_id;
      if(!session_id)fail("unauthorized");
      const saved=await db.from("ff_push_devices").upsert({token:body.token,member:user.id,session_id,touched:new Date().toISOString()});
      if(saved.error)fail("operation");
      return response({registered:true});
    }
    if (route === "renewal") {
      if (!manager || !["request","withdraw"].includes(body?.action)) fail("forbidden");
      let image=null;
      if(body.action==="request"){
        if(typeof body.photo!=="string"||!body.photo.startsWith(prefix)||body.photo.length>420000)fail("photo");
        image=body.photo.slice(prefix.length);
        try{
          const data=decodeBase64(image);
          if(data[0]!==255||data[1]!==216||data.at(-2)!==255||data.at(-1)!==217)fail("photo");
          const decoded=jpeg.decode(data,{useTArray:true,maxResolutionInMP:2,maxMemoryUsageInMB:48,tolerantDecoding:false});
          if(decoded.width<32||decoded.height<32)fail("photo");
        }catch{fail("photo");}
        if(!Number.isInteger(body.wallet)||!Number.isInteger(body.config))fail("invalid");
      }
      const result = await db.rpc("ff_paid_renew", {a:user.id,sid:shop,op:body.action,
        days:body.days??null,ticket:body.ticket??null,expected:null,config:body.config??null,wallet:body.wallet??null,image_data:image});
      if(result.error)fail(["billing_changed","conflict"].includes(result.error.message)?result.error.message:"invalid");
      return response({renewal:result.data});
    }
    if (expired && !(manager && route==="state" && searchParams.get("renew")==="1")) fail("unauthorized");
    const flags = row.features ?? {};
    if (route === "staff" && flags.team === false) fail("forbidden");
    if (route === "backup" && flags.backup === false) fail("forbidden");
    if (route === "change") {
      const t = String(body?.type);
      const feature = t === "sale" ? "sales" : t.startsWith("stock") ? "stock" : t === "cash" ? "cash" : "repairs";
      if (flags[feature] === false) fail("forbidden");
    }
    const state = row.ledger ?? domain.empty();
    const profile = {
      id: actor.id,
      name: actor.name,
      role: actor.role,
      billing:manager&&route==="state"&&searchParams.get("renew")==="1"
        ?value(await db.from("ff_billing").select("version,prices,accounts").single()):null,
      expired, renewal:manager ? row.renewal : null,
      shopName: row.name, plan: row.plan, until: row.valid_until, features: row.features,
      shop,
    };
    const view = (s: typeof state) => domain.view(s, actor.role);
    if (route === "state") {
      if (expired) return response({state:domain.empty(),user:profile});
      if (searchParams.get("version") === String(row.revision)) {
        return response({ unchanged: true, user: profile });
      }
      return response({ state: view(state), user: profile });
    }
    if (route === "staff") {
      if (!manager) fail("forbidden");
      const admin = db.auth.admin;
      if (body) {
        if (body.create || body.reset) {
          if (
            typeof body.password !== "string" || body.password.length < 10 ||
            body.password.length > 128
          ) fail("invalid");
        }
        if (body.create) {
          const name = String(body.name ?? "").trim(),
            login = domain.latin(body.login).trim().toLowerCase();
          if (!name || name.length > 110 || !login) fail("invalid");
          const contact = login.includes("@")
            ? { email: login, email_confirm: true }
            : { phone: login.replace(/[ -]/g, ""), phone_confirm: true };
          const created = await admin.createUser({
            ...contact,
            password: body.password,
          });
          if (created.error || !created.data.user) fail("invalid");
          const id = created.data.user.id;
          const result = await db.from("ff_members").insert({
            id,
            shop,
            role: "staff",
            login,
            name,
          });
          if (result.error) {
            await admin.deleteUser(id);
            fail("operation");
          }
        } else {
          const staff = db.from("ff_members").select("id").eq("shop", shop).eq(
            "role",
            "staff",
          ).eq("id", body.id);
          const target = value(await staff.single());
          if (body.reset) {
            if (
              (await admin.updateUserById(target.id, {
                password: body.password,
              })).error
            ) fail("invalid");
          } else if (typeof body.enabled === "boolean") {
            value(
              await db.from("ff_members").update({ enabled: body.enabled }).eq(
                "shop",
                shop,
              ).eq("role", "staff").eq("id", target.id).select("id").single(),
            );
          } else fail("invalid");
        }
      }
      return response({
        staff: value(
          await db.from("ff_members").select("id,login,name,enabled").eq(
            "shop",
            shop,
          ).eq("role", "staff").order("name"),
        ),
      });
    }
    if (route === "change" && body) {
      if (!/^[a-f0-9-]{36}$/.test(body.key)) fail("invalid");
      const previous = await db.from("ff_operations").select("target").eq(
        "shop",
        shop,
      ).eq("actor", actor.id).eq("request_id", body.key).maybeSingle();
      if (previous.error) fail("operation");
      if (previous.data) {
        return response({
          target: previous.data.target,
          state: view((await current()).ledger),
        });
      }
      const files = new Map<string, Uint8Array>();
      const result = domain.apply(
        state,
        body.type,
        body.data,
        actor,
        new Date(),
        (uri: string) => {
          const bytes = decodeBase64(uri.slice(prefix.length));
          if (
            bytes[0] !== 255 || bytes[1] !== 216 || bytes.at(-2) !== 255 ||
            bytes.at(-1) !== 217
          ) fail("photo");
          const id = crypto.randomUUID();
          files.set(shop + "/" + id, bytes);
          return id;
        },
      );
      for (const [key, bytes] of files) {
        value(await bucket.upload(key, bytes, { contentType: "image/jpeg" }));
      }
      const commit = await db.rpc("ff_commit", {
        p_shop: shop,
        p_actor: actor.id,
        p_role: actor.role,
        p_revision: row.revision,
        p_key: body.key,
        p_target: result.target,
        p_ledger: result.state,
      });
      // A timeout may hide a successful commit. Never delete its referenced proof.
      if (commit.error) fail("network");
      if (!commit.data) {
        if (files.size) await bucket.remove([...files.keys()]);
        fail("conflict");
      }
      return response({ target: result.target, state: view(result.state) });
    }
    const visible = view(state);
    const ids = new Set<string>();
    for (const item of [...visible.jobs, ...visible.sales]) {
      if (item.photo) ids.add(item.photo);
      if (item.deliveryPhoto) ids.add(item.deliveryPhoto);
    }
    async function photo(id: string) {
      if (!ids.has(id)) fail("missing");
      const file = value(await bucket.download(shop + "/" + id));
      return prefix + encodeBase64(await file.arrayBuffer());
    }
    if (route?.startsWith("photo/")) {
      return response({ photo: await photo(route.slice(6)) });
    }
    if (route === "backup" && manager) {
      const photos: Record<string, string> = {};
      let size = 0;
      for (const id of ids) {
        photos[id] = await photo(id);
        size += photos[id].length;
        if (size > 42 * 1024 * 1024) fail("backup_size");
      }
      return response({ format: "phone-shop-v1", state, photos });
    }
    fail("forbidden");
  } catch (e) {
    const code = e instanceof Error && "code" in e
      ? String(e.code)
      : "operation";
    return response({ error: code }, code === "unauthorized" ? 401 : 400);
  }
});
