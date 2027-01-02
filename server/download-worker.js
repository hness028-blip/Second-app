// ShutUp download + update server (a separate, small Cloudflare Worker).
// Your code repo stays PRIVATE. This worker reads the newest GitHub release
// with your token (secret GH_TOKEN) and gives people:
//   /            -> a nice download page with one "Download ShutUp" button
//   /apk         -> the newest APK file (always the latest build)
//   /version     -> the newest build number (the app checks this for updates)
//   /key         -> your Gemini key for the app's live voice call, so users don't need
//                   their own key (secret GEMINI_KEY). Turn it off: set secret KEY_OFF = 1
//   /owner?pass= -> checks the owner password (secret ADMIN_PASS, same as your admin password)
//   /perm?id=    -> what this phone may use (plan, features, apps) - the app asks on start
//   /s/<name>    -> websites made inside ShutUp ("website banao"), /site/save, /site/img, /img/<id>.jpg
//   /sitemap.xml, /robots.txt -> so Google can find those websites (all stored in KV)
//   /panel       -> YOUR plans page: every user, their plan, features, apps, daily limit
//                   (needs a KV namespace bound as  KV  - Settings > Bindings > KV namespace)
// Optional: block updates for some phones -> secret HOLD = "id1,id2"
// Optional: block the voice key for some phones -> secret BLOCK = "id1,id2"
const REPO = "hness028-blip/affi";
const APK_NAME = "AFFI.apk";

async function gh(env, path, accept, token) {
  return fetch("https://api.github.com" + path, {
    headers: {
      "Authorization": "Bearer " + (token || env.GH_TOKEN),
      "Accept": accept || "application/vnd.github+json",
      "User-Agent": "shutup-download",
      "X-GitHub-Api-Version": "2022-11-28",
    },
    redirect: "manual",
  });
}

async function latest(env, repo, token) {
  const r = await gh(env, "/repos/" + (repo || REPO) + "/releases/latest", null, token);
  if (!r.ok) throw new Error("GitHub " + r.status);
  return r.json();
}

async function asset(env, rel, name, repo, token) {
  const a = (rel.assets || []).find(x => x.name === name);
  if (!a) throw new Error(name + " not found");
  const r = await gh(env, "/repos/" + (repo || REPO) + "/releases/assets/" + a.id, "application/octet-stream", token);
  const loc = r.headers.get("location");
  return loc ? fetch(loc) : r;          // GitHub sends us to the file; fetch it without the token
}

function page(build, date) {
  return `<!doctype html><html><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>ShutUp - AI Assistant</title>
<style>
body{margin:0;min-height:100vh;display:flex;align-items:center;justify-content:center;
 background:radial-gradient(circle at 50% 30%,#3a0f2e,#0b0610 70%);font-family:system-ui,sans-serif;color:#fff}
.c{text-align:center;padding:32px 24px;max-width:420px}
.ring{width:170px;height:170px;margin:0 auto 22px;border-radius:50%;display:flex;align-items:center;
 justify-content:center;border:3px solid #ff4fa3;box-shadow:0 0 40px #ff4fa388,inset 0 0 30px #ff4fa344}
.ring b{font:800 30px monospace;letter-spacing:2px;background:linear-gradient(90deg,#ff5fae,#9b7bff,#5fd0ff);
 -webkit-background-clip:text;color:transparent}
h1{margin:0 0 6px;font-size:26px}p{color:#c9b8c9;margin:4px 0 22px}
a.btn{display:inline-block;padding:16px 34px;border-radius:30px;background:linear-gradient(90deg,#ff3d8e,#a14dff);
 color:#fff;font-weight:800;font-size:18px;text-decoration:none;box-shadow:0 8px 24px #ff3d8e66}
small{display:block;margin-top:22px;color:#8f7f90;line-height:1.6}
</style></head><body><div class="c">
<div class="ring"><b>SHUTUP</b></div>
<h1>ShutUp AI Assistant</h1>
<p>Build ${build}${date ? " &middot; " + date : ""}</p>
<a class="btn" href="/apk">Download ShutUp</a>
<small>Download finishes &rarr; open the file &rarr; Install.<br>
If Android asks, allow "Install unknown apps" for your browser.<br>
Already installed? It updates on top, your settings stay.</small>
</div></body></html>`;
}

// ---------------------------------------------------------------- plans
const FEATURES = ["chat", "live", "tools", "pdf", "termux", "code", "github", "agent"];
const FEATURE_NAMES = { chat: "Chat", live: "Live voice call", tools: "Tools", pdf: "PDF",
  termux: "Termux", code: "Code runner", github: "GitHub", agent: "Agent (phone ke kaam)" };
const PLANS = {
  Basic: { features: ["chat"], apps: "", chat: 30, live: 0, img: 5 },
  Pro:   { features: ["chat", "live", "tools", "pdf"], apps: "whatsapp,youtube,chrome,camera,gallery,contacts,phone,messages", chat: 200, live: 30, img: 5 },
  Full:  { features: FEATURES, apps: "*", chat: 300, live: 120, img: 10 },      // daily limits (owner has none)
};

async function getUser(env, id) {
  if (!env.KV || !id) return null;
  return JSON.parse((await env.KV.get("u:" + id)) || "null");
}

async function permFor(env, id, info) {
  const cfg = env.KV ? JSON.parse((await env.KV.get("cfg")) || "{}") : {};
  let u = await getUser(env, id);
  if (!u) u = { plan: cfg.defaultPlan || "Full", first: new Date().toISOString() };
  // Free KV allows only 1000 writes+lists a day: write only when something changed or 30 min passed
  const changed = !u.last || Object.keys(info).some(k => (info[k] || "") !== (u[k] || ""))
                  || Date.now() - Date.parse(u.last) > 1800000;
  Object.assign(u, info);
  if (changed) { u.last = new Date().toISOString();
    if (env.KV && id) await env.KV.put("u:" + id, JSON.stringify(u)).catch(() => {}); }
  const p = PLANS[u.plan] || PLANS.Full;
  const features = u.features || p.features;
  return {
    plan: u.plan, features, apps: u.apps != null ? u.apps : p.apps,
    chat_limit: u.chat != null ? u.chat : p.chat, live_limit: u.live != null ? u.live : p.live,
    image_limit: u.img != null ? u.img : p.img,
    blocked: !!u.blocked, note: u.note || "",
    push: Math.max(Number(u.push || 0), Number(cfg.pushAll || 0)),
  };
}

const PANEL = `<!doctype html><html><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1"><title>ShutUp plans</title>
<style>body{margin:0;background:#0b0f19;color:#e8ecf5;font-family:system-ui,sans-serif;padding:14px}
input,select,button{font-size:16px;border-radius:10px;border:1px solid #2b3550;background:#141b2b;color:#fff;padding:10px}
button{background:#2563eb;border:0;font-weight:700}.u{background:#121a2a;border:1px solid #24304a;border-radius:14px;padding:12px;margin:10px 0}
.f{display:inline-block;margin:4px 10px 4px 0}.m{color:#93a3c0;font-size:13px}h2{margin:6px 0}</style></head><body>
<h2>ShutUp - users &amp; plans</h2>
<div><input id="p" type="password" placeholder="Admin password"> <button onclick="load()">Kholo</button></div>
<div id="cfg"></div><div id="list" class="m">Password daal kar Kholo dabayein.</div>
<script>
const F=${JSON.stringify(FEATURES)}, N=${JSON.stringify(FEATURE_NAMES)}, PL=${JSON.stringify(Object.keys(PLANS))};
let P=""; try{P=localStorage.getItem("su_p")||""}catch(e){} document.getElementById("p").value=P;
async function api(b){P=document.getElementById("p").value;const r=await fetch("/panel/api",{method:"POST",headers:{"content-type":"application/json"},body:JSON.stringify(Object.assign({pass:P},b))});if(r.status==403){alert("Ghalat password");throw 0}try{localStorage.setItem("su_p",P)}catch(e){}return r.json()}
function esc(s){return String(s==null?"":s).replace(/[&<>"]/g,c=>({"&":"&amp;","<":"&lt;",">":"&gt;",'"':"&quot;"}[c]))}
async function load(){const d=await api({action:"list"});
 document.getElementById("cfg").innerHTML='<div class="u"><b>Naye users ka plan:</b> <select id="dp">'+PL.map(x=>'<option'+(x==d.cfg.defaultPlan?' selected':'')+'>'+x+'</option>').join("")+'</select> <button onclick="saveCfg()">Save</button> <button onclick="pushAll()" style="background:#16a34a">Sab ko update bhejo</button><div class="m">Basic = sirf chat. Pro = chat, Live, tools, PDF, kuch apps. Full = sab kuch. Roz ki had: Basic 30 sawal, Pro 200 sawal + 30 min Live, Full 300 sawal + 120 min Live (har user ke liye alag bhi badal sakte hain).</div></div>';
 document.getElementById("list").innerHTML=d.users.length?"":"Abhi koi user nahi.";
 for(const u of d.users){const pf=u.features||null;const el=document.createElement("div");el.className="u";
  el.innerHTML='<div style="color:#ffd54a;font-weight:bold">'+(u.note?'Note: '+esc(u.note):'')+'</div><b>'+esc(u.name||"?")+'</b> <span class="m">'+esc(u.phone||"")+' | v'+esc(u.version||"")+' | '+esc((u.last||"").slice(0,16).replace("T"," "))+'</span><div class="m">ID: '+esc(u.id)+'</div>'+
  '<div>Note: <input class="nt" style="width:70%" value="'+esc(u.note||"")+'" placeholder="jaise: Ali, Lahore"></div><div>Plan: <select class="pl">'+PL.map(x=>'<option'+(x==u.plan?' selected':'')+'>'+x+'</option>').join("")+'</select> <label class="f"><input type="checkbox" class="bl"'+(u.blocked?' checked':'')+'> Block</label></div>'+
  '<div class="m">Features (khaali chhorein to plan wale):</div><div>'+F.map(f=>'<label class="f"><input type="checkbox" class="ft" value="'+f+'"'+(pf&&pf.includes(f)?' checked':'')+'> '+N[f]+'</label>').join("")+'</div>'+
  '<div>Apps (comma se, * = sab): <input class="ap" style="width:95%" value="'+esc(u.apps==null?"":u.apps)+'" placeholder="plan wali"></div>'+
  '<div>Roz ke sawal: <input class="ch" style="width:80px" value="'+esc(u.chat==null?"":u.chat)+'" placeholder="plan"> Live minute: <input class="lv" style="width:80px" value="'+esc(u.live==null?"":u.live)+'" placeholder="plan"></div>'+
  '<div style="margin-top:8px"><button class="sv">Save</button> <button class="up" style="background:#16a34a">Update bhejo</button> <button class="dl" style="background:#b91c1c">Delete</button></div>';
  el.querySelector(".sv").onclick=async()=>{const ft=[...el.querySelectorAll(".ft:checked")].map(x=>x.value);const num=v=>v.trim()===""?null:Number(v);
   await api({action:"set",id:u.id,data:{note:el.querySelector(".nt").value.trim(),plan:el.querySelector(".pl").value,blocked:el.querySelector(".bl").checked,features:ft.length?ft:null,apps:el.querySelector(".ap").value.trim()===""?null:el.querySelector(".ap").value.trim(),chat:num(el.querySelector(".ch").value),live:num(el.querySelector(".lv").value)}});alert("Saved")};
  el.querySelector(".up").onclick=async()=>{await api({action:"set",id:u.id,data:{push:Date.now()}});alert("Is user ko update bhej diya")};
  el.querySelector(".dl").onclick=async()=>{if(confirm("Delete "+u.id+"?")){await api({action:"del",id:u.id});load()}};
  document.getElementById("list").appendChild(el)}}
async function pushAll(){if(confirm("Sab users ko update bhejein?")){await api({action:"pushall"});alert("Sab ko update bhej diya")}}
async function saveCfg(){await api({action:"cfg",defaultPlan:document.getElementById("dp").value});alert("Saved")}
</script></body></html>`;

async function panelApi(req, env) {
  const b = await req.json().catch(() => ({}));
  if (!env.ADMIN_PASS || b.pass !== env.ADMIN_PASS) return new Response("no", { status: 403 });
  if (!env.KV) return Response.json({ cfg: {}, users: [], error: "KV binding missing" });
  if (b.action === "list") {
    const cfg = JSON.parse((await env.KV.get("cfg")) || "{}");
    const users = [];
    let cur;
    do {
      const l = await env.KV.list({ prefix: "u:", cursor: cur });
      for (const k of l.keys) {
        const u = JSON.parse((await env.KV.get(k.name)) || "{}");
        u.id = k.name.slice(2);
        users.push(u);
      }
      cur = l.list_complete ? null : l.cursor;
    } while (cur);
    users.sort((a, c) => (c.last || "").localeCompare(a.last || ""));
    return Response.json({ cfg, users });
  }
  if (b.action === "set" && b.id) {
    const u = (await getUser(env, b.id)) || {};
    Object.assign(u, b.data || {});
    await env.KV.put("u:" + b.id, JSON.stringify(u));
    return Response.json({ ok: true });
  }
  if (b.action === "del" && b.id) { await env.KV.delete("u:" + b.id); return Response.json({ ok: true }); }
  if (b.action === "pushall") {          // send the newest update to every phone
    const cfg = JSON.parse((await env.KV.get("cfg")) || "{}");
    cfg.pushAll = Date.now();
    await env.KV.put("cfg", JSON.stringify(cfg));
    return Response.json({ ok: true });
  }
  if (b.action === "cfg") {
    const old = JSON.parse((await env.KV.get("cfg")) || "{}");
    await env.KV.put("cfg", JSON.stringify(Object.assign(old, { defaultPlan: b.defaultPlan || "Full" })));
    return Response.json({ ok: true });
  }
  return Response.json({ ok: false });
}


// ---------------------------------------------------------------- websites made in ShutUp
const SITE_MAX = 900000;
function slugOk(s) { return /^[a-z0-9][a-z0-9-]{1,38}[a-z0-9]$/.test(s || ""); }
async function siteSave(req, env, origin) {
  const b = await req.json().catch(() => ({}));
  const id = String(b.id || ""), html = String(b.html || "");
  let slug = String(b.slug || "").toLowerCase();
  if (!id || !html) return Response.json({ ok: false, error: "khali website" });
  if (html.length > SITE_MAX) return Response.json({ ok: false, error: "website bohat bari hai" });
  if (!slugOk(slug)) slug = "site-" + Date.now().toString(36);
  const blocked = await env.KV.get("siteblock:" + id);
  if (blocked) return Response.json({ ok: false, error: "blocked" });
  let meta = JSON.parse((await env.KV.get("sitemeta:" + slug)) || "null");
  if (meta && meta.id !== id) {                 // name taken by another phone -> new name
    slug = (slug.slice(0, 32) + "-" + Math.random().toString(36).slice(2, 6));
    meta = null;
  }
  const mine = JSON.parse((await env.KV.get("sites:" + id)) || "[]");
  if (!mine.includes(slug)) {
    if (mine.length >= 20) return Response.json({ ok: false, error: "20 websites ki had poori" });
    mine.push(slug);
    await env.KV.put("sites:" + id, JSON.stringify(mine));
  }
  await env.KV.put("site:" + slug, html);
  await env.KV.put("sitemeta:" + slug, JSON.stringify({ id, title: String(b.title || slug).slice(0, 80),
                                                       t: Date.now() }));
  return Response.json({ ok: true, slug, url: origin + "/s/" + slug });
}
async function imgSave(req, env, origin) {
  const b = await req.json().catch(() => ({}));
  const id = String(b.id || ""), data = String(b.data || "");
  if (!id || !data) return Response.json({ ok: false, error: "khali picture" });
  if (data.length > 2000000) return Response.json({ ok: false, error: "picture bohat bari" });
  const name = Date.now().toString(36) + Math.random().toString(36).slice(2, 7);
  const bin = Uint8Array.from(atob(data), c => c.charCodeAt(0));
  await env.KV.put("img:" + name, bin.buffer, { metadata: { id } });
  return Response.json({ ok: true, url: origin + "/img/" + name + ".jpg" });
}
// ---- Play Store: privacy policy + account deletion pages (Second and Mehfil)
const LEGAL_CSS = "body{font-family:system-ui,sans-serif;max-width:760px;margin:auto;padding:22px;line-height:1.55;color:#222}h1{font-size:24px}h2{font-size:17px;margin-top:22px}";
const PRIVACY = `<!doctype html><html><head><meta name="viewport" content="width=device-width,initial-scale=1"><title>Privacy Policy - Second and Mehfil</title><style>${LEGAL_CSS}</style></head><body>
<h1>Privacy Policy</h1><p>For the apps <b>Second</b> and <b>Mehfil</b> (voice rooms, live video and chat), by ShutUp. Last updated: 23 December 2026.</p>
<h2>What we collect</h2><ul>
<li>Sign-in details: your Google account name, email and picture, or your phone number if you sign in with a phone code.</li>
<li>Your profile: name, ID, profile and cover pictures, level, followers and the items you own. If you fill them in: gender, birthday, country and a contact phone number.</li>
<li>Approximate location: only if you allow it, the app uses your phone's approximate location to find your city and area. We save the place names, not your exact map position. It is used to keep the app safe; other users do not see it.</li>
<li>What you post: room chat, private messages, pictures you send, and gifts you send or receive.</li>
<li>Voice and video: the microphone and camera are used only while you are on a mic seat or live. We do not record or store calls.</li>
<li>Device: an Android device ID and phone model, used to stop banned users and fraud.</li>
<li>App activity and errors: when you first and last used the app, time spent on a mic seat, and error reports, used to run and fix the app.</li>
<li>Payments: in the Google Play version coins are bought with Google Play; we get the order number and the product, never your card details. In other versions coins are bought from an official coin seller. Hosts may give a payout account (JazzCash, Easypaisa, bank or USDT) so their salary can be paid.</li>
</ul>
<h2>How we use it</h2><p>To run the app (rooms, chat, gifts, levels), to pay hosts, to keep users safe, and to stop spam, cheating and abuse.</p>
<h2>Safety and moderation</h2><p>To deal with reports and complaints, the app owner and the safety team may read private messages and pictures of the users involved. Pictures may be checked automatically for adult content.</p>
<h2>Sharing</h2><p>We do not sell your data. It is stored with Google Firebase and Cloudflare. Voice and video go through Agora. Sign-in uses Google. We share data with police only when the law requires it.</p>
<h2>Keeping and deleting</h2><p>Your data is kept while your account exists. You can ask us to delete your account and its data at any time: see <a href="/delete-account">Delete my account</a>. We delete it within 30 days, except records we must keep for fraud or the law (for example coin and payment records), which are kept up to 1 year.</p>
<h2>Children</h2><p>The apps are for people aged 18 and over. See our <a href="/child-safety">Child Safety Standards</a>.</p>
<h2>Contact</h2><p>Use the form on <a href="/delete-account">this page</a> (choose "Question"), or message the official account ID 143 inside the app.</p>
</body></html>`;
const DELETE_PAGE = `<!doctype html><html><head><meta name="viewport" content="width=device-width,initial-scale=1"><title>Delete my account - Second and Mehfil</title><style>${LEGAL_CSS}</style></head><body>
<h1>Delete my account</h1><p>Apps: <b>Second</b> and <b>Mehfil</b>, by ShutUp.</p>
<h2>How to ask</h2><p>Fill in this form. We delete the account within 30 days.</p>
<form method="post" action="/delete-account">
<p><select name="app"><option>Second</option><option>Mehfil</option></select>
<select name="kind"><option>Delete my account</option><option>Question</option></select></p>
<p><input name="id" placeholder="Your app ID" required style="width:100%;padding:8px"></p>
<p><input name="contact" placeholder="Google email or phone number you sign in with" required style="width:100%;padding:8px"></p>
<p><textarea name="note" placeholder="Anything else (optional)" style="width:100%;padding:8px"></textarea></p>
<p><button style="padding:10px 18px">Send</button></p></form>
<h2>What is deleted</h2><p>Your profile, pictures, followers, messages, items, levels and sign-in details.</p>
<h2>What is kept</h2><p>Coin, gift and payment records are kept for up to 1 year for fraud checks and the law, then deleted. Coins and items left in the account are lost.</p>
</body></html>`;

const CHILD_SAFETY = `<!doctype html><html><head><meta name="viewport" content="width=device-width,initial-scale=1"><title>Child Safety Standards - Second</title><style>${LEGAL_CSS}</style></head><body>
<h1>Child Safety Standards</h1><p>For the apps <b>Second</b> (com.shutup.second) and <b>Mehfil</b>, by ShutUp. Last updated: 23 December 2026.</p>
<h2>Zero tolerance</h2><p>Second does not allow child sexual abuse and exploitation (CSAE) or child sexual abuse material (CSAM) in any form: in voice rooms, live video, room chat, private messages, pictures, names or profiles.</p>
<h2>What is not allowed</h2><ul>
<li>Any sexual content that shows, describes or is about a person under 18, including drawn or AI-made content.</li>
<li>Grooming: building contact with a child for a sexual purpose, or asking a child for pictures, video or a meeting.</li>
<li>Sextortion, trafficking, or offering, asking for or sharing links to such material.</li>
<li>Praising, joking about or encouraging the abuse of children.</li>
</ul>
<h2>Age</h2><p>Second is for people aged 18 and over. Accounts that belong to a person under 18 are closed when we learn about them.</p>
<h2>How to report</h2><p>Inside the app: open the person's profile card and tap <b>Report</b>. You do not need to leave the app. You can also write to <a href="mailto:hness028@gmail.com?subject=Child%20safety">hness028@gmail.com</a> with the subject "Child safety" and the ID or room number. Please do not send the pictures or videos themselves. If a child is in danger now, call your local emergency number first.</p>
<h2>What we do</h2><ul>
<li>Child safety reports are looked at before all other reports.</li>
<li>Content that breaks these standards is removed as soon as we know about it, and the account and its phone are blocked for good.</li>
<li>We follow child safety laws. CSAM that we confirm is reported to the National Center for Missing and Exploited Children (NCMEC) or the authority responsible in the region, and we work with the police when the law requires it.</li>
</ul>
<h2>Contact for child safety</h2><p>Questions about these standards and how we prevent CSAM: <a href="mailto:hness028@gmail.com?subject=Child%20safety">hness028@gmail.com</a>.</p>
</body></html>`;
async function siteRoutes(req, env, url) {
  const p = url.pathname, origin = url.origin;
  if (p === "/child-safety") return new Response(CHILD_SAFETY, { headers: { "content-type": "text/html; charset=utf-8" } });
  if (p === "/privacy") return new Response(PRIVACY, { headers: { "content-type": "text/html; charset=utf-8" } });
  if (p === "/delete-account" && req.method === "POST") {    // the owner sees these in Control > Delete requests
    const f = await req.formData().catch(() => null);
    const v = (k) => String((f && f.get(k)) || "").slice(0, 300);
    if (!v("id") || !v("contact")) return new Response("Please fill in your ID and contact.", { status: 400 });
    const key = "ban:second:delreq";
    const all = JSON.parse((await env.KV.get(key)) || "[]");
    all.unshift({ app: v("app"), kind: v("kind"), id: v("id"), contact: v("contact"), note: v("note"), at: Date.now() });
    await env.KV.put(key, JSON.stringify(all.slice(0, 500)));
    return new Response(`<!doctype html><meta name="viewport" content="width=device-width,initial-scale=1"><style>${LEGAL_CSS}</style><h1>Received</h1><p>Thank you. We will handle it within 30 days.</p>`, { headers: { "content-type": "text/html; charset=utf-8" } });
  }
  if (p === "/delete-account") return new Response(DELETE_PAGE, { headers: { "content-type": "text/html; charset=utf-8" } });
  if (p === "/site/save" && req.method === "POST") return siteSave(req, env, origin);
  if (p === "/site/img" && req.method === "POST") return imgSave(req, env, origin);
  if (p.startsWith("/s/")) {
    const slug = p.slice(3).replace(/\/+$/, "").toLowerCase();
    const html = slugOk(slug) ? await env.KV.get("site:" + slug) : null;
    if (!html) return new Response("Website nahi mili", { status: 404 });
    return new Response(html, { headers: { "content-type": "text/html; charset=utf-8",
                                           "cache-control": "public, max-age=60" } });
  }
  if (p.startsWith("/img/")) {
    const name = p.slice(5).replace(/\.jpg$/, "");
    const v = await env.KV.get("img:" + name, "arrayBuffer");
    if (!v) return new Response("", { status: 404 });
    return new Response(v, { headers: { "content-type": "image/jpeg", "cache-control": "public, max-age=604800" } });
  }
  if (p === "/robots.txt")
    return new Response("User-agent: *\nAllow: /s/\nAllow: /img/\nDisallow: /panel\nSitemap: " + origin + "/sitemap.xml\n");
  if (p === "/sitemap.xml") {
    const l = await env.KV.list({ prefix: "sitemeta:" });
    const urls = l.keys.map(k => "<url><loc>" + origin + "/s/" + k.name.slice(9) + "</loc></url>").join("");
    return new Response('<?xml version="1.0" encoding="UTF-8"?><urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">'
                        + urls + "</urlset>", { headers: { "content-type": "application/xml" } });
  }
  return null;
}

// ---- VIBE WORLD login (Google or phone number) through the same Firebase project as Second ----
//   /vibe/login?c=CODE   page: Google button + phone OTP (Firebase web)
//   POST /vibe/login/done {c, idToken, vuid}  server checks the token with Firebase, links the account
//   /vibe/login/get?c=CODE   the app picks up {uid, name} once (then it is deleted)
// Needs: shutup.hness028.workers.dev in Firebase > Authentication > Settings > Authorized domains.
const FB = { apiKey: "AIzaSyCeH-8ieLWai0EPxoS_K6TAjg3WWSUZ3Tc", authDomain: "second-641ea.firebaseapp.com",
             projectId: "second-641ea" };
const VLOGIN_HTML = (code) => `<!doctype html><html><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>VIBE WORLD login</title><style>
body{margin:0;font-family:system-ui;background:linear-gradient(160deg,#ff9a3c,#ff5e3a 45%,#7a1f0e);color:#fff;min-height:100vh;
display:flex;align-items:center;justify-content:center}.c{width:88%;max-width:380px;text-align:center}
h1{font-size:34px;margin:0 0 4px}p{opacity:.85;margin:0 0 22px}
button,input{width:100%;box-sizing:border-box;border:0;border-radius:28px;padding:15px;font-size:17px;margin:7px 0}
button{font-weight:800;cursor:pointer}.g{background:#fff;color:#333}.p{background:#2b1408;color:#ffd27a}
input{background:#fff3e6;color:#222;text-align:center}#msg{min-height:22px;margin-top:10px;font-weight:700}
.hid{display:none}</style></head><body><div class="c">
<h1>VIBE WORLD</h1><p>Login to keep your ID on every phone</p>
<button class="g" id="gbtn">Continue with Google</button>
<div style="margin:14px 0;opacity:.8">or with your phone number</div>
<input id="ph" type="tel" placeholder="+92 300 1234567"><div id="rc"></div>
<button class="p" id="sbtn">Send code</button>
<div id="otp" class="hid"><input id="code" type="number" placeholder="6-digit code"><button class="p" id="vbtn">Verify</button></div>
<div id="msg"></div></div>
<script src="https://www.gstatic.com/firebasejs/10.12.2/firebase-app-compat.js"></script>
<script src="https://www.gstatic.com/firebasejs/10.12.2/firebase-auth-compat.js"></script>
<script>
const C=${JSON.stringify(code)};const VU=new URLSearchParams(location.search).get("u")||"";
firebase.initializeApp(${JSON.stringify(FB)});const auth=firebase.auth();
const msg=t=>document.getElementById("msg").textContent=t;
async function done(user){msg("Linking your ID...");const t=await user.getIdToken();
 const r=await fetch("/vibe/login/done",{method:"POST",headers:{"content-type":"application/json"},body:JSON.stringify({c:C,idToken:t,vuid:VU})});
 const j=await r.json();msg(j.ok?"Done! Go back to VIBE WORLD.":"Error: "+(j.error||"try again"));}
document.getElementById("gbtn").onclick=async()=>{try{const r=await auth.signInWithPopup(new firebase.auth.GoogleAuthProvider());await done(r.user);}
 catch(e){msg(e.message)}};
let conf=null;window.rv=new firebase.auth.RecaptchaVerifier("rc",{size:"invisible"});
document.getElementById("sbtn").onclick=async()=>{try{conf=await auth.signInWithPhoneNumber(document.getElementById("ph").value.trim(),window.rv);
 document.getElementById("otp").classList.remove("hid");msg("Code sent");}catch(e){msg(e.message)}};
document.getElementById("vbtn").onclick=async()=>{try{const r=await conf.confirm(document.getElementById("code").value.trim());await done(r.user);}
 catch(e){msg(e.message)}};
</script></body></html>`;

async function vibeLogin(req, env, url) {
  const p = url.pathname;
  const okCode = c => /^[A-Za-z0-9]{8,40}$/.test(c || "");
  if (p === "/vibe/login") {
    const c = url.searchParams.get("c") || "";
    if (!okCode(c)) return new Response("bad code", { status: 400 });
    return new Response(VLOGIN_HTML(c), { headers: { "content-type": "text/html; charset=utf-8", "cache-control": "no-store" } });
  }
  if (p === "/vibe/login/done" && req.method === "POST") {
    if (!env.KV) return Response.json({ ok: false, error: "KV missing" });
    const b = await req.json().catch(() => ({}));
    if (!okCode(b.c) || !b.idToken) return Response.json({ ok: false, error: "bad request" });
    const r = await fetch("https://identitytoolkit.googleapis.com/v1/accounts:lookup?key=" + FB.apiKey, {
      method: "POST", headers: { "content-type": "application/json" }, body: JSON.stringify({ idToken: b.idToken }) });
    const j = await r.json().catch(() => ({}));
    const u = (j.users || [])[0];
    if (!u || !u.localId) return Response.json({ ok: false, error: "login not valid" });
    const key = "vacct:" + u.localId;
    let vuid = await env.KV.get(key);
    if (!vuid) { vuid = String(b.vuid || "").replace(/\D/g, "").slice(0, 12); if (vuid) await env.KV.put(key, vuid).catch(() => {}); }
    const name = (u.displayName || "").slice(0, 30);
    const val = JSON.stringify({ uid: vuid || "", name, acct: u.localId, how: u.phoneNumber ? "phone" : "google" });
    try { await env.KV.put("vlog:" + b.c, val, { expirationTtl: 900 }); }
    catch (e) { return Response.json({ ok: false, error: "server storage full for today (KV limit) - try again later" }); }
    return Response.json({ ok: true });
  }
  if (p === "/vibe/login/get") {
    const c = url.searchParams.get("c") || "";
    if (!okCode(c) || !env.KV) return Response.json({ ok: false });
    const v = await env.KV.get("vlog:" + c).catch(() => null);
    if (!v) return Response.json({ ok: false, wait: true }, { headers: { "cache-control": "no-store" } });
    await env.KV.delete("vlog:" + c).catch(() => {});
    return Response.json(Object.assign({ ok: true }, JSON.parse(v)), { headers: { "cache-control": "no-store" } });
  }
  return null;
}

// owner settings saved from SHUT UP Control (/ban/setconfig, app "second")
async function ownerCfg(env) {
  try { return JSON.parse(await env.KV.get("ban:second:config") || "null") || {}; } catch (e) { return {}; }
}

// ---- Second (voice + live app): its repo is private too, same idea ----
//   /second          -> download page,  /second/apk -> newest APK (most phones),
//   /second/old      -> APK for old 32-bit phones,  /second/version -> newest build number
// Token: secret SECOND_TOKEN (fine-grained, repo Second-, Contents: Read). Falls back to GH_TOKEN.
const SECOND_REPO = "hness028-blip/Second-app";   // public repo: Second + Control builds
const MEHFIL_REPO = "hness028-blip/Second-app";   // Mehfil builds also come from the public repo now
// newest release of one kind = the highest build number (not list order: old low-number releases stay in the repo)
function newestRel(list, prefix) {
  let best = null, bn = -1;
  for (const x of list || []) {
    const t = x.tag_name || "";
    if (!t.startsWith(prefix) || x.draft) continue;
    const n = +(t.slice(prefix.length).replace(/\D/g, "")) || 0;
    if (n > bn) { bn = n; best = x; }
  }
  return best;
}
async function secondRoutes(env, url) {
  const tok = env.SECOND_TOKEN || env.GH_TOKEN;
  if (!tok) return new Response("SECOND_TOKEN secret missing", { status: 500 });
  const rl = await gh(env, "/repos/" + SECOND_REPO + "/releases?per_page=100", null, tok);
  if (!rl.ok) return new Response("GitHub " + rl.status, { status: 502 });
  const rel = newestRel(await rl.json(), "build-");
  if (!rel) return new Response("Second is still building - try again in a few minutes", { headers: { "content-type": "text/plain" } });
  const build = (rel.tag_name || "").replace(/\D/g, "") || "0";
  if (url.pathname === "/second/version") return new Response(build, { headers: { "cache-control": "no-store" } });
  // newest build + how many minutes ago it was published (apps wait a little so a burst of builds is one update)
  if (url.pathname === "/second/version2") {
    const age = Math.floor((Date.now() - Date.parse(rel.published_at || rel.created_at || 0)) / 60000);
    // older app builds show the update box when age >= 8: only let them when the owner SENT this build
    // from SHUT UP Control (config.updateSecond), so phones are not asked again and again
    const cfg = await ownerCfg(env);
    // owner 20 Dec 9:36 pm: every new build goes out to all phones by itself (owner can stop it: config autoSecond = false)
    const sent = cfg.autoSecond === true || +(cfg.updateSecond || 0) >= (+build || 0); // owner 21 Dec: auto-send OFF, he sends updates himself
    return Response.json({ build: +build || 0, age: sent ? age : 0, sent }, { headers: { "cache-control": "no-store" } });
  }
  if (url.pathname === "/second/apk" || url.pathname === "/second/old") {
    const old = url.pathname === "/second/old";
    const names = (rel.assets || []).map(a => a.name);
    const name = old && names.includes("Second-old-phones.apk") ? "Second-old-phones.apk" : "Second.apk";
    const r = await asset(env, rel, name, SECOND_REPO, tok);
    return new Response(r.body, { headers: {
      "content-type": "application/vnd.android.package-archive",
      "content-disposition": 'attachment; filename="Second-build-' + build + (old ? "-old" : "") + '.apk"',
      "cache-control": "no-store" } });
  }
  const sizeOf = n => { const a = (rel.assets || []).find(x => x.name === n); return a ? Math.round(a.size / 1048576) + " MB" : ""; };
  const html = `<!doctype html><html><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>Second - Voice & Live</title><style>body{margin:0;font-family:system-ui;background:radial-gradient(circle at top,#5b2a86,#0b0a12);color:#fff;
min-height:100vh;display:flex;align-items:center;justify-content:center;text-align:center}.c{padding:28px;max-width:360px}
h1{font-size:34px;margin:0 0 6px;background:linear-gradient(90deg,#ffd45e,#ff4fa3);-webkit-background-clip:text;color:transparent}
a.b{display:block;margin:18px 0 8px;padding:16px;border-radius:30px;background:linear-gradient(90deg,#ff4fa3,#7b3cff);color:#fff;
font-weight:800;font-size:18px;text-decoration:none}a.s{color:#bbb;font-size:13px}p{color:#ccc;font-size:14px}</style></head>
<body><div class="c"><h1>Second</h1><p>Voice rooms, live video, gifts and games</p>
<a class="b" href="/second/apk?b=${build}">Download Second</a><p>Build ${build} &middot; ${sizeOf("Second.apk")}</p>
<a class="s" href="/second/old?b=${build}">Old phone? Download this one</a>
<p style="margin-top:22px">After download: open the file and tap Install. If asked, allow "Install unknown apps" for your browser.
Then sign in with Google.</p></div></body></html>`;
  return new Response(html, { headers: { "content-type": "text/html; charset=utf-8", "cache-control": "no-store" } });
}

// ---- Mehfil (the new VIBE app, built from the same Second- repo, releases tagged mehfil-N) ----
//   /mehfil -> download page, /mehfil/apk -> newest APK, /mehfil/old -> old 32-bit phones
async function mehfilRoutes(env, url) {
  const tok = env.SECOND_TOKEN || env.GH_TOKEN;
  if (!tok) return new Response("SECOND_TOKEN secret missing", { status: 500 });
  const r0 = await gh(env, "/repos/" + MEHFIL_REPO + "/releases?per_page=40", null, tok);
  if (!r0.ok) return new Response("GitHub " + r0.status, { status: 502 });
  const rel = newestRel(await r0.json(), "mehfil-");
  if (!rel) return new Response("Mehfil is still building - try again in a few minutes", { headers: { "content-type": "text/plain" } });
  const build = (rel.tag_name || "").replace(/\D/g, "") || "0";
  if (url.pathname === "/mehfil/version") return new Response(build, { headers: { "cache-control": "no-store" } });
  if (url.pathname === "/mehfil/apk" || url.pathname === "/mehfil/old") {
    const old = url.pathname === "/mehfil/old";
    const names = (rel.assets || []).map(a => a.name);
    const name = old && names.includes("Mehfil-old-phones.apk") ? "Mehfil-old-phones.apk" : "Mehfil.apk";
    const r = await asset(env, rel, name, MEHFIL_REPO, tok);
    return new Response(r.body, { headers: {
      "content-type": "application/vnd.android.package-archive",
      "content-disposition": 'attachment; filename="Mehfil-build-' + build + (old ? "-old" : "") + '.apk"',
      "cache-control": "no-store" } });
  }
  const sizeOf = n => { const a = (rel.assets || []).find(x => x.name === n); return a ? Math.round(a.size / 1048576) + " MB" : ""; };
  const mehfilSent = Math.min(+build || 0, +((await ownerCfg(env)).updateMehfil || 0));
  const html = `<!doctype html><html><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>Mehfil - Voice rooms</title><style>body{margin:0;font-family:system-ui;background:radial-gradient(circle at top,#16564f,#071f1d);color:#fff;
min-height:100vh;display:flex;align-items:center;justify-content:center;text-align:center}.c{padding:28px;max-width:360px}
h1{font-size:38px;margin:0 0 6px;background:linear-gradient(90deg,#ffd45e,#3fe0c8);-webkit-background-clip:text;color:transparent}
a.b{display:block;margin:18px 0 8px;padding:16px;border-radius:30px;background:linear-gradient(90deg,#14a99a,#f5c04a);color:#fff;
font-weight:800;font-size:18px;text-decoration:none}a.s{color:#bbb;font-size:13px}p{color:#cde;font-size:14px}</style></head>
<body><!-- Build ${mehfilSent} --><div class="c"><h1>Mehfil</h1><p>Voice rooms, gifts and games</p>
<a class="b" href="/mehfil/apk?b=${build}">Download Mehfil</a><p>Build ${build} &middot; ${sizeOf("Mehfil.apk")}</p>
<a class="s" href="/mehfil/old?b=${build}">Old phone? Download this one</a>
<p style="margin-top:22px">After download: open the file and tap Install. If asked, allow "Install unknown apps" for your browser.</p></div></body></html>`;
  return new Response(html, { headers: { "content-type": "text/html; charset=utf-8", "cache-control": "no-store" } });
}

// ---- SHUT UP Control (owner's own app, releases tagged control-N): /control/apk -> newest APK ----
async function controlRoutes(env, url) {
  const tok = env.SECOND_TOKEN || env.GH_TOKEN;
  if (!tok) return new Response("SECOND_TOKEN secret missing", { status: 500 });
  const r0 = await gh(env, "/repos/" + SECOND_REPO + "/releases?per_page=60", null, tok);
  if (!r0.ok) return new Response("GitHub " + r0.status, { status: 502 });
  const rel = newestRel(await r0.json(), "control-");
  if (!rel) return new Response("Control is still building - try again in a few minutes", { headers: { "content-type": "text/plain" } });
  const build = (rel.tag_name || "").replace(/\D/g, "") || "0";
  if (url.pathname === "/control/version") return new Response(build, { headers: { "cache-control": "no-store" } });
  const r = await asset(env, rel, "Control.apk", SECOND_REPO, tok);
  return new Response(r.body, { headers: {
    "content-type": "application/vnd.android.package-archive",
    "content-disposition": 'attachment; filename="SHUTUP-Control-build-' + build + '.apk"',
    "cache-control": "no-store" } });
}

// ---- Device / ID bans for the voice apps (Second, VIBE WORLD) - needs KV ----
//   POST /ban/seen {app,dev,id,name,model}  -> app reports itself; answer {blocked, why}
//   POST /ban/set  {pass,app,dev|id,on,devices}  -> owner bans/unbans a phone or an ID
//   POST /ban/list {pass,app,id?}  -> devices of an ID, or the newest phones
// ---- ShutUp agent: GitHub access for the owner's own repo, so ShutUp can read / change / build his apps ----
//   POST /agent/gh      {pass, method, path, body}  -> GitHub API (only repos/hness028-blip/..., search/code)
//   POST /agent/joblog  {pass, job}                 -> error lines of a failed build job
async function agentRoutes(req, env, url) {
  const b = await req.json().catch(() => ({}));
  if (!env.ADMIN_PASS || b.pass !== env.ADMIN_PASS) return Response.json({ ok: false, error: "wrong owner password" }, { status: 403 });
  // AGENT_TOKEN (Contents + Actions: read & write on Second-app) if he added one, else GH_TOKEN
  const tok = env.AGENT_TOKEN || env.GH_TOKEN;
  if (!tok) return Response.json({ ok: false, error: "no GitHub token on the server (add secret AGENT_TOKEN)" });
  const H = { "Authorization": "Bearer " + tok, "User-Agent": "ShutUp-agent",
              "Accept": b.raw ? "application/vnd.github.raw" : "application/vnd.github+json",
              "X-GitHub-Api-Version": "2022-11-28" };
  if (url.pathname === "/agent/gh") {
    const path = String(b.path || "");
    if (!/^\/(repos\/hness028-blip\/|search\/code\?)/.test(path)) return Response.json({ ok: false, error: "path not allowed" });
    const method = String(b.method || "GET").toUpperCase();
    if (!["GET", "PUT", "POST", "PATCH"].includes(method)) return Response.json({ ok: false, error: "method not allowed" });
    const init = { method, headers: H };
    if (b.body !== undefined && method !== "GET") { init.body = JSON.stringify(b.body); H["content-type"] = "application/json"; }
    const r = await fetch("https://api.github.com" + path, init);
    if ((r.status === 403 || r.status === 404) && method !== "GET")
      return Response.json({ ok: false, error: "GitHub said " + r.status + ": the server's GitHub token may not write to Second-app. "
        + "Owner: make a token with Contents + Actions = Read and write for Second-app and save it in Cloudflare worker 'shutup' as secret AGENT_TOKEN." }, { status: r.status });
    return new Response(r.body, { status: r.status, headers: { "content-type": r.headers.get("content-type") || "text/plain" } });
  }
  if (url.pathname === "/agent/joblog") {
    const job = String(b.job || "").replace(/\D/g, "");
    const r = await fetch("https://api.github.com/repos/hness028-blip/Second-app/actions/jobs/" + job + "/logs", { headers: H });
    const t = await r.text();
    const lines = t.split("\n");
    const out = [];
    for (let i = 0; i < lines.length; i++) {
      if (/error|Error:|FAILURE|Exception|e: |\bfailed\b/.test(lines[i])) {
        out.push(lines[i].replace(/^\S+Z /, "").slice(0, 300));
        if (out.length > 60) break;
      }
    }
    return Response.json({ ok: r.ok, status: r.status, errors: out.join("\n").slice(0, 9000) });
  }
  return Response.json({ ok: false, error: "unknown" });
}

// ---- Google Play payments: ask Google itself if a purchase is real. Needs the Cloudflare secret PLAY_SA_JSON
// (the JSON key of a Google Cloud service account that Play Console lets view orders).
let gTok = { t: "", exp: 0 };
async function playToken(env) {
  if (gTok.t && Date.now() < gTok.exp) return gTok.t;
  const sa = JSON.parse(env.PLAY_SA_JSON);
  const b64u = (x) => btoa(typeof x === "string" ? x : String.fromCharCode(...new Uint8Array(x))).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
  const now = Math.floor(Date.now() / 1000);
  const head = b64u(JSON.stringify({ alg: "RS256", typ: "JWT" })) + "." + b64u(JSON.stringify({
    iss: sa.client_email, scope: "https://www.googleapis.com/auth/androidpublisher", aud: "https://oauth2.googleapis.com/token", iat: now, exp: now + 3600 }));
  const der = Uint8Array.from(atob(sa.private_key.replace(/-----[^-]+-----/g, "").replace(/\s/g, "")), c => c.charCodeAt(0));
  const key = await crypto.subtle.importKey("pkcs8", der, { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" }, false, ["sign"]);
  const sig = await crypto.subtle.sign("RSASSA-PKCS1-v1_5", key, new TextEncoder().encode(head));
  const r = await fetch("https://oauth2.googleapis.com/token", { method: "POST", headers: { "content-type": "application/x-www-form-urlencoded" },
    body: "grant_type=" + encodeURIComponent("urn:ietf:params:oauth:grant-type:jwt-bearer") + "&assertion=" + head + "." + b64u(sig) });
  const j = await r.json();
  if (!j.access_token) throw new Error("Google key refused: " + (j.error_description || j.error || r.status));
  gTok = { t: j.access_token, exp: Date.now() + 50 * 60 * 1000 };
  return gTok.t;
}
// product id = gold_<amount>; only these amounts exist (Second, and Mehfil = 10x)
const IAP_GOLD = [1400, 7000, 14000, 35000, 70000, 140000];
const IAP_PKG = { "com.shutup.second": 1, "com.shutup.mehfil": 10 };

async function banRoutes(req, env, url) {
  const j = async () => { try { return await req.json(); } catch (e) { return {}; } };
  const b = await j();
  const app = String(b.app || "second").replace(/[^a-z0-9]/gi, "").slice(0, 20);
  const K = (k) => "ban:" + app + ":" + k;
  const get = async (k) => { try { return JSON.parse(await env.KV.get(K(k)) || "null"); } catch (e) { return null; } };
  const put = (k, v) => env.KV.put(K(k), JSON.stringify(v));
  // an ID can hold SEVERAL powers (owner 21 Dec): roles:<id> = full list, role:<id> = the highest one (older apps read this)
  const RANK = ["CEO", "Co-Owner", "Super Admin", "Super Manager", "Manager", "Admin", "Supervisor", "Moderator", "Official", "CS", "Super Reseller", "Reseller", "VIP Reseller", "Sub Reseller", "Super BD", "BD", "Super Agency", "Agency", "Agent", "Super Host", "Host"];
  const rk = (r) => { const i = RANK.indexOf(r); return i < 0 ? 99 : i; };
  const rolesFor = async (id) => {
    const l = await get("roles:" + id);
    if (Array.isArray(l) && l.length) return l;
    const one = (await env.KV.get(K("role:" + id))) || "";
    return one ? [one] : [];
  };
  const saveRoles = async (id, list) => {
    const l = [...new Set(list.map(r => String(r || "").slice(0, 20)).filter(Boolean))].sort((a, c) => rk(a) - rk(c)).slice(0, 21);
    if (l.length) { await put("roles:" + id, l); await env.KV.put(K("role:" + id), l[0]); }
    else { await env.KV.delete(K("roles:" + id)); await env.KV.delete(K("role:" + id)); }
    return l;
  };
  if (url.pathname === "/ban/iap") {
    if (!env.PLAY_SA_JSON) return Response.json({ ok: false, error: "Google payments are not switched on yet" });
    if (b.check) { await playToken(env); return Response.json({ ok: true }); }
    const token = String(b.token || "").slice(0, 2000), id = String(b.id || "").slice(0, 40);
    if (!token || !id) return Response.json({ ok: false, error: "Purchase missing" });
    const hash = [...new Uint8Array(await crypto.subtle.digest("SHA-256", new TextEncoder().encode(token)))].map(v => v.toString(16).padStart(2, "0")).join("");
    const rec = await get("iap:" + hash);
    if (rec && rec.id !== id) return Response.json({ ok: false, error: "This payment belongs to another ID" });
    if (b.finish) {      // the phone has saved the gold: this purchase never pays again
      if (!rec) return Response.json({ ok: false, error: "Payment not found" });
      if (!rec.done) await put("iap:" + hash, { ...rec, done: Date.now() });
      return Response.json({ ok: true });
    }
    if (rec) return Response.json({ ok: true, gold: rec.gold, done: !!rec.done });
    const pkg = String(b.pkg || ""), product = String(b.product || ""), x = Object.hasOwn(IAP_PKG, pkg) ? IAP_PKG[pkg] : 0;
    const gold = +((/^gold_(\d{1,9})$/.exec(product) || [])[1] || 0);
    if (!x || !IAP_GOLD.includes(gold / x)) return Response.json({ ok: false, error: "Unknown pack" });
    const r = await fetch("https://androidpublisher.googleapis.com/androidpublisher/v3/applications/" + pkg + "/purchases/products/" + product + "/tokens/" + encodeURIComponent(token),
      { headers: { authorization: "Bearer " + (await playToken(env)) } });
    const p = await r.json().catch(() => ({}));
    if (!r.ok) return Response.json({ ok: false, error: "Google could not confirm this payment (" + r.status + ")" });
    if (p.purchaseState !== 0) return Response.json({ ok: false, error: p.purchaseState === 2 ? "Payment is still waiting" : "Payment was cancelled" });
    if (p.consumptionState === 1) return Response.json({ ok: false, error: "This payment was already used" });
    if (p.obfuscatedExternalAccountId !== id) return Response.json({ ok: false, error: "This payment belongs to another ID" });
    const total = gold * Math.max(1, Math.min(100, Math.floor(+p.quantity || 1)));
    await put("iap:" + hash, { id, gold: total, order: String(p.orderId || ""), at: Date.now() });   // a failed write gives no gold: the phone asks again
    try {      // shows in Control's gold log
      const log = (await get("goldlog")) || [];
      await put("goldlog", [{ id: String(b.sid || id).slice(0, 20), n: total, at: Date.now(), note: "Google Play " + String(p.orderId || "") }, ...log].slice(0, 300));
    } catch (e) {}
    return Response.json({ ok: true, gold: total, done: false });
  }
  if (url.pathname === "/ban/seen") {
    const dev = String(b.dev || "").slice(0, 80), id = String(b.id || "").slice(0, 20);
    if (!dev) return Response.json({ blocked: false });
    // free KV allows only ~1000 writes a day: write only when something changed or every 6 hours
    const d = (await get("dev:" + dev)) || { ids: [] };
    const before = JSON.stringify([d.ids, d.name, d.model, d.lastId]);
    // how many IDs this phone may make: the owner's number for this phone, else the app default (0 = no limit)
    if (String(b.sid || "") === "143" && !d.owner) { d.owner = true; d.last = 0; }
    if (id && !d.ids.includes(id)) {
      const cfg = (await get("config")) || {};
      const lim = +(d.allow ?? cfg.idsPerPhone ?? 0) || 0;
      // the owner's phone (ID 143 was ever used on it) may make as many IDs as he wants
      if (String(b.sid || "") === "143") d.owner = true;
      if (lim > 0 && d.ids.length >= lim && String(b.sid || "") !== "143" && !d.owner)
        return Response.json({ blocked: true, why: "This phone already has " + d.ids.length + " ID(s). Log in with your old ID - or ask the owner to allow more IDs on this phone." });
      d.ids = [id, ...d.ids].slice(0, 20);
    }
    d.name = String(b.name || d.name || "").slice(0, 40); d.model = String(b.model || d.model || "").slice(0, 60);
    d.lastId = id;
    const changed = before !== JSON.stringify([d.ids, d.name, d.model, d.lastId]);
    if (changed || Date.now() - (d.last || 0) > 6 * 3600 * 1000) {
      d.last = Date.now();
      await put("dev:" + dev, d).catch(() => {});
      const recent = (await get("recent")) || [];
      if (recent[0] !== dev) await put("recent", [dev, ...recent.filter(v => v !== dev)].slice(0, 200)).catch(() => {});
    }
    if (id && changed) {
      const x = (await get("id:" + id)) || [];
      if (!x.includes(dev)) await put("id:" + id, [dev, ...x].slice(0, 20)).catch(() => {});
    }
    if (await env.KV.get(K("bandev:" + dev))) return Response.json({ blocked: true, why: "This phone is blocked" });
    if (id && await env.KV.get(K("banid:" + id))) return Response.json({ blocked: true, why: "This ID is blocked" });
    // the app's real ID and the ID people see (a special ID like 143) both count: the owner / Control
    // may have typed either one
    const sid = String(b.sid || "").slice(0, 20);
    const keys = [...new Set([id, sid].filter(Boolean))];
    let grant = null, roles = [], gold = 0;
    for (const k of keys) {
      if (!grant) grant = await get("vip:" + k);           // VIP / SVIP the owner gave this ID
      if (!roles.length) roles = await rolesFor(k);        // staff powers the owner gave
      const g = +((await env.KV.get(K("gold:" + k))) || 0); // gold sent; handed over once
      if (g !== 0) { gold += g; await env.KV.delete(K("gold:" + k)).catch(() => {}); }
    }
    return Response.json({ blocked: false, grant: grant || null, role: roles[0] || "", roles, gold });
  }
  // ---- staff pass powers down their chain (owner 20 Dec: "powers aage transfer nahi ho rahi").
  // The phone proves its ID by its device (seen in /ban/seen). Role goes straight on; the owner
  // sees everyone in his staff list and can remove anyone, and every give/remove is logged (teamlog).
  // Gmail + city of users: kept here (as KV metadata, so one list call reads everyone), read only with the owner password
  const PI = { sid: 20, name: 40, email: 100, area: 60, city: 60, district: 60, province: 60, locCountry: 40 };
  const piSave = async (uid, x) => {
    const key = K("pi:" + uid);
    const cur = (await env.KV.getWithMetadata(key)).metadata || {};
    const next = { ...cur };
    for (const f in PI) { const v = String(x[f] ?? "").trim().slice(0, PI[f]); if (v) next[f] = v; }
    // the time alone is no reason to write again within a day (free write limit)
    if (+x.cityAt && (JSON.stringify(next) !== JSON.stringify(cur) || +x.cityAt - (cur.cityAt || 0) > 86400000)) next.cityAt = +x.cityAt;
    if (JSON.stringify(next) !== JSON.stringify(cur)) await env.KV.put(key, "1", { metadata: next });
  };
  if (url.pathname === "/ban/myinfo") {
    const dev = String(b.dev || "").slice(0, 80), uid = String(b.id || "").slice(0, 40);
    const devs = (await get("id:" + uid)) || [], dd = (await get("dev:" + dev)) || { ids: [] };
    if (!dev || !uid || (!devs.includes(dev) && !(dd.ids || []).includes(uid))) return Response.json({ ok: false, error: "This phone is not checked yet" });
    await piSave(uid, b);
    return Response.json({ ok: true });
  }
  // wheel games (Bounty Football, Luxury Car, Speed Racing): one round for everyone every 45 s. The result comes from a
  // secret random key + the round number, by fixed chances (1/x shared out to 100%, shown in the app under "?").
  // It depends on nothing else - not on who plays or how much - and is told only after the 30 s to play are over.
  if (url.pathname === "/ban/wheel") {
    const X = { bf: [2, 5, 8, 18, 20, 30, 50, 66, 88, 100], lc: [2, 5, 7, 12, 19, 31, 50, 69, 88, 157], sr: [2, 5, 8, 18, 20, 30, 50, 66, 88, 100], gk: [5, 5, 5, 5, 10, 15, 25, 45], lk: [2, 8, 2], dt: [2, 45, 2], s7: [2, 8, 2],
      gs: [3, 4, 6, 8, 12, 25, 50, 100], o7: [3, 4, 6, 8, 12, 20, 50, 77], wc: [2, 5, 8, 18, 20, 30, 50, 66, 88, 100], ol: [3, 4, 5, 10, 15, 25, 50, 100], ft: [2, 8, 2], lg: [2, 8, 2],
      mj: [2, 5, 8, 12, 20, 30, 50, 100], fr: [2, 5, 8, 18, 20, 30, 50, 66, 88, 100] }[String(b.g || "")];
    if (!X) return Response.json({ ok: false, error: "No such game" });
    let hex = await env.KV.get("game:wheelkey", { cacheTtl: 3600 });
    if (!hex) {
      hex = [...crypto.getRandomValues(new Uint8Array(32))].map(v => v.toString(16).padStart(2, "0")).join("");
      await env.KV.put("game:wheelkey", hex);
      return Response.json({ ok: false, error: "The game is starting - one moment" });
    }
    const key = await crypto.subtle.importKey("raw", new TextEncoder().encode(hex), { name: "HMAC", hash: "SHA-256" }, false, ["sign"]);
    // luck: chance = 1 / x^a (a = 1 normal). The owner's change counts from a later round, so finished rounds never change.
    const lk = ((await env.KV.get("game:luck", { type: "json", cacheTtl: 60 })) || {})[b.g] || [];
    const aOf = (r) => { let a = 1; for (const e of lk) if (e.from <= r) a = e.a; return a; };
    // wins: in how many of 100 rounds a sign wins at all (100 = always). The rest are 'no win' rounds (-1), shown in the app under "?".
    const wOf = (r) => { let w = 100; for (const e of lk) if (e.from <= r) w = e.w ?? 100; return w; };
    const pick = async (r) => {
      const h = new DataView(await crypto.subtle.sign("HMAC", key, new TextEncoder().encode(b.g + ":" + r)));
      if (h.getUint32(8) / 4294967296 * 100 >= wOf(r)) return -1;
      const W = X.map(x => Math.pow(x, -aOf(r))), sum = W.reduce((s, x) => s + x, 0);
      let u = (h.getUint32(0) * 2097152 + (h.getUint32(4) >>> 11)) / 9007199254740992 * sum;
      for (let i = 0; i < X.length; i++) { u -= W[i]; if (u < 0) return i; }
      return 0;
    };
    const now = Date.now(), cur = Math.floor(now / 45000), done = (r) => now >= r * 45000 + 30500;
    if (+b.v !== 2 && lk.some(e => (e.w ?? 100) < 100)) return Response.json({ ok: false, error: "Please update the app to play" });
    const res = {};
    for (const q of (Array.isArray(b.rounds) ? b.rounds : []).slice(0, 20)) { const r = Math.floor(+q); if (r > 0 && r <= cur && done(r)) res[r] = await pick(r); }
    const hist = await Promise.all([...Array(12)].map((_, i) => pick(cur - 1 - i)));
    return Response.json({ ok: true, now: Date.now(), res, hist, luck: aOf(cur), wins: wOf(cur) });
  }
  // optional phone number a person writes in Edit profile; only the owner (password) can read it: /ban/phones
  if (url.pathname === "/ban/myphone") {
    const dev = String(b.dev || "").slice(0, 80), uid = String(b.id || "").slice(0, 40), sid = String(b.sid || "").slice(0, 20);
    const devs = (await get("id:" + uid)) || [], dd = (await get("dev:" + dev)) || { ids: [] };
    if (!dev || !uid || (!devs.includes(dev) && !(dd.ids || []).includes(uid))) return Response.json({ ok: false, error: "This phone is not checked yet - wait 1 minute and try again" });
    const no = String(b.phone || "").replace(/[^0-9+]/g, "").slice(0, 18);
    if (no) await env.KV.put(K("ph:" + uid), no); else await env.KV.delete(K("ph:" + uid));
    return Response.json({ ok: true });
  }
  if (url.pathname === "/ban/team") {
    const TEAM = {
      "CEO": ["Co-Owner", "Super Admin", "Super Manager", "Manager", "Admin", "Moderator", "CS", "Official", "Super Reseller", "Reseller", "Super BD", "BD", "Super Agency", "Agency", "Agent", "Super Host", "Host"],
      "Co-Owner": ["Super Admin", "Super Manager", "Manager", "Admin", "Moderator", "CS", "Super Reseller", "Reseller", "Super BD", "BD", "Super Agency", "Agency", "Agent", "Super Host", "Host"],
      "Super Admin": ["Manager", "Admin", "Moderator", "CS", "Reseller", "Super BD", "BD", "Agency", "Agent", "Host"],
      "Super Manager": ["Manager", "Reseller"],
      "Super Reseller": ["Reseller", "Sub Reseller"],
      "Super Agency": ["Agency", "Host"],
      "Manager": ["Reseller"], "Reseller": ["Super BD"], "Super BD": ["BD"], "BD": ["Agency", "Agent"], "Agency": ["Host"],
    };
    const dev = String(b.dev || "").slice(0, 80), uid = String(b.id || "").slice(0, 40), sid = String(b.sid || "").slice(0, 20);
    if (!dev || !uid) return Response.json({ ok: false, error: "Open the app once more, then try again" });
    const devs = (await get("id:" + uid)) || [], dd = (await get("dev:" + dev)) || { ids: [] };
    if (!devs.includes(dev) && !(dd.ids || []).includes(uid)) return Response.json({ ok: false, error: "This phone is not checked yet - wait 1 minute and try again" });
    let roles = [];
    for (const k of [sid, uid]) if (k && !roles.length) roles = await rolesFor(k);
    const role = roles[0] || "";
    const by = sid || uid, can = [...new Set(roles.flatMap(r => TEAM[r] || []))];
    const all = (await get("staff")) || {}, par = (await get("staffby")) || {};
    if (b.give !== undefined) {
      const id = String(b.give || "").replace(/\D/g, "").slice(0, 12), nr = String(b.role || "").slice(0, 20);
      if (!id || id === "143" || id === by) return Response.json({ ok: false, error: "Wrong ID" });
      const cur = await rolesFor(id);
      if (nr) {
        // owner 25 + 31 Dec: nobody but the owner puts a post on an ID; staff send him a request (My team in the app).
        // Very old apps still tried it here, and a Reseller could even make a Super BD. TEAM is only for taking off now.
        return Response.json({ ok: false, error: "Only the owner gives posts. Update the app: My team sends him your request" });
      } else {
        if (par[id] !== by) return Response.json({ ok: false, error: "You can only remove your own team" });
        const left = await saveRoles(id, cur.filter(r => !can.includes(r)));   // powers the owner gave himself stay
        if (left.length) all[id] = left.join(", "); else delete all[id];
        delete par[id];
      }
      await put("staff", all); await put("staffby", par);
      const log = (await get("teamlog")) || [];
      await put("teamlog", [{ by, byRole: role, id, role: nr, at: Date.now() }, ...log].slice(0, 500));
    }
    const team = Object.keys(par).filter(k => par[k] === by).map(k => ({ id: k, role: all[k] || "" }));
    return Response.json({ ok: true, role, roles, can: [], team });
  }
  // ---- owner 2 Jan 2027: somebody the owner picked says yes to a post request (Owner > Special powers, settings key "lent").
  // Who asks is proved by the Firebase login, never by what the phone says about itself. Only a post the owner ticked
  // for exactly this account, and never for the owner, himself, another one with special powers, or the same / a bigger post.
  if (url.pathname === "/ban/approve") {
    const no = (error) => Response.json({ ok: false, error });
    const give = String(b.give || "").replace(/\D/g, "").slice(0, 12), role = String(b.role || "").slice(0, 20);
    if (!give || !RANK.includes(role)) return no("Wrong ID or post");
    if (!b.tok) return no("Update the app, then try again");
    const r = await fetch("https://identitytoolkit.googleapis.com/v1/accounts:lookup?key=" + FB.apiKey, {
      method: "POST", headers: { "content-type": "application/json" }, body: JSON.stringify({ idToken: String(b.tok) }) });
    const uid = (((await r.json().catch(() => ({}))).users || [])[0] || {}).localId;
    if (!uid) return no("Login not valid - close the app, open it and try again");
    const lent = ((await get("config")) || {}).lent || {};
    const mine = Object.prototype.hasOwnProperty.call(lent, uid) ? lent[uid] : null;
    if (!mine || !Array.isArray(mine.p) || !mine.p.includes("ok:" + role)) return no("The app owner did not give you this power");
    const me = String(mine.s || "");
    if (give === "143" || give === me) return no("Wrong ID");
    if (Object.values(lent).some(x => x && String(x.s) === give)) return no("This ID has special powers - only the owner can change it");
    const PW = { "CEO": 100, "Co-Owner": 95, "Super Admin": 90, "Super Manager": 85, "Manager": 80, "Admin": 70, "Supervisor": 68, "Moderator": 65,
      "Official": 60, "CS": 50, "Super Reseller": 45, "Reseller": 40, "VIP Reseller": 40, "Sub Reseller": 38, "Super BD": 35, "BD": 30,
      "Super Agency": 28, "Agency": 25, "Agent": 20, "Super Host": 15, "Host": 10 };   // same as kRolePower in the app
    const top = (l) => l.reduce((m, x) => Math.max(m, PW[x] || 0), 0);
    const cur = await rolesFor(give), t = top(cur);
    if (t > PW.Host && t >= top(await rolesFor(me))) return no("A smaller power can not do anything to the same or a bigger power.");
    // a post comes with what lies under it, like Posts.full in the app; selling posts only under a selling post
    const LOW = ["Super Admin", "Super Manager", "Manager", "Admin", "Supervisor", "Moderator", "CS", "Super BD", "BD", "Super Agency", "Agency", "Agent", "Super Host", "Host"];
    const BELOW = { "CEO": LOW, "Co-Owner": LOW,
      "Super Admin": ["Manager", "Admin", "Supervisor", "Moderator", "CS", "Super BD", "BD", "Agency", "Agent", "Host"],
      "Super Manager": ["Manager", "Super BD", "BD", "Super Agency", "Agency", "Agent", "Host"],
      "Manager": ["Super BD", "BD", "Super Agency", "Agency", "Agent", "Host"], "Super Reseller": ["Reseller", "Sub Reseller"],
      "Super BD": ["BD", "Super Agency", "Agency", "Agent", "Host"], "BD": ["Agency", "Agent", "Host"], "Super Agency": ["Agency", "Host"],
      "Agency": ["Host"], "Super Host": ["Host"] };
    const list = await saveRoles(give, [...cur, role, ...(BELOW[role] || []), "Host"]);
    const all = (await get("staff")) || {};
    all[give] = list.join(", ");
    await put("staff", all);
    const log = (await get("teamlog")) || [];
    await put("teamlog", [{ by: me, byRole: "approved for the owner", id: give, role, at: Date.now() }, ...log].slice(0, 500));
    return Response.json({ ok: true, roles: list });
  }
  // ---- public routes the apps call (config, reseller sends) - these must live here, in banRoutes
  // app settings the owner controls (games on/off, gifts off, notice, maintenance); every phone reads them
  if (url.pathname === "/ban/config") {
    const cfg = (await get("config")) || {};
    // owner 20 Dec: Second updates go to every phone by themselves. Installed apps only show the update
    // box when config.updateSecond is above their build, so while autoSecond is on, say "every build is sent".
    if (cfg.autoSecond === true) cfg.updateSecond = 999999; // auto-send only if switched on again
    cfg.lentApprove = true;   // this server has /ban/approve: the app shows the approve ticks (never saved, so it goes with the route)
    return Response.json({ ok: true, config: cfg });
  }
  // a reseller can be saved under the app's real ID or the ID people see (b.sid); use whichever exists
  if (["/ban/rsend", "/ban/rvsend", "/ban/rme", "/ban/rgive"].includes(url.pathname) && b.sid && !(await get("rs:" + String(b.rid || "")))) {
    if (await get("rs:" + String(b.sid))) b.rid = String(b.sid);
  }
  // a SUPER reseller passes gold from their own stock to a reseller under them (makes that reseller if new)
  if (url.pathname === "/ban/rgive") {
    const rid = String(b.rid || ""), sub = String(b.sub || "").slice(0, 20), n = Math.floor(+b.gold || 0);
    const r = await get("rs:" + rid);
    if (!r || r.pin !== String(b.pin || "")) return Response.json({ ok: false, error: "Wrong reseller ID or PIN" });
    if (r.frozen) return Response.json({ ok: false, error: "This reseller is frozen by the owner" });
    if (!r.super) return Response.json({ ok: false, error: "Only a super reseller can do this" });
    if (!sub || sub === rid) return Response.json({ ok: false, error: "Reseller ID needed" });
    if (n < 0) return Response.json({ ok: false, error: "Gold can't be minus" });
    if (r.stock < n) return Response.json({ ok: false, error: "Not enough stock (" + r.stock + ")" });
    let s = await get("rs:" + sub);
    if (s && s.super) return Response.json({ ok: false, error: "That ID is a super reseller" });
    if (s && s.parent && s.parent !== rid) return Response.json({ ok: false, error: "That reseller belongs to another super reseller" });
    if (s && !s.parent && (s.given || 0) > 0) return Response.json({ ok: false, error: "That reseller belongs to the owner" });
    const isNew = !s;
    s = s || { stock: 0, sent: 0, pin: "", frozen: false, given: 0 };
    if (isNew && !b.subPin) return Response.json({ ok: false, error: "New reseller: set a PIN for them" });
    if (b.subPin) s.pin = String(b.subPin).slice(0, 12);
    if (typeof b.frozen === "boolean") s.frozen = b.frozen;
    s.parent = rid; s.stock += n; s.got = (s.got || 0) + n;
    r.stock -= n; r.passed = (r.passed || 0) + n;
    r.subs = [...new Set([sub, ...(r.subs || [])])];
    await put("rs:" + sub, s); await put("rs:" + rid, r);
    const all = (await get("rlist")) || [];
    if (!all.includes(sub)) await put("rlist", [sub, ...all]);
    if (!(await env.KV.get(K("role:" + sub)))) {      // so the Coin Seller page opens on their phone
      await env.KV.put(K("role:" + sub), "Reseller");
      const st = (await get("staff")) || {}; st[sub] = "Reseller"; await put("staff", st);
    }
    const log = (await get("rlog")) || [];
    if (n > 0) await put("rlog", [{ rid, to: sub, n, at: Date.now(), sub: true, note: "stock to reseller" }, ...log].slice(0, 1000));
    return Response.json({ ok: true, stock: r.stock });
  }
  // a reseller sends gold from the stock the owner gave them; every send is logged for the owner
  if (url.pathname === "/ban/rsend") {
    const rid = String(b.rid || ""), to = String(b.to || ""), n = Math.floor(+b.gold || 0);
    const r = await get("rs:" + rid);
    if (!r || r.pin !== String(b.pin || "")) return Response.json({ ok: false, error: "Wrong reseller ID or PIN" });
    if (r.frozen) return Response.json({ ok: false, error: "This reseller is frozen by the owner" });
    if (!to || n <= 0) return Response.json({ ok: false, error: "ID and gold needed" });
    if (r.stock < n) return Response.json({ ok: false, error: "Not enough stock (" + r.stock + ")" });
    r.stock -= n; r.sent = (r.sent || 0) + n;
    await put("rs:" + rid, r);
    const cur = +((await env.KV.get(K("gold:" + to))) || 0);
    await env.KV.put(K("gold:" + to), String(cur + n));
    const log = (await get("rlog")) || [];
    await put("rlog", [{ rid, to, n, at: Date.now(), note: String(b.note || "").slice(0, 80) }, ...log].slice(0, 1000));
    return Response.json({ ok: true, stock: r.stock });
  }
  // VIP reseller: gives a VIP / SVIP (30 days) from the VIP stock the owner gave them
  if (url.pathname === "/ban/rvsend") {
    const rid = String(b.rid || ""), to = String(b.to || "");
    const kind = b.kind === "svip" ? "svip" : "vip", lv = Math.max(1, Math.min(8, +b.lv || 0));
    const r = await get("rs:" + rid);
    if (!r || r.pin !== String(b.pin || "")) return Response.json({ ok: false, error: "Wrong reseller ID or PIN" });
    if (r.frozen) return Response.json({ ok: false, error: "This reseller is frozen by the owner" });
    if (!to) return Response.json({ ok: false, error: "User ID needed" });
    const key = kind + lv; r.vst = r.vst || {};
    if ((r.vst[key] || 0) < 1) return Response.json({ ok: false, error: "No " + key.toUpperCase() + " left in your stock" });
    r.vst[key] -= 1;
    await put("rs:" + rid, r);
    const old = (await get("vip:" + to)) || { vip: 0, svip: 0, until: 0 };
    const now = Math.floor(Date.now() / 1000);
    const until = Math.max(old.until || 0, now) + 30 * 86400;
    await put("vip:" + to, { vip: kind === "vip" ? Math.max(lv, old.vip || 0) : (old.vip || 0), svip: kind === "svip" ? Math.max(lv, old.svip || 0) : (old.svip || 0), until, at: Date.now() });
    const log = (await get("rlog")) || [];
    await put("rlog", [{ rid, to, n: 0, vip: key, at: Date.now() }, ...log].slice(0, 1000));
    return Response.json({ ok: true, vst: r.vst });
  }
  if (url.pathname === "/ban/rme") {      // reseller checks own stock + own last sends
    const rid = String(b.rid || ""); const r = await get("rs:" + rid);
    if (!r || r.pin !== String(b.pin || "")) return Response.json({ ok: false, error: "Wrong reseller ID or PIN" });
    const log = ((await get("rlog")) || []).filter(x => x.rid === rid).slice(0, 50);
    const subs = [];
    if (r.super) for (const sid of r.subs || []) { const x = await get("rs:" + sid); if (x) subs.push({ rid: sid, stock: x.stock, sent: x.sent || 0, got: x.got || 0, frozen: !!x.frozen }); }
    return Response.json({ ok: true, rid, stock: r.stock, sent: r.sent || 0, frozen: !!r.frozen, vst: r.vst || {}, log, super: !!r.super, parent: r.parent || "", subs });
  }
  // a host saves where the weekly salary goes (JazzCash / Easypaisa / bank / USDT); the owner sees it in Control
  if (url.pathname === "/ban/payout") {
    const id = String(b.id || "").slice(0, 20);
    if (!id) return Response.json({ ok: false, error: "No ID" });
    const all = (await get("payouts")) || {};
    all[id] = { name: String(b.name || "").slice(0, 40), method: String(b.method || "").slice(0, 20),
      account: String(b.account || "").slice(0, 60), holder: String(b.holder || "").slice(0, 40), at: Date.now() };
    await put("payouts", all);
    return Response.json({ ok: true });
  }
  // a user asks to become a host; the owner sees the list in the Owner Panel
  if (url.pathname === "/ban/hostapply") {
    const id = String(b.id || "").slice(0, 20);
    if (!id) return Response.json({ ok: false });
    const all = (await get("hostreq")) || [];
    const row = { id, name: String(b.name || "").slice(0, 40), note: String(b.note || "").slice(0, 200), at: Date.now() };
    await put("hostreq", [row, ...all.filter(r => r.id !== id)].slice(0, 300));
    return Response.json({ ok: true });
  }
  // room kicks with a time (1 day ... permanent); set by whoever may kick in the app, checked on joining
  if (url.pathname === "/ban/rkick") {
    const room = String(b.room || "").slice(0, 60), uid = String(b.uid || "").slice(0, 80);
    if (!room || !uid) return Response.json({ ok: false });
    if (b.remove) { await env.KV.delete(K("rk:" + room + ":" + uid)); return Response.json({ ok: true }); }
    const until = +b.until || 0;                       // 0 = permanent
    await put("rk:" + room + ":" + uid, { until, by: String(b.by || "").slice(0, 40), at: Date.now() });
    return Response.json({ ok: true });
  }
  if (url.pathname === "/ban/rcheck") {
    const k = await get("rk:" + String(b.room || "") + ":" + String(b.uid || ""));
    const now = Date.now();
    const out = !!k && (k.until === 0 || k.until > now);
    return Response.json({ kicked: out, until: k ? k.until : null, by: k ? k.by : "" });
  }
  if (!env.ADMIN_PASS || b.pass !== env.ADMIN_PASS) return Response.json({ ok: false, error: "Wrong owner password" }, { status: 403 });
  if (url.pathname === "/ban/set") {
    const on = b.on !== false;
    const devs = [];
    if (b.dev) devs.push(String(b.dev));
    if (b.id) {
      if (on) await env.KV.put(K("banid:" + b.id), "1"); else await env.KV.delete(K("banid:" + b.id));
      if (b.devices) devs.push(...((await get("id:" + b.id)) || []));
    }
    for (const d of devs) { if (on) await env.KV.put(K("bandev:" + d), "1"); else await env.KV.delete(K("bandev:" + d)); }
    return Response.json({ ok: true, devices: devs.length });
  }
  if (url.pathname === "/ban/allow") {      // owner: how many IDs this phone may have (0 = no limit)
    const dev = String(b.dev || "").slice(0, 80);
    if (!dev) return Response.json({ ok: false, error: "No phone" });
    const d = (await get("dev:" + dev)) || { ids: [] };
    d.allow = Math.max(0, Math.floor(+b.n || 0));
    await put("dev:" + dev, d);
    return Response.json({ ok: true, allow: d.allow });
  }
  if (url.pathname === "/ban/role") {       // owner gives a staff power to an ID ("" = remove)
    const id = String(b.id || ""), role = String(b.role || "").slice(0, 20);
    if (!id) return Response.json({ ok: false, error: "No ID" });
    // b.roles = the full list (ticks on the card); b.role adds one power to the ones already there; "" removes all
    const list = await saveRoles(id, Array.isArray(b.roles) ? b.roles : (role ? [...(await rolesFor(id)), role] : []));
    const all = (await get("staff")) || {};
    if (list.length) all[id] = list.join(", "); else delete all[id];
    await put("staff", all);
    if (!list.length) { const par = (await get("staffby")) || {}; if (par[id]) { delete par[id]; await put("staffby", par); } }
    return Response.json({ ok: true, roles: list });
  }
  if (url.pathname === "/ban/delreqs") return Response.json({ ok: true, list: (await get("delreq")) || [] });
  if (url.pathname === "/ban/payouts") {    // owner: every host's salary account
    return Response.json({ ok: true, payouts: (await get("payouts")) || {} });
  }
  if (url.pathname === "/ban/hostlist") {
    if (b.done) { const all = (await get("hostreq")) || []; await put("hostreq", all.filter(r => r.id !== String(b.done))); }
    return Response.json({ ok: true, list: (await get("hostreq")) || [] });
  }
  if (url.pathname === "/ban/gold") {       // owner sends gold to an ID; the app picks it up on its next check
    const id = String(b.id || ""), n = Math.max(-1e9, Math.min(1e9, Math.floor(+b.gold || 0)));
    if (!id || !n) return Response.json({ ok: false, error: "ID and gold needed" });
    const cur = +((await env.KV.get(K("gold:" + id))) || 0);
    await env.KV.put(K("gold:" + id), String(cur + n));
    const log = (await get("goldlog")) || [];
    await put("goldlog", [{ id, n, at: Date.now() }, ...log].slice(0, 300));
    return Response.json({ ok: true, pending: cur + n });
  }
  if (url.pathname === "/ban/setconfig") {   // owner changes app settings (merged)
    const cur = (await get("config")) || {};
    const next = Object.assign(cur, b.config || {});
    await put("config", next);
    return Response.json({ ok: true, config: { ...next, lentApprove: true } });
  }
  // resellers: owner gives stock (or takes it back with a minus), sets PIN, freezes
  if (url.pathname === "/ban/rstock") {
    const rid = String(b.rid || ""); if (!rid) return Response.json({ ok: false, error: "No reseller ID" });
    const r = (await get("rs:" + rid)) || { stock: 0, sent: 0, pin: "", frozen: false, given: 0 };
    if (b.pin) r.pin = String(b.pin).slice(0, 12);
    if (typeof b.frozen === "boolean") r.frozen = b.frozen;
    if (typeof b.super === "boolean") r.super = b.super;   // super reseller: can pass stock to resellers under them
    const add = Math.floor(+b.add || 0);
    if (add) { r.stock = Math.max(0, r.stock + add); r.given = (r.given || 0) + add; }
    await put("rs:" + rid, r);
    const all = (await get("rlist")) || [];
    if (!all.includes(rid)) await put("rlist", [rid, ...all]);
    const olog = (await get("olog")) || [];
    if (add || typeof b.frozen === "boolean") await put("olog", [{ rid, add, frozen: b.frozen, at: Date.now() }, ...olog].slice(0, 500));
    return Response.json({ ok: true, reseller: r });
  }
  // owner gives a reseller VIP / SVIP stock (how many of each level they can hand out; minus = take back)
  if (url.pathname === "/ban/rvstock") {
    const rid = String(b.rid || ""); if (!rid) return Response.json({ ok: false, error: "No reseller ID" });
    const kind = b.kind === "svip" ? "svip" : "vip", lv = Math.max(1, Math.min(8, +b.lv || 0)), add = Math.floor(+b.add || 0);
    const r = (await get("rs:" + rid)) || { stock: 0, sent: 0, pin: "", frozen: false, given: 0 };
    if (b.pin) r.pin = String(b.pin).slice(0, 12);
    r.vst = r.vst || {};
    r.vst[kind + lv] = Math.max(0, (r.vst[kind + lv] || 0) + add);
    await put("rs:" + rid, r);
    const all = (await get("rlist")) || [];
    if (!all.includes(rid)) await put("rlist", [rid, ...all]);
    return Response.json({ ok: true, vst: r.vst, hasPin: !!r.pin });
  }
  // owner looks at a reseller's PIN (the eye in the app); only reads, and only behind the owner password above
  if (url.pathname === "/ban/rpin") {
    const r = await get("rs:" + String(b.rid || ""));
    return Response.json(r ? { ok: true, pin: r.pin || "" } : { ok: false, error: "No such reseller" });
  }
  if (url.pathname === "/ban/rall") {      // all resellers + full send log + gold log
    const out = [];
    for (const rid of (await get("rlist")) || []) { const r = await get("rs:" + rid); if (r) out.push({ rid, stock: r.stock, sent: r.sent || 0, given: r.given || 0, frozen: !!r.frozen, hasPin: !!r.pin, super: !!r.super, parent: r.parent || "", passed: r.passed || 0, got: r.got || 0, subs: (r.subs || []).length, vst: r.vst || {} }); }
    return Response.json({ ok: true, resellers: out, log: ((await get("rlog")) || []).slice(0, 300), goldlog: ((await get("goldlog")) || []).slice(0, 200), olog: ((await get("olog")) || []).slice(0, 500) });
  }
  // salaries: owner writes what each staff member / host should get and marks it paid
  if (url.pathname === "/ban/salary") {
    const all = (await get("salary")) || [];
    if (b.del) { await put("salary", all.filter(x => x.k !== b.del)); return Response.json({ ok: true }); }
    if (b.paid) { for (const x of all) if (x.k === b.paid) { x.paid = true; x.paidAt = Date.now(); } await put("salary", all); return Response.json({ ok: true }); }
    if (b.id) {
      all.unshift({ k: String(Date.now()), id: String(b.id), usd: +b.usd || 0, gold: Math.floor(+b.gold || 0), note: String(b.note || "").slice(0, 120), at: Date.now(), paid: false });
      await put("salary", all.slice(0, 1000));
    }
    return Response.json({ ok: true, list: all });
  }
  if (url.pathname === "/ban/pinfo") {
    const list = {}, pre = K("pi:"); let cursor;
    do {
      const r = await env.KV.list({ prefix: pre, cursor });
      for (const k of r.keys) list[k.name.slice(pre.length)] = k.metadata || {};
      cursor = r.list_complete ? null : r.cursor;
    } while (cursor);
    return Response.json({ ok: true, list });
  }
  if (url.pathname === "/ban/pimport") {
    const saved = [];
    for (const x of (Array.isArray(b.rows) ? b.rows : []).slice(0, 25)) {
      const uid = String(x.id || "").slice(0, 40);
      if (!uid) continue;
      try { await piSave(uid, x); saved.push(uid); } catch (e) { break; }   // daily write limit reached: the rest next time
    }
    return Response.json({ ok: true, saved });
  }
  // owner: luck of a wheel game, one of three fixed settings, for every player alike
  if (url.pathname === "/ban/luck") {
    const all = (await env.KV.get("game:luck", { type: "json" })) || {};
    const g = String(b.g || ""), G = ["bf", "lc", "sr", "gk", "lk", "dt", "s7", "gs", "o7", "wc", "ol", "ft", "lg", "mj", "fr"];
    if (g) {
      const a = b.a === undefined ? null : +b.a, w = b.w === undefined ? null : Math.round(+b.w);
      if ((g !== "all" && !G.includes(g)) || (a === null && w === null) || (a !== null && ![1.05, 1, 0.96].includes(a)) || (w !== null && !(w >= 10 && w <= 100))) return Response.json({ ok: false, error: "Not possible" });
      const from = Math.floor(Date.now() / 45000) + 4; // about 3 minutes later: by then every server knows it
      for (const k of g === "all" ? G : [g]) {
        const l = all[k] || [], was = l[l.length - 1] || {};
        all[k] = [...l.filter(e => e.from < from), { from, a: a ?? was.a ?? 1, w: w ?? was.w ?? 100 }].slice(-60);
      }
      await env.KV.put("game:luck", JSON.stringify(all));
    }
    const luck = {}, wins = {};
    for (const k in all) { const e = all[k][all[k].length - 1] || {}; luck[k] = e.a ?? 1; wins[k] = e.w ?? 100; }
    return Response.json({ ok: true, luck, wins });
  }
  if (url.pathname === "/ban/phones") {
    const out = {};
    await Promise.all((Array.isArray(b.ids) ? b.ids : []).slice(0, 40).map(async (i) => { const v = await env.KV.get(K("ph:" + String(i).slice(0, 40))); if (v) out[i] = v; }));
    return Response.json({ ok: true, phones: out });
  }
  if (url.pathname === "/ban/staff") return Response.json({ ok: true, staff: (await get("staff")) || {} });
  // owner: who gave which power to whom (staff team chain), newest first
  if (url.pathname === "/ban/teamlog") return Response.json({ ok: true, log: (await get("teamlog")) || [], by: (await get("staffby")) || {} });
  if (url.pathname === "/ban/vip") {        // owner gives VIP / SVIP to an ID for some days (0 = remove)
    const id = String(b.id || "");
    if (!id) return Response.json({ ok: false, error: "No ID" });
    const vip = Math.max(0, Math.min(8, +b.vip || 0)), svip = Math.max(0, Math.min(8, +b.svip || 0));
    const days = Math.max(1, Math.min(3650, +b.days || 30));
    if (!vip && !svip) { await env.KV.delete(K("vip:" + id)); return Response.json({ ok: true, removed: true }); }
    const until = Math.floor(Date.now() / 1000) + days * 86400;
    await put("vip:" + id, { vip, svip, until, at: Date.now() });
    return Response.json({ ok: true, until });
  }
  if (url.pathname === "/ban/list") {
    const list = b.id ? ((await get("id:" + b.id)) || []) : ((await get("recent")) || []).slice(0, 60);
    const out = [];
    for (const dev of list) {
      const d = (await get("dev:" + dev)) || {};
      out.push({ dev, ids: d.ids || [], name: d.name || "", model: d.model || "", last: d.last || 0, allow: d.allow ?? null,
                 blocked: !!(await env.KV.get(K("bandev:" + dev))) });
    }
    const idBlocked = b.id ? !!(await env.KV.get(K("banid:" + b.id))) : false;
    return Response.json({ ok: true, devices: out, idBlocked });
  }
  return new Response("not found", { status: 404 });
}


async function healthRoute(env) {
  const out = [];
  const ago = (t) => { const m = Math.floor((Date.now() - Date.parse(t || 0)) / 60000); return m < 60 ? m + " min pehle" : m < 1440 ? Math.floor(m / 60) + " ghante pehle" : Math.floor(m / 1440) + " din pehle"; };
  const tok = env.SECOND_TOKEN || env.GH_TOKEN;
  try {
    const r = await gh(env, "/repos/" + SECOND_REPO + "/releases?per_page=40", null, tok);
    const rels = r.ok ? await r.json() : [];
    const pick = (f) => rels.find(f);
    const sec = newestRel(rels, "build-");
    const meh = pick(x => (x.tag_name || "").startsWith("mehfil-"));
    const ctl = newestRel(rels, "control-");
    out.push("Second ka naya build: " + (sec ? sec.tag_name + " (" + ago(sec.published_at) + ")" : "nahi mila"));
    out.push("Mehfil ka naya build: " + (meh ? meh.tag_name + " (" + ago(meh.published_at) + ")" : "nahi mila"));
    out.push("Control ka naya build: " + (ctl ? ctl.tag_name + " (" + ago(ctl.published_at) + ")" : "nahi mila"));
  } catch (e) { out.push("GitHub se builds ka pata nahi chala: " + e.message); }
  try {
    const r = await gh(env, "/repos/" + SECOND_REPO + "/actions/runs?per_page=3", null, tok);
    if (r.ok) {
      const j = await r.json();
      const runs = (j.workflow_runs || []).map(x => (x.name || "build") + ": " + (x.conclusion || x.status));
      out.push("Aakhri builds ka haal: " + runs.join(", "));
      if ((j.workflow_runs || []).some(x => x.conclusion === "startup_failure"))
        out.push("MASLA: GitHub builds shuru hi nahi ho rahe - GitHub Billing mein payment ya Actions budget check karo.");
    }
  } catch (e) {}
  if (env.KV) {
    try { await env.KV.put("health:ping", String(Date.now())); out.push("Coins/ban server (KV): theek, likh pa raha hai."); }
    catch (e) { out.push("MASLA: Coins/ban server likh nahi pa raha (" + e.message + ") - Cloudflare free plan ki roz ki had shayad poori, raat 7 baje (Toronto) reset."); }
    try {
      const cfg = JSON.parse((await env.KV.get("ban:second:config")) || "{}");
      out.push("Update jo aapne sab ko bheja: Second " + (cfg.updateSecond || 0) + ", Mehfil " + (cfg.updateMehfil || 0) + (cfg.maintenance ? " | MAINTENANCE ON" : ""));
    } catch (e) {}
  }
  for (const [n, u] of [["Awaaz server", "https://voicechat.hness028.workers.dev/"], ["AI server", "https://second-ai.hness028.workers.dev/"]]) {
    try { const t0 = Date.now(); const r = await fetch(u); out.push(n + ": " + (r.status < 500 ? "chal raha" : "MASLA HTTP " + r.status) + " (" + (Date.now() - t0) + "ms)"); }
    catch (e) { out.push(n + ": MASLA - " + e.message); }
  }
  return new Response(out.join("\n"), { headers: { "content-type": "text/plain; charset=utf-8", "cache-control": "no-store" } });
}

export default {
  async fetch(req, env) {
    const url = new URL(req.url);
    try {
      if (env.KV) { const sr = await siteRoutes(req, env, url); if (sr) return sr; }
      if (url.pathname === "/panel") return new Response(PANEL, { headers: { "content-type": "text/html; charset=utf-8" } });
      if (url.pathname === "/panel/api" && req.method === "POST") { try { return await panelApi(req, env); }
        catch (e) { return Response.json({ cfg: {}, users: [], error: "server: " + e.message }); } }
      if (url.pathname === "/perm") {
        const q = url.searchParams;
        const p = await permFor(env, q.get("id") || "", { name: q.get("name") || "", phone: q.get("phone") || "",
                                                          version: q.get("v") || "" });
        return Response.json(p, { headers: { "cache-control": "no-store" } });
      }
      if (url.pathname === "/owner") {          // owner check for the app's hidden owner mode
        const p = url.searchParams.get("pass") || "";
        const ok = !!env.ADMIN_PASS && p === env.ADMIN_PASS;
        return new Response(ok ? "ok" : "no", { status: ok ? 200 : 403 });
      }
      if (url.pathname === "/key") {
        const id = url.searchParams.get("id") || "";
        const block = (env.BLOCK || "").split(",").map(s => s.trim()).filter(Boolean);
        if (env.KEY_OFF || !env.GEMINI_KEY || (id && block.includes(id)))
          return new Response("", { status: 403 });
        return new Response(env.GEMINI_KEY, { headers: { "cache-control": "no-store" } });
      }
      if (url.pathname.startsWith("/agent/") && req.method === "POST") {   // ShutUp's owner agent (owner password only)
        try { return await agentRoutes(req, env, url); }
        catch (e) { return Response.json({ ok: false, error: String(e && e.message || e) }); }
      }
      if (url.pathname.startsWith("/ban/") && req.method === "POST") {
        if (!env.KV) return Response.json({ blocked: false, error: "KV missing" });
        // a failed write (e.g. Cloudflare's free daily KV write limit) comes back as a readable message
        try { return await banRoutes(req, env, url); }
        catch (e) {
          const m = String(e && e.message || e);
          const lim = /limit|quota|exceeded/i.test(m);
          return Response.json({ ok: false, blocked: false, error: lim
            ? "Server daily write limit reached (Cloudflare free plan) - resets at 00:00 UTC, or upgrade Workers Paid ($5/month)"
            : "Server error: " + m });
        }
      }
      if (url.pathname.startsWith("/vibe/login")) {
        try { const vl = await vibeLogin(req, env, url); if (vl) return vl; }
        catch (e) { return Response.json({ ok: false, error: "login server: " + e.message }); }
      }
      if (url.pathname === "/vibe" || url.pathname === "/vibe/") {        // VIBE WORLD: short download page
        return new Response(`<!doctype html><html><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>VIBE WORLD</title><style>body{margin:0;font-family:system-ui;background:radial-gradient(circle at top,#7b3cff,#120824);color:#fff;
min-height:100vh;display:flex;align-items:center;justify-content:center;text-align:center}.c{padding:28px;max-width:360px}
h1{font-size:34px;margin:0 0 6px;background:linear-gradient(90deg,#ff4fa3,#ffd45e);-webkit-background-clip:text;color:transparent}
a.b{display:block;margin:18px 0 8px;padding:16px;border-radius:30px;background:linear-gradient(90deg,#ff4fa3,#7b3cff);color:#fff;
font-weight:800;font-size:18px;text-decoration:none}p{color:#ccc;font-size:14px}</style></head>
<body><div class="c"><h1>VIBE WORLD</h1><p>Voice rooms, gifts and games</p><a class="b" href="/vibe/apk">Download VIBE WORLD</a>
<p>After download: open the file and tap Install. If asked, allow "Install unknown apps" for your browser.</p></div></body></html>`,
          { headers: { "content-type": "text/html; charset=utf-8" } });
      }
      if (url.pathname === "/vibe/apk")       // always the newest VIBE WORLD build (public repo)
        return Response.redirect("https://github.com/hness028-blip/Voice-chat-app/releases/latest/download/VoiceChat.apk", 302);
      // plain-words status of Second / Mehfil / Control for the ShutUp assistant (and anyone checking)
      if (url.pathname === "/health") return await healthRoute(env);
      if (url.pathname === "/second" || url.pathname.startsWith("/second/")) return await secondRoutes(env, url);
      if (url.pathname === "/mehfil" || url.pathname.startsWith("/mehfil/")) return await mehfilRoutes(env, url);
      if (url.pathname === "/control" || url.pathname.startsWith("/control/")) return await controlRoutes(env, url);
      if (!env.GH_TOKEN) return new Response("GH_TOKEN secret missing", { status: 500 });
      // ShutUp builds now come from the Second-app repo (tag shutup-N); the old Affi repo is the fallback
      let rel = null, relRepo = REPO, relTok = null;
      try {
        const st = env.SECOND_TOKEN || env.GH_TOKEN;
        const rs = await gh(env, "/repos/" + SECOND_REPO + "/releases?per_page=60", null, st);
        if (rs.ok) { const n = newestRel(await rs.json(), "shutup-"); if (n) { rel = n; relRepo = SECOND_REPO; relTok = st; } }
      } catch (e) {}
      if (!rel) rel = await latest(env);
      const build = (rel.tag_name || "").replace(/\D/g, "") || "0";
      if (url.pathname === "/version") {
        const uid = url.searchParams.get("uid") || "";
        const hold = (env.HOLD || "").split(",").map(s => s.trim()).filter(Boolean);
        if (uid && hold.includes(uid)) return new Response("0");
        return new Response(build, { headers: { "cache-control": "no-store" } });
      }
      if (url.pathname === "/apk" || url.pathname === "/" + APK_NAME) {
        const r = await asset(env, rel, APK_NAME, relRepo === REPO ? undefined : relRepo, relTok || undefined);
        return new Response(r.body, {
          headers: {
            "content-type": "application/vnd.android.package-archive",
            "content-disposition": 'attachment; filename="ShutUp-build-' + build + '.apk"',
            "cache-control": "no-store",
          },
        });
      }
      const date = (rel.published_at || "").slice(0, 10);
      return new Response(page(build, date), { headers: { "content-type": "text/html; charset=utf-8" } });
    } catch (e) {
      return new Response("Download server error: " + e.message, { status: 502 });
    }
  },
};
