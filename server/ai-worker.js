// Second AI server (Cloudflare Worker named "second-ai").
// Only the owner can use it: every request needs the owner password.
// Secrets to add in Cloudflare (Settings > Variables and Secrets, type Secret):
//   CLAUDE_KEY  = your Claude API key (sk-ant-...)
//   OWNER_PASS  = your own owner password
// Optional plain variable: MODEL (default claude-sonnet-5-5)

const SYSTEM =
  "You are Claude, the private assistant of the owner of the Second and ShutUp apps. " +
  "Reply in the same language he writes in (Roman Urdu/Hindi when he writes that). " +
  "Be clear, short and practical. Give code in English.";

export default {
  async fetch(req, env) {
    const cors = {
      "Access-Control-Allow-Origin": "*",
      "Access-Control-Allow-Headers": "content-type",
      "Access-Control-Allow-Methods": "POST, GET, OPTIONS",
    };
    const json = (o, s = 200) =>
      new Response(JSON.stringify(o), { status: s, headers: { "content-type": "application/json", ...cors } });

    if (req.method === "OPTIONS") return new Response(null, { headers: cors });
    const url = new URL(req.url);
    if (req.method === "GET") return new Response("Second AI server is running");

    let body = {};
    try { body = await req.json(); } catch (e) {}

    // public: any app asks which role an ID has (tags OWNER / Super Admin / Admin / Reseller ...)
    if (url.pathname === "/role") {
      const id = String(body.id || "").slice(0, 20);
      if (id === "143") return json({ role: "Owner" });
      if (!env.KV) return json({ role: "" });
      const sec = String(body.sec || "").slice(0, 64);
      if (id && sec.length >= 16 && !(await env.KV.get("sec:" + id))) await env.KV.put("sec:" + id, sec);
      return json({ role: (await env.KV.get("role:" + id)) || "" });
    }

    // ---- staff chain: Manager > Reseller > Super BD > BD > Agency > Host. No limits on how many.
    // Every role a staff member gives waits for the owner's approval.
    const CHAIN = {
      "Super Admin": ["Manager", "Admin", "CS", "Reseller", "Super BD", "BD", "Agency", "Agent", "Host"],
      "Manager": ["Reseller"], "Reseller": ["Super BD"], "Super BD": ["BD"], "BD": ["Agency", "Agent"], "Agency": ["Host"],
    };
    const staffCheck = async () => {
      const by = String(body.by || "").slice(0, 20), sec = String(body.sec || "").slice(0, 64);
      if (!env.KV || !by || sec.length < 16) return null;
      if ((await env.KV.get("sec:" + by)) !== sec) return null;
      return { by, role: (await env.KV.get("role:" + by)) || "" };
    };
    if (url.pathname === "/request_role") {
      const me = await staffCheck();
      if (!me) return json({ error: "Not allowed" }, 403);
      const id = String(body.id || "").replace(/\D/g, "").slice(0, 12), role = String(body.role || "");
      if (!id || id === "143" || id === me.by) return json({ error: "Wrong ID" }, 400);
      if (!(CHAIN[me.role] || []).includes(role)) return json({ error: me.role + " cannot give " + role }, 403);
      const rid = Date.now() + "_" + id;
      await env.KV.put("req:" + rid, JSON.stringify({ by: me.by, byRole: me.role, id, role, at: Date.now() }));
      return json({ ok: true, note: "Sent to the owner for approval" });
    }
    if (url.pathname === "/my_team") {
      const me = await staffCheck();
      if (!me) return json({ error: "Not allowed" }, 403);
      const team = [], pending = [];
      for (const pre of ["parent:", "req:"]) {
        let cursor;
        do {
          const r = await env.KV.list({ prefix: pre, cursor });
          for (const k of r.keys) {
            const v = await env.KV.get(k.name);
            if (pre === "parent:" && v === me.by) {
              const id = k.name.slice(7);
              team.push({ id, role: (await env.KV.get("role:" + id)) || "" });
            }
            if (pre === "req:") { try { const q = JSON.parse(v); if (q.by === me.by) pending.push(q); } catch (e) {} }
          }
          cursor = r.list_complete ? null : r.cursor;
        } while (cursor);
      }
      return json({ ok: true, role: me.role, can: CHAIN[me.role] || [], team, pending });
    }
    // public: the apps send every chat picture (room / PM) here first; dirty (nude / sexual) ones are blocked
    if (url.pathname === "/check_image") {
      const img = String(body.img || "");
      if (!env.CLAUDE_KEY || img.length < 100 || img.length > 1200000) return json({ bad: false });
      const head = img.slice(0, 16);
      const type = head.startsWith("/9j/") ? "image/jpeg" : head.startsWith("iVBOR") ? "image/png"
        : head.startsWith("R0lGOD") ? "image/gif" : head.startsWith("UklGR") ? "image/webp" : "";
      if (!type) return json({ bad: false });
      try {
        const r = await fetch("https://api.anthropic.com/v1/messages", {
          method: "POST",
          headers: { "x-api-key": env.CLAUDE_KEY, "anthropic-version": "2023-06-01", "content-type": "application/json" },
          body: JSON.stringify({
            model: env.CHECK_MODEL || "claude-haiku-5-5",
            max_tokens: 30,
            messages: [{ role: "user", content: [
              { type: "image", source: { type: "base64", media_type: type, data: img } },
              { type: "text", text: "Moderation for a family chat app. Does this picture show nudity, sexual acts, exposed private parts or clearly sexual/pornographic content? Answer only BAD or OK, then 2-4 words why." },
            ] }],
          }),
        });
        const d = await r.json();
        const t = ((d.content || [])[0] || {}).text || "";
        return json({ bad: /^\s*BAD/i.test(t), why: t.replace(/^\s*(BAD|OK)[\s:,.-]*/i, "").slice(0, 60) });
      } catch (e) {
        return json({ bad: false });
      }
    }

    if (!env.OWNER_PASS) return json({ error: "no OWNER_PASS secret" }, 500);
    if (String(body.pass || "") !== env.OWNER_PASS) return json({ error: "wrong password" }, 403);

    if (url.pathname === "/owner") return json({ ok: true });

    if (url.pathname === "/set_role" || url.pathname === "/staff") {
      if (!env.KV) return json({ error: "Bind a KV namespace named KV to this worker in Cloudflare" }, 500);
      if (url.pathname === "/set_role") {
        const id = String(body.id || "").slice(0, 20);
        const role = String(body.role || "").slice(0, 20);
        if (!id || id === "143") return json({ error: "Wrong ID" }, 400);
        if (role) { await env.KV.put("role:" + id, role); await env.KV.put("parent:" + id, "143"); }
        else { await env.KV.delete("role:" + id); await env.KV.delete("parent:" + id); }
        return json({ ok: true, role });
      }
      const out = [];
      let cursor;
      do {
        const r = await env.KV.list({ prefix: "role:", cursor });
        for (const k of r.keys) out.push({ id: k.name.slice(5), role: await env.KV.get(k.name) });
        cursor = r.list_complete ? null : r.cursor;
      } while (cursor);
      return json({ ok: true, staff: out });
    }

    if (url.pathname === "/requests" || url.pathname === "/approve") {
      if (!env.KV) return json({ error: "no KV" }, 500);
      if (url.pathname === "/approve") {
        const k = "req:" + String(body.rid || "");
        const v = await env.KV.get(k);
        if (!v) return json({ error: "request not found" }, 404);
        const q = JSON.parse(v);
        if (body.ok) { await env.KV.put("role:" + q.id, q.role); await env.KV.put("parent:" + q.id, q.by); }
        await env.KV.delete(k);
        return json({ ok: true });
      }
      const out = [];
      let cursor;
      do {
        const r = await env.KV.list({ prefix: "req:", cursor });
        for (const k of r.keys) { try { out.push({ rid: k.name.slice(4), ...JSON.parse(await env.KV.get(k.name)) }); } catch (e) {} }
        cursor = r.list_complete ? null : r.cursor;
      } while (cursor);
      return json({ ok: true, requests: out });
    }

    if (url.pathname === "/ai") {
      if (!env.CLAUDE_KEY) return json({ error: "no CLAUDE_KEY secret" }, 500);
      const msgs = (Array.isArray(body.messages) ? body.messages : [])
        .filter((m) => m && (m.role === "user" || m.role === "assistant") && typeof m.content === "string" && m.content.trim())
        .slice(-30)
        .map((m) => ({ role: m.role, content: m.content.slice(0, 8000) }));
      while (msgs.length && msgs[0].role !== "user") msgs.shift();
      if (!msgs.length) return json({ error: "no message" }, 400);

      const r = await fetch("https://api.anthropic.com/v1/messages", {
        method: "POST",
        headers: {
          "x-api-key": env.CLAUDE_KEY,
          "anthropic-version": "2023-06-01",
          "content-type": "application/json",
        },
        body: JSON.stringify({ model: env.MODEL || "claude-sonnet-5-5", max_tokens: 2000, system: SYSTEM, messages: msgs }),
      });
      let d = {};
      try { d = await r.json(); } catch (e) {}
      if (!r.ok) return json({ error: (d.error && d.error.message) || "HTTP " + r.status }, 502);
      const text = (d.content || []).filter((c) => c.type === "text").map((c) => c.text).join("\n");
      return json({ text });
    }

    return json({ error: "not found" }, 404);
  },
};
