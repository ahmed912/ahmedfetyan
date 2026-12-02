// ICP Radar: Ahmed's Telegram assistant and LinkedIn tracker.
// Runs as a Supabase Edge Function in the separate "icp-radar" project (never the app project).
//
// Routes (all on this one function, verify_jwt off, protected by checks below):
//   POST /radar                      Telegram webhook (header X-Telegram-Bot-Api-Secret-Token must match)
//   POST /radar?task=scan&b=0&key=   LinkedIn post scan, one batch per call, chains itself
//   POST /radar?task=news&key=       Google News triggers
//   POST /radar?task=notify&key=     A phone notification (MacroDroid) to turn into an instant alert
//   GET  /radar?task=setup&key=      Points the Telegram webhook at this function
//
// Secrets set in the Supabase dashboard: TELEGRAM_BOT_TOKEN, TELEGRAM_CHAT_ID, GEMINI_API_KEY.
// The shared key lives in the settings table (k = 'radar_key').

import { createClient } from "npm:@supabase/supabase-js@2.45.4";

const db = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!);
const TG = () => `https://api.telegram.org/bot${Deno.env.get("TELEGRAM_BOT_TOKEN")}`;
const CHAT = () => String(Deno.env.get("TELEGRAM_CHAT_ID") ?? "");
const SELF = `${Deno.env.get("SUPABASE_URL")}/functions/v1/radar`;
const MODELS = (Deno.env.get("GEMINI_MODELS") ?? "gemini-2.5-flash,gemini-2.5-flash-lite,gemini-flash-latest").split(",");
const BATCH = 6;

const VOICE = `Ahmed Fetyan is a senior presentation designer and pitch deck specialist (1,900+ hours on high-stakes decks, clients raised $51M+, ex-doctor), based in Egypt, serving Gulf founders, executives, speakers and creative studios.
Comment rules: 2 to 3 short sentences, plain words, no em dashes, no emojis, no hashtags, no praise openers like "Great post". Add one specific insight or question about storytelling, clarity, or how this lands in a deck, with investors, boards or audiences. Never pitch his services. Match the post's language (Arabic or English).`;

// ---------- small helpers ----------
async function setting(k: string) {
  const { data } = await db.from("settings").select("v").eq("k", k).maybeSingle();
  return data?.v ?? null;
}
async function setSetting(k: string, v: string) {
  await db.from("settings").upsert({ k, v });
}
async function send(text: string) {
  for (let i = 0; i < text.length; i += 3900) {
    await fetch(`${TG()}/sendMessage`, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ chat_id: CHAT(), text: text.slice(i, i + 3900), disable_web_page_preview: false }),
    });
  }
}
async function typing() {
  await fetch(`${TG()}/sendChatAction`, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({ chat_id: CHAT(), action: "typing" }),
  }).catch(() => {});
}
const norm = (u: string) => (u || "").split("?")[0].replace(/\/+$/, "").toLowerCase();
const slugOf = (u: string) => norm(u).split("/in/").pop() ?? "";

async function gemini(body: unknown): Promise<any> {
  let last = "";
  for (const m of MODELS) {
    for (let attempt = 0; attempt < 2; attempt++) {
      const r = await fetch(
        `https://generativelanguage.googleapis.com/v1beta/models/${m}:generateContent?key=${Deno.env.get("GEMINI_API_KEY")}`,
        { method: "POST", headers: { "Content-Type": "application/json" }, body: JSON.stringify(body) },
      );
      if (r.ok) return await r.json();
      const err = (await r.json().catch(() => ({}))).error ?? {};
      last = `${m}: HTTP ${r.status} ${err.status ?? ""} ${err.message ?? ""}`.slice(0, 300);
      if (r.status === 429 && attempt === 0) { await new Promise((s) => setTimeout(s, 20000)); continue; }
      if (String(err.message ?? "").includes("API key")) throw new Error(last);
      break; // try the next model
    }
  }
  throw new Error(last);
}
const textOf = (res: any) => (res?.candidates?.[0]?.content?.parts ?? []).map((p: any) => p.text ?? "").join("");
function jsonList(t: string): any[] {
  const i = t.indexOf("["), j = t.lastIndexOf("]");
  try { return i >= 0 ? JSON.parse(t.slice(i, j + 1)) : []; } catch { return []; }
}
async function isNew(key: string) {
  const { error } = await db.from("seen").insert({ key });
  return !error; // duplicate key = already seen
}

// ---------- LinkedIn post scan (one batch per call, then chains) ----------
async function scanBatch(b: number, key: string) {
  const { data: people } = await db.from("watchlist").select("*").eq("active", true).order("id");
  const all = people ?? [];
  const batch = all.slice(b * BATCH, b * BATCH + BATCH);
  if (!batch.length) {
    const found = Number(await setting("scan_found") ?? 0);
    if (await setting("scan_announce") === "1") await send(found ? `Scan finished: ${found} new post(s) above.` : "Scan finished: no new posts found this time.");
    await setSetting("scan_announce", "0");
    return;
  }
  if (b === 0) await setSetting("scan_found", "0");
  const lines = batch.map((p: any) => `- ${p.name}, ${p.role}, LinkedIn username: ${slugOf(p.profile_url)}`).join("\n");
  const prompt = `Use Google Search to find LinkedIn posts published in the last 3 days by each person below. Search for example: site:linkedin.com/posts <username>. Their post URLs start with linkedin.com/posts/<username>_ .
${lines}

Reply with ONLY a JSON array, one object per post found: {"username": "...", "url": "...", "date": "...", "summary": "one sentence", "comment": "..."}. Only include URLs you actually saw in search results. Never invent a URL. If nothing is found, reply [].

For "comment", write a LinkedIn comment Ahmed could post. ${VOICE}`;
  try {
    const res = await gemini({ contents: [{ parts: [{ text: prompt }] }], tools: [{ google_search: {} }] });
    let found = 0;
    for (const it of jsonList(textOf(res))) {
      const user = String(it.username ?? "").toLowerCase();
      const link = norm(String(it.url ?? ""));
      const p = batch.find((x: any) => slugOf(x.profile_url) === user);
      if (!p || !link.includes(`linkedin.com/posts/${user}_`)) continue; // guard against made-up links
      if (!(await isNew(link))) continue;
      found++;
      await send(`[${p.persona}] ${p.name} (${p.role}) posted ${it.date ?? "recently"}\n\n${it.summary ?? ""}\n\nOpen: https://www.${link.split("www.").pop()}\n\nYour comment (edit before posting):\n${it.comment ?? ""}`);
    }
    await setSetting("scan_found", String(Number(await setting("scan_found") ?? 0) + found));
  } catch (e) {
    await send(`Tracker note: LinkedIn search failed for batch ${b + 1}. Reason: ${(e as Error).message}`);
  }
  // next batch in a fresh call, after a pause for the free rate limit
  await new Promise((s) => setTimeout(s, 13000));
  await fetch(`${SELF}?task=scan&b=${b + 1}&key=${key}`, { method: "POST" }).catch(() => {});
}

// ---------- Google News triggers ----------
const RELEVANT = /(raise[sd]?|funding|seed|series [a-c]|pre-seed|investment round|secures|backed|launch(es|ed)?|keynote|speakers?|summit|يجمع|تمويل|جولة|استثمار|يطلق|إطلاق)/i;
async function scanNews(announce: boolean) {
  const { data } = await db.from("news_queries").select("q").eq("active", true);
  let sent = 0;
  for (const { q } of data ?? []) {
    const url = "https://news.google.com/rss/search?" + new URLSearchParams({ q: `${q} when:2d`, hl: "en", gl: "AE", ceid: "AE:en" });
    const xml = await (await fetch(url)).text().catch(() => "");
    for (const m of xml.matchAll(/<item>[\s\S]*?<title>([\s\S]*?)<\/title>[\s\S]*?<link>([\s\S]*?)<\/link>/g)) {
      const title = m[1].replace(/<!\[CDATA\[|\]\]>/g, "").replace(/&amp;/g, "&").trim();
      if (!RELEVANT.test(title)) continue; // only funding, launches and speaker news, no general headlines
      if (!(await isNew("news:" + title.toLowerCase().slice(0, 120)))) continue;
      sent++;
      await send(`[Trigger] ${title}\n\nFind the founder, ask me to add them, comment on their announcement.\n${m[2].trim()}`);
    }
  }
  if (announce) await send(sent ? `News check done: ${sent} new item(s) above.` : "News check done: nothing new.");
}

// ---------- instant alert from a phone notification ----------
const POSTED = /(posted|shared|reposted|published|wrote|is live|نشر|شارك|كتب)/i;

async function notify(text: string) {
  const { data: people } = await db.from("watchlist").select("*").eq("active", true);
  const low = text.toLowerCase();
  const p = (people ?? []).find((x: any) => {
    const parts = String(x.name).toLowerCase().replace(/^dr\.?\s+/, "").split(/\s+/);
    return low.includes(parts[0]) && low.includes(parts[parts.length - 1]);
  });
  // Skip LinkedIn noise (likes, jobs, birthdays): only people on the list, or anyone who posted.
  if (!p && !POSTED.test(text)) return;
  if (!(await isNew("notif:" + low.slice(0, 160)))) return; // the same notification twice
  const res = await gemini({ contents: [{ parts: [{ text: `A LinkedIn notification: "${text}"\nWrite one LinkedIn comment Ahmed could post on that post. ${VOICE}\nReply with the comment only.` }] }] }).catch(() => null);
  await send(`[Live${p ? " | " + p.persona : ""}] ${text}\n\nYour comment (edit before posting):\n${res ? textOf(res).trim() : "(could not draft a comment)"}`);
}

// ---------- chat: Arabic or English, normal language ----------
const TOOLS = [{
  functionDeclarations: [
    { name: "run_scan", description: "Check LinkedIn posts and/or funding news now. Results arrive in the channel over the next few minutes.",
      parameters: { type: "OBJECT", properties: { mode: { type: "STRING", enum: ["posts", "news", "all"] } }, required: ["mode"] } },
    { name: "add_person", description: "Start tracking a person. Needs their LinkedIn profile URL (linkedin.com/in/...).",
      parameters: { type: "OBJECT", properties: {
        profile_url: { type: "STRING" }, name: { type: "STRING" }, role: { type: "STRING" },
        persona: { type: "STRING", enum: ["Founders", "Executives", "Speakers", "Creative directors"] } },
        required: ["profile_url", "name", "persona"] } },
    { name: "remove_person", description: "Stop tracking a person, by name or LinkedIn URL.",
      parameters: { type: "OBJECT", properties: { query: { type: "STRING" } }, required: ["query"] } },
    { name: "list_people", description: "List the tracked people, optionally for one persona.",
      parameters: { type: "OBJECT", properties: { persona: { type: "STRING" } } } },
    { name: "add_news_search", description: "Add a Google News search for funding or event triggers.",
      parameters: { type: "OBJECT", properties: { q: { type: "STRING" } }, required: ["q"] } },
    { name: "remove_news_search", description: "Remove a Google News search.",
      parameters: { type: "OBJECT", properties: { q: { type: "STRING" } }, required: ["q"] } },
    { name: "list_news_searches", description: "List the Google News searches.", parameters: { type: "OBJECT", properties: {} } },
  ],
}];

async function runTool(name: string, a: any, key: string, bg: (p: Promise<unknown>) => void) {
  if (name === "run_scan") {
    if (a.mode !== "news") { await setSetting("scan_announce", "1"); bg(fetch(`${SELF}?task=scan&b=0&key=${key}`, { method: "POST" })); }
    if (a.mode !== "posts") bg(fetch(`${SELF}?task=news&announce=1&key=${key}`, { method: "POST" }));
    return { started: a.mode, note: "Results will appear in the channel within a few minutes." };
  }
  if (name === "add_person") {
    const url = String(a.profile_url ?? "");
    if (!url.includes("linkedin.com/in/")) return { error: "Need a LinkedIn profile URL like linkedin.com/in/username" };
    const { error } = await db.from("watchlist").upsert({
      persona: a.persona, name: a.name, role: a.role ?? "", active: true,
      profile_url: url.startsWith("http") ? url : "https://" + url,
    }, { onConflict: "profile_url" });
    return error ? { error: error.message } : { added: a.name };
  }
  if (name === "remove_person") {
    const q = String(a.query ?? "").toLowerCase();
    const { data } = await db.from("watchlist").select("*").eq("active", true);
    const hits = (data ?? []).filter((p: any) => p.name.toLowerCase().includes(q) || norm(p.profile_url).includes(norm(q)));
    if (hits.length !== 1) return { error: hits.length ? `Matches ${hits.map((h: any) => h.name).join(", ")}. Which one?` : "No one matches." };
    await db.from("watchlist").update({ active: false }).eq("id", hits[0].id);
    return { removed: hits[0].name };
  }
  if (name === "list_people") {
    let q = db.from("watchlist").select("persona,name,role").eq("active", true).order("persona");
    if (a.persona) q = q.ilike("persona", `%${a.persona}%`);
    const { data } = await q;
    return { count: data?.length ?? 0, people: data };
  }
  if (name === "add_news_search") { await db.from("news_queries").upsert({ q: a.q, active: true }); return { added: a.q }; }
  if (name === "remove_news_search") { await db.from("news_queries").update({ active: false }).ilike("q", a.q); return { removed: a.q }; }
  if (name === "list_news_searches") { const { data } = await db.from("news_queries").select("q").eq("active", true); return { searches: data?.map((r: any) => r.q) }; }
  return { error: "unknown tool" };
}

async function chat(userText: string, key: string, bg: (p: Promise<unknown>) => void) {
  await typing();
  const { data: hist } = await db.from("messages").select("role,text").order("id", { ascending: false }).limit(16);
  const contents: any[] = (hist ?? []).reverse().map((m: any) => ({ role: m.role, parts: [{ text: m.text }] }));
  contents.push({ role: "user", parts: [{ text: userText }] });
  const { count } = await db.from("watchlist").select("*", { count: "exact", head: true }).eq("active", true);
  const system = `You are ICP Radar, Ahmed's assistant inside his Telegram channel. Reply in the language he writes in (Egyptian or Gulf Arabic, or English). Be short and direct, no em dashes, no emojis, no cheerleading.
You track ${count} LinkedIn people in four personas: Founders, Executives, Speakers, Creative directors, plus Google News searches for funding and events.
Automatic scans run at 07:00 and 19:00 Egypt time. New-post detection depends on Google indexing, so it is not instant; say so if asked.
Use the tools to run scans, add or remove people, and manage news searches. If he wants to add someone without a LinkedIn URL, ask for the URL.
If he pastes a post or asks for a comment or DM, write it in his voice. ${VOICE}`;
  let reply = "";
  try {
    for (let step = 0; step < 4; step++) {
      const res = await gemini({ systemInstruction: { parts: [{ text: system }] }, contents, tools: TOOLS });
      const parts = res?.candidates?.[0]?.content?.parts ?? [];
      const calls = parts.filter((p: any) => p.functionCall);
      if (!calls.length) { reply = parts.map((p: any) => p.text ?? "").join("").trim(); break; }
      contents.push({ role: "model", parts });
      const responses = [];
      for (const c of calls) {
        const out = await runTool(c.functionCall.name, c.functionCall.args ?? {}, key, bg);
        responses.push({ functionResponse: { name: c.functionCall.name, response: { result: out } } });
      }
      contents.push({ role: "user", parts: responses });
    }
  } catch (e) {
    reply = `Gemini error: ${(e as Error).message}`;
  }
  reply ||= "Done.";
  await db.from("messages").insert([{ role: "user", text: userText }, { role: "model", text: reply }]);
  await send(reply);
}

// ---------- entry ----------
Deno.serve(async (req) => {
  const url = new URL(req.url);
  const task = url.searchParams.get("task");
  const key = (await setting("radar_key")) ?? "";
  const bg = (p: Promise<unknown>) => { // run after replying, so Telegram gets an instant 200
    // @ts-ignore EdgeRuntime exists in Supabase Edge Functions
    EdgeRuntime.waitUntil(p.catch((e) => console.error(e)));
  };

  if (task) {
    if (!key || url.searchParams.get("key") !== key) return new Response("forbidden", { status: 403 });
    if (task === "setup") {
      const r = await fetch(`${TG()}/setWebhook`, {
        method: "POST", headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ url: SELF, secret_token: key, allowed_updates: ["channel_post", "message"], drop_pending_updates: true }),
      });
      return new Response(await r.text());
    }
    if (task === "scan") bg(scanBatch(Number(url.searchParams.get("b") ?? 0), key));
    if (task === "news") bg(scanNews(url.searchParams.get("announce") === "1"));
    if (task === "notify") bg(notify((await req.text()).slice(0, 1500)));
    return new Response("ok");
  }

  // Telegram webhook
  if (!key || req.headers.get("X-Telegram-Bot-Api-Secret-Token") !== key) return new Response("forbidden", { status: 403 });
  const upd = await req.json().catch(() => ({}));
  const msg = upd.channel_post ?? upd.message ?? {};
  const text = String(msg.text ?? "").trim();
  if (String(msg.chat?.id) === CHAT() && text) bg(chat(text, key, bg));
  return new Response("ok");
});
