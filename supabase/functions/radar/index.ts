// ICP Radar: Ahmed's Telegram assistant and LinkedIn tracker.
// Runs as a Supabase Edge Function in the separate "icp-radar" project (never the app project).
//
// Routes (all on this one function, verify_jwt off, protected by checks below):
//   POST /radar                      Telegram webhook (header X-Telegram-Bot-Api-Secret-Token must match)
//   POST /radar?task=direct&key=     Start the Apify run that reads new LinkedIn posts directly
//   POST /radar?task=apify_done&key= Apify calls this when the run ends; posts go to Telegram
//   POST /radar?task=news&key=       Google News triggers
//   POST /radar?task=notify&key=     A phone notification (MacroDroid) to turn into an instant alert
//   GET  /radar?task=setup&key=      Points the Telegram webhook at this function
//
// Secrets set in the Supabase dashboard: TELEGRAM_BOT_TOKEN, TELEGRAM_CHAT_ID, GEMINI_API_KEY, APIFY_TOKEN.
// The shared key lives in the settings table (k = 'radar_key').

import { createClient } from "npm:@supabase/supabase-js@2.45.4";

const db = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!);
const TG = () => `https://api.telegram.org/bot${Deno.env.get("TELEGRAM_BOT_TOKEN")}`;
const CHAT = () => String(Deno.env.get("TELEGRAM_CHAT_ID") ?? "");
const SELF = `${Deno.env.get("SUPABASE_URL")}/functions/v1/radar`;

// Ahmed's real brand material, from his Persona bank, work sample and signature. Comments use only this.
const BRAND = `Ahmed's real experience (use only these facts, never invent clients, numbers or stories):
- Presentation designer for 4 years, 1,900+ hours on high-stakes decks. Client pitch decks have raised $51M+. Top 1% on Upwork. Shortlisted visual communication designer. Former doctor, so he thinks in diagnosis before treatment.
- Work types: investor pitch decks, proposal and strategy decks for an investment platform in Riyadh, a pitch deck for a Saudi education fintech, a capital raise deck for an insurtech, brand audit decks with a Gulf branding studio, Arabic and English (RTL) decks.
- Never name his clients. Say "a Saudi fintech deck I worked on", not the company.
What Ahmed believes (his own lines, use the idea, not the exact words):
- Every slide must earn its place; more slides do not show more effort.
- Investors skim for a reason to continue or stop.
- The demo only lands if the problem landed first.
- AI makes slides, not decisions about what matters. It replaces layouts, not judgment.
- Design decides which number gets seen.
- Presentation design is not junior work; it decides deals.
- Arabic RTL is its own craft, not a mirrored English deck.
His content pillars: The Lesson, The Work, My Story, My Thinking (Arabic), Working with me, The Change.`;

const VOICE = `${BRAND}

How Ahmed comments: like a busy senior professional typing on his phone, not like AI, and never needy.
- Comment only if he has something real to add from his experience or beliefs above. If not, the comment must be "" (empty): he just likes the post instead.
- 1 or 2 short sentences, 25 words at most.
- Write in the language given for the post. Arabic posts: simple, natural Arabic that a Saudi or Emirati reader finds normal (no heavy classical style, no Egyptian slang). English posts: plain, conversational English.
- React to one concrete detail from the post, then add one point from his own experience or beliefs, said as a peer, not a fan.
- Not needy: no flattery, no "Congrats!!" chains, no asking to connect, no "DM me", no offering help or services, no tagging, no questions fishing for a reply, no commenting on things outside his field.
- Never: "Great post", "Love this", "This resonates", "Spot on", "Couldn't agree more", "Insightful", "Thanks for sharing", "In today's world", "game changer", "journey", "delve", "leverage", "unlock", "elevate", "crucial", "key takeaway", "it's not just X, it's Y", colons, em dashes, emojis, hashtags, lists, summaries of the post.
Examples of the tone:
English: "The bit about cutting 40 slides to 12 is the part most teams skip. Every slide has to earn its place."
English: "Investors skim for a reason to stop. Leading with the traction number was the right call."
Arabic: "تصميم العرض بالعربي صنعة لحالها، مو مجرد قلب للنسخة الإنجليزية."
Arabic: "المستثمر يقرأ بسرعة ويدور على سبب يكمل أو يوقف، وواضح إن القصة هنا مرتبة."`;

// ---------- small helpers ----------
async function setting(k: string) {
  const { data } = await db.from("settings").select("v").eq("k", k).maybeSingle();
  return data?.v ?? null;
}
async function setSetting(k: string, v: string) {
  await db.from("settings").upsert({ k, v });
}
const esc = (t: string) => String(t ?? "").replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");
const plain = (t: string) => t.replace(/<a href="([^"]+)">([^<]*)<\/a>/g, "$2 ($1)").replace(/<[^>]+>/g, "").replace(/&lt;/g, "<").replace(/&gt;/g, ">").replace(/&amp;/g, "&");
function chunks(text: string) {
  const out: string[] = [];
  let rest = text;
  while (rest.length > 3900) {
    const cut = rest.lastIndexOf("\n", 3900) > 0 ? rest.lastIndexOf("\n", 3900) : 3900;
    out.push(rest.slice(0, cut));
    rest = rest.slice(cut);
  }
  out.push(rest);
  return out;
}
async function tgCall(method: string, payload: any) {
  const r = await fetch(`${TG()}/${method}`, {
    method: "POST", headers: { "Content-Type": "application/json" },
    body: JSON.stringify({ ...payload, parse_mode: "HTML", disable_web_page_preview: true }),
  }).then((x) => x.json()).catch(() => ({ ok: false }));
  if (r.ok) return r;
  // Bad HTML from the model: send it as plain text instead of losing the message.
  return await fetch(`${TG()}/${method}`, {
    method: "POST", headers: { "Content-Type": "application/json" },
    body: JSON.stringify({ ...payload, text: plain(payload.text), disable_web_page_preview: true }),
  }).then((x) => x.json()).catch(() => ({ ok: false }));
}
async function send(text: string) {
  for (const part of chunks(text)) await tgCall("sendMessage", { chat_id: CHAT(), text: part });
}
async function sendGet(text: string): Promise<number | null> {
  const r = await tgCall("sendMessage", { chat_id: CHAT(), text });
  return r?.result?.message_id ?? null;
}
async function edit(id: number, text: string) {
  await tgCall("editMessageText", { chat_id: CHAT(), message_id: id, text });
}
const bar = (pct: number, label: string) =>
  `${"\u25B0".repeat(Math.round(pct / 10))}${"\u25B1".repeat(10 - Math.round(pct / 10))} ${pct}%\n${label}...`;
const TOOL_LABEL: Record<string, string> = {
  run_scan: "Starting the check", add_person: "Adding the person", remove_person: "Removing the person",
  list_people: "Reading your list", add_news_search: "Saving the search", remove_news_search: "Removing the search",
  list_news_searches: "Reading your searches", get_usage: "Reading usage and credit", set_alert_filter: "Saving your filter",
};

async function typing() {
  await fetch(`${TG()}/sendChatAction`, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({ chat_id: CHAT(), action: "typing" }),
  }).catch(() => {});
}
async function logUse(kind: string, units = 1, note = "") {
  await db.from("usage_log").insert({ kind, units, note }).then(() => {}, () => {});
}
const norm = (u: string) => (u || "").split("?")[0].replace(/\/+$/, "").toLowerCase();
const slugOf = (u: string) => norm(u).split("/in/").pop() ?? "";

// Models this key can use, read from Google once a day, fastest flash models first.
async function models(): Promise<string[]> {
  const pinned = Deno.env.get("GEMINI_MODELS");
  if (pinned) return pinned.split(",");
  const cached = await setting("gemini_models");
  const at = Number(await setting("gemini_models_at") ?? 0);
  if (cached && Date.now() - at < 86400000 && JSON.parse(cached).length > 6) return JSON.parse(cached);
  let list: string[] = [];
  try {
    const r = await fetch(`https://generativelanguage.googleapis.com/v1beta/models?pageSize=200&key=${Deno.env.get("GEMINI_API_KEY")}`);
    const j = await r.json();
    list = (j.models ?? [])
      .filter((m: any) => (m.supportedGenerationMethods ?? []).includes("generateContent"))
      .map((m: any) => String(m.name).replace("models/", ""))
      .filter((n: string) => /flash/.test(n) && !/(image|tts|audio|live|thinking|exp|preview-0)/.test(n));
  } catch { /* fall back below */ }
  const rank = (n: string) => (/lite/.test(n) ? 1 : 0) + (/preview/.test(n) ? 2 : 0) - (Number((n.match(/(\d+(\.\d+)?)/) ?? [0, 0])[1]) / 10);
  list.sort((x, y) => rank(x) - rank(y));
  if (!list.length) list = ["gemini-2.5-flash", "gemini-2.5-flash-lite", "gemini-flash-latest"];
  await setSetting("gemini_models", JSON.stringify(list.slice(0, 12)));
  await setSetting("gemini_models_at", String(Date.now()));
  return list.slice(0, 12);
}

// fast = chat: lite models first and the least thinking, so replies come back in a few seconds.
function thinking(m: string) {
  if (/^gemini-2\.5/.test(m)) return { thinkingBudget: /pro/.test(m) ? 128 : 0 };
  if (/^gemini-[3-9]/.test(m)) return { thinkingLevel: "low" };
  return null;
}
async function gemini(body: any, fast = false): Promise<any> {
  const reasons: string[] = [];
  let list = await models();
  if (fast) list = [...list.filter((m) => /lite/.test(m)), ...list.filter((m) => !/lite/.test(m))];
  for (const m of list.slice(0, 6)) {
    let think = fast ? thinking(m) : null;
    for (let attempt = 0; attempt < 3; attempt++) {
      const payload = think ? { ...body, generationConfig: { ...(body.generationConfig ?? {}), thinkingConfig: think } } : body;
      const r = await fetch(
        `https://generativelanguage.googleapis.com/v1beta/models/${m}:generateContent?key=${Deno.env.get("GEMINI_API_KEY")}`,
        { method: "POST", headers: { "Content-Type": "application/json" }, body: JSON.stringify(payload) },
      );
      if (r.ok) { await logUse("gemini", 1, m); return await r.json(); }
      const err = (await r.json().catch(() => ({}))).error ?? {};
      const why = `${m}: ${r.status} ${err.status ?? ""} ${String(err.message ?? "").slice(0, 120)}`;
      if (r.status === 400 && think && /think/i.test(String(err.message))) { think = null; continue; } // model rejects the setting
      if (String(err.message ?? "").includes("API key")) throw new Error(why);
      if ((r.status === 503 || r.status === 500) && attempt < 2) { await new Promise((s) => setTimeout(s, 2000 * (attempt + 1))); continue; }
      if (r.status === 429 && attempt === 0 && !/per day|PerDay/i.test(String(err.message))) { await new Promise((s) => setTimeout(s, fast ? 3000 : 15000)); continue; }
      reasons.push(why);
      break; // try the next model
    }
  }
  throw new Error(reasons.join(" | ").slice(0, 700));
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

// ---------- LinkedIn posts, read directly from LinkedIn via Apify ----------
// Actor accountable_eel/linkedin-profile-posts-lookup: deltaMode returns and bills only posts it has not
// returned before, skipFirstRun records a baseline so day one is not flooded. About $0.002 per new post.
const ACTOR = "accountable_eel~linkedin-profile-posts-lookup";

async function startDirect(key: string, announce: boolean, days = 0) {
  const token = Deno.env.get("APIFY_TOKEN");
  if (!token) { await send("Tracker note: APIFY_TOKEN is missing in the Supabase secrets."); return; }
  const { data: people } = await db.from("watchlist").select("profile_url").eq("active", true);
  const hook = btoa(JSON.stringify([{ eventTypes: ["ACTOR.RUN.SUCCEEDED", "ACTOR.RUN.FAILED", "ACTOR.RUN.TIMED_OUT"],
    requestUrl: `${SELF}?task=apify_done&announce=${announce ? 1 : 0}&look=${days ? 1 : 0}&key=${key}` }]));
  // Normal checks: only posts never returned before. Lookbacks ("last week"): everything in the window.
  const input = days
    ? { profileUrls: (people ?? []).map((p: any) => p.profile_url), maxPosts: 20, since: `${Math.min(days, 30)}d` }
    : { profileUrls: (people ?? []).map((p: any) => p.profile_url), maxPosts: 20, since: "2d",
      deltaMode: true, deltaName: "icp-radar", skipFirstRun: true };
  const r = await fetch(`https://api.apify.com/v2/acts/${ACTOR}/runs?token=${token}&webhooks=${encodeURIComponent(hook)}`, {
    method: "POST", headers: { "Content-Type": "application/json" }, body: JSON.stringify(input),
  });
  if (r.ok) await logUse("apify_run", 1, `${(people ?? []).length} profiles`);
  if (!r.ok) {
    const err = (await r.json().catch(() => ({}))).error ?? {};
    await send(`Tracker note: could not start the LinkedIn check. Apify says: HTTP ${r.status} ${err.type ?? ""} ${err.message ?? ""}`.slice(0, 500));
  }
}

const isArabic = (t: string) => (t.match(/[\u0600-\u06FF]/g) ?? []).length > (t.match(/[A-Za-z]/g) ?? []).length * 0.3;

// Ahmed's targeting: which posts deserve a comment today.
const SCORING = `Score each post 1 to 10 for how worth it is for Ahmed to comment today. Ahmed wants clients in Saudi Arabia and the UAE: founders raising money, executives presenting to boards or government, speakers with upcoming talks, creative studios with overflow work.
High (8 to 10): the author is raising or just raised, launching, hiring, starting a new role, preparing a pitch, board meeting, bid, report or event talk, or posts about presentations, storytelling or design; original post by the author; Saudi or UAE context; a comment from a deck expert adds real value.
Medium (5 to 7): relevant business update or opinion where a short, smart comment gets seen by the right people.
Low (1 to 4): reposts, congratulations to others, personal or holiday posts, job ads for unrelated roles, generic motivation, politics, anything where a comment from Ahmed looks random.
Lower the score by 2 if Ahmed has nothing real to add from his experience or beliefs.
Also give "why": 4 to 8 words on why it matters for Ahmed.`;

async function apifyDone(body: any, announce: boolean, look = false) {
  const run = body?.resource ?? {};
  if (run.status && run.status !== "SUCCEEDED") {
    await send(`Tracker note: the LinkedIn check ended with status ${run.status}. Check your Apify credit at console.apify.com.`);
    return;
  }
  const token = Deno.env.get("APIFY_TOKEN");
  const items: any[] = await (await fetch(`https://api.apify.com/v2/datasets/${run.defaultDatasetId}/items?token=${token}&clean=true`)).json().catch(() => []);
  const { data: people } = await db.from("watchlist").select("*").eq("active", true);
  const posts: any[] = [];
  for (const it of Array.isArray(items) ? items : []) {
    const link = String(it.postUrl ?? it.url ?? "");
    if (!link) continue;
    const fresh = await isNew(norm(link));
    if (!fresh && !look) continue; // lookbacks show posts again even if seen before
    const prof = slugOf(String(it.profileUrl ?? it.authorUrl ?? ""));
    const p = (people ?? []).find((x: any) => slugOf(x.profile_url) === prof || slugOf(x.profile_url) === String(it.publicId ?? "").toLowerCase());
    posts.push({ p, name: p?.name ?? it.authorName ?? "Someone on your list", link, when: it.postedAt ?? "", text: String(it.text ?? "").slice(0, 1200) });
  }
  // One Gemini call scores every post and drafts a comment for each (saves free quota).
  posts.sort((a, b) => String(b.when).localeCompare(String(a.when)));
  posts.splice(40);
  let scored: any[] = [];
  if (posts.length) {
    const list = posts.map((x, i) => `${i + 1}. [language: ${isArabic(x.text) ? "Arabic" : "English"}] ${x.name}${x.p?.role ? " (" + x.p.role + ")" : ""}, persona ${x.p?.persona ?? "unknown"}:\n${x.text.slice(0, 700)}`).join("\n\n");
    const res = await gemini({ contents: [{ parts: [{ text: `${SCORING}\n\nThen write one LinkedIn comment Ahmed could post on each. ${VOICE}\n\nReply with ONLY a JSON array, one object per post, same order: {"score": 1-10, "why": "...", "comment": "..."}\n\n${list}` }] }] }).catch(() => null);
    scored = res ? jsonList(textOf(res)) : [];
  }
  posts.forEach((x, i) => {
    x.score = Number(scored[i]?.score ?? 5);
    x.why = String(scored[i]?.why ?? "");
    let c = String(scored[i]?.comment ?? "");
    // The comment must be in the post's language, or it is dropped.
    if (c && isArabic(x.text) !== isArabic(c)) c = "";
    x.comment = c;
  });
  // Not clingy: skip people he was already pointed to in the last 4 days.
  const since = new Date(Date.now() - 4 * 86400000).toISOString();
  const { data: recent } = await db.from("seen").select("key").like("key", "alerted:%").gte("created_at", since);
  const recentSlugs = new Set((recent ?? []).map((r: any) => String(r.key).slice(8)));
  posts.forEach((x) => { if (x.p && recentSlugs.has(slugOf(x.p.profile_url)) && !look) x.score = Math.min(x.score, 3); });
  const limit = Number(await setting("max_alerts") ?? 5);
  const minScore = Number(await setting("min_score") ?? 6);
  posts.sort((a, b) => b.score - a.score || String(b.when).localeCompare(String(a.when)));
  const top = posts.filter((x) => x.score >= minScore).slice(0, look ? limit * 2 : limit);
  const rest = posts.filter((x) => !top.includes(x));
  const comments = top.map((x) => x.comment || "No comment needed. Just like it.");
  for (const x of top) if (x.p) await db.from("seen").upsert({ key: "alerted:" + slugOf(x.p.profile_url), created_at: new Date().toISOString() });
  for (const [i, x] of top.entries()) {
    const when = x.when ? new Date(x.when).toLocaleString("en-GB", { timeZone: "Africa/Cairo", dateStyle: "medium", timeStyle: "short" }) : "recently";
    const who = x.p ? `<a href="${x.p.profile_url}">${esc(x.name)}</a>` : esc(x.name);
    await send(`<b>${x.score}/10</b> [${esc(x.p?.persona ?? "Watchlist")}] <b>${who}</b>${x.p?.role ? " (" + esc(x.p.role) + ")" : ""} posted ${esc(when)}\n<i>${esc(x.why)}</i>\n\n${esc(x.text.slice(0, 500))}${x.text.length > 500 ? "..." : ""}\n\n<a href="${x.link}">Open the post</a>\n\n<b>Your comment:</b>\n${esc(comments[i])}`);
  }
  if (rest.length) {
    const names = rest.slice(0, 15).map((x) => `<a href="${x.link}">${esc(x.name)}</a> ${x.score}/10`).join(", ");
    await send(`Skipped ${rest.length} lower-value post(s): ${names}${rest.length > 15 ? ", ..." : ""}`);
  }
  await logUse("linkedin_posts", posts.length, `${top.length} sent`);
  const c = await apifyCredit();
  const line = c ? `\nApify credit: $${c.used.toFixed(2)} of $${c.limit.toFixed(2)} used this month.` : "";
  if (announce) await send((posts.length ? `LinkedIn check done: ${posts.length} new post(s), top ${top.length} shown.` : "LinkedIn check done: no new posts since the last check.") + line);
  if (c && c.limit > 0 && c.used / c.limit >= 0.8 && (await setting("credit_warned")) !== c.cycle) {
    await setSetting("credit_warned", c.cycle);
    await send(`Usage warning: Apify credit is ${Math.round((c.used / c.limit) * 100)}% used ($${c.used.toFixed(2)} of $${c.limit.toFixed(2)}). It resets on ${c.resets}. If it runs out, LinkedIn checks pause until then; nothing is charged.`);
  }
}

// ---------- usage ----------
async function apifyCredit() {
  try {
    const j = await (await fetch(`https://api.apify.com/v2/users/me/limits?token=${Deno.env.get("APIFY_TOKEN")}`)).json();
    const d = j.data ?? {};
    return { used: Number(d.current?.monthlyUsageUsd ?? 0), limit: Number(d.limits?.maxMonthlyUsageUsd ?? 5),
      cycle: String(d.monthlyUsageCycle?.startAt ?? "").slice(0, 10), resets: String(d.monthlyUsageCycle?.endAt ?? "").slice(0, 10) };
  } catch { return null; }
}
async function lastRun() {
  try {
    const d = (await (await fetch(`https://api.apify.com/v2/acts/${ACTOR}/runs/last?token=${Deno.env.get("APIFY_TOKEN")}`)).json()).data ?? {};
    return { status: d.status, started: d.startedAt, finished: d.finishedAt, costUsd: d.usageTotalUsd };
  } catch { return null; }
}
async function usage() {
  const since = (d: number) => new Date(Date.now() - d * 86400000).toISOString();
  const { data } = await db.from("usage_log").select("kind,units,at").gte("at", since(30));
  const sum = (kind: string, days: number) => (data ?? []).filter((r: any) => r.kind === kind && r.at >= since(days)).reduce((a: number, r: any) => a + r.units, 0);
  const kinds = ["gemini", "chat", "apify_run", "linkedin_posts", "news_items"];
  return {
    last_24h: Object.fromEntries(kinds.map((k) => [k, sum(k, 1)])),
    last_30_days: Object.fromEntries(kinds.map((k) => [k, sum(k, 30)])),
    apify_credit: await apifyCredit(),
    last_linkedin_check: await lastRun(),
    notes: "Gemini is the free API tier (limits set by Google, no cost). Apify free credit is $5 a month; at the limit checks pause, nothing is charged. Supabase and Telegram are free.",
  };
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
      await send(`[Trigger] <b>${esc(title)}</b>\n\nFind the founder, ask me to add them, comment on their announcement.\n<a href="${m[2].trim()}">Read the news</a>`);
    }
  }
  await logUse("news_items", sent);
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
    { name: "run_scan", description: "Check LinkedIn posts (read directly from LinkedIn) and/or funding news now. Results arrive in the channel within a few minutes.",
      parameters: { type: "OBJECT", properties: { mode: { type: "STRING", enum: ["posts", "news", "all"] },
        days: { type: "INTEGER", description: "Look back this many days (e.g. 7 for last week). Leave empty for a normal new-posts check." } }, required: ["mode"] } },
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
    { name: "set_alert_filter", description: "Change how many posts are sent per check (max_alerts, default 5) and the minimum score 1 to 10 (min_score, default 6).",
      parameters: { type: "OBJECT", properties: { max_alerts: { type: "INTEGER" }, min_score: { type: "INTEGER" } } } },
    { name: "get_usage", description: "Usage and cost: Apify credit used this month, status of the last LinkedIn check, Gemini calls, chats, posts and news found in the last day and 30 days.",
      parameters: { type: "OBJECT", properties: {} } },
  ],
}];

async function runTool(name: string, a: any, key: string, bg: (p: Promise<unknown>) => void) {
  if (name === "run_scan") {
    if (a.mode !== "news") bg(startDirect(key, true, Number(a.days ?? 0) > 2 ? Number(a.days) : 0));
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
    let q = db.from("watchlist").select("persona,name,role,profile_url").eq("active", true).order("persona");
    if (a.persona) q = q.ilike("persona", `%${a.persona}%`);
    const { data } = await q;
    return { count: data?.length ?? 0, people: data };
  }
  if (name === "add_news_search") { await db.from("news_queries").upsert({ q: a.q, active: true }); return { added: a.q }; }
  if (name === "remove_news_search") { await db.from("news_queries").update({ active: false }).ilike("q", a.q); return { removed: a.q }; }
  if (name === "list_news_searches") { const { data } = await db.from("news_queries").select("q").eq("active", true); return { searches: data?.map((r: any) => r.q) }; }
  if (name === "get_usage") return await usage();
  if (name === "set_alert_filter") {
    if (a.max_alerts) await setSetting("max_alerts", String(Math.max(1, Math.min(20, Number(a.max_alerts)))));
    if (a.min_score) await setSetting("min_score", String(Math.max(1, Math.min(10, Number(a.min_score)))));
    return { max_alerts: await setting("max_alerts") ?? "5", min_score: await setting("min_score") ?? "6" };
  }
  return { error: "unknown tool" };
}

async function chat(userText: string, key: string, bg: (p: Promise<unknown>) => void) {
  let pct = 5, label = "Thinking";
  const pid = await sendGet(bar(pct, label));
  let done = false, lastTick: Promise<void> = Promise.resolve();
  const tick = setInterval(() => {
    if (done || !pid) return;
    pct = Math.min(pct + 8, 90);
    lastTick = edit(pid, bar(pct, label));
  }, 1500);
  const [, { data: hist }, { count }] = await Promise.all([
    logUse("chat"),
    db.from("messages").select("role,text").order("id", { ascending: false }).limit(16),
    db.from("watchlist").select("*", { count: "exact", head: true }).eq("active", true),
  ]);
  const contents: any[] = (hist ?? []).reverse().map((m: any) => ({ role: m.role, parts: [{ text: m.text }] }));
  contents.push({ role: "user", parts: [{ text: userText }] });
  const system = `You are ICP Radar, Ahmed's assistant inside his Telegram channel. Reply in the language he writes in (Egyptian or Gulf Arabic, or English). Be short and direct, no em dashes, no emojis, no cheerleading.
You track ${count} LinkedIn people in four personas: Founders, Executives, Speakers, Creative directors, plus Google News searches for funding and events.
Automatic checks run at 07:00 and 19:00 Egypt time and read posts directly from LinkedIn, so a post shows up at the next check, within about 12 hours. He can ask for a check any time.
Format for Telegram HTML only: <b>bold</b> and <a href="URL">text</a>. Never use Markdown (no ** or #). Escape & < > in normal text.
Every time you name a tracked person, make the name a link to their LinkedIn profile: <a href="profile_url">Name</a>.
For posts from the last week or N days, call run_scan with days; for a normal "anything new" check, call it without days.
Each check sends only the top posts by score (default 5, score 6 or more) and lists the rest as skipped. If he wants more or fewer, call set_alert_filter.
When he asks for a comment or DM, use the post's language, ground it in his real experience and beliefs only, and follow the comment rules exactly. If there is nothing real to add, say so and suggest just liking it.
When he asks about usage, cost, credit or limits, call get_usage and answer in 3 to 5 short lines with numbers.
Use the tools to run scans, add or remove people, and manage news searches. If he wants to add someone without a LinkedIn URL, ask for the URL.
If he pastes a post or asks for a comment or DM, write it in his voice. ${VOICE}`;
  let reply = "";
  const deadline = Date.now() + 40000;
  try {
    for (let step = 0; step < 4; step++) {
      if (Date.now() > deadline) { reply = "Google's Gemini is slow right now, so I stopped waiting. Ask me again in a minute."; break; }
      const res = await Promise.race([
        gemini({ systemInstruction: { parts: [{ text: system }] }, contents, tools: TOOLS }, true),
        new Promise((_, no) => setTimeout(() => no(new Error("no answer within 40 seconds")), Math.max(5000, deadline - Date.now()))),
      ]) as any;
      const parts = res?.candidates?.[0]?.content?.parts ?? [];
      const calls = parts.filter((p: any) => p.functionCall);
      if (!calls.length) { reply = parts.map((p: any) => p.text ?? "").join("").trim(); break; }
      contents.push({ role: "model", parts });
      const responses = [];
      for (const c of calls) {
        label = TOOL_LABEL[c.functionCall.name] ?? "Working";
        pct = Math.max(pct, 40);
        if (pid) await edit(pid, bar(pct, label));
        const out = await runTool(c.functionCall.name, c.functionCall.args ?? {}, key, bg);
        responses.push({ functionResponse: { name: c.functionCall.name, response: { result: out } } });
      }
      contents.push({ role: "user", parts: responses });
      label = "Writing the answer";
    }
  } catch (e) {
    reply = `Gemini is not answering right now. Reasons from Google: ${(e as Error).message}`;
  }
  reply ||= "Done.";
  done = true;
  clearInterval(tick);
  await lastTick; // a bar update still in flight must not land after the answer
  await db.from("messages").insert([{ role: "user", text: userText }, { role: "model", text: reply }]);
  if (pid) {
    await edit(pid, reply.slice(0, 3900)); // the progress bar becomes the answer
    if (reply.length > 3900) await send(reply.slice(3900));
  } else {
    await send(reply);
  }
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
    if (task === "direct") bg(startDirect(key, url.searchParams.get("announce") === "1"));
    if (task === "apify_done") { const body = await req.json().catch(() => ({})); bg(apifyDone(body, url.searchParams.get("announce") === "1", url.searchParams.get("look") === "1")); }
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
