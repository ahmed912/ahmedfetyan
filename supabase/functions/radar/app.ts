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
  run_job_scan: "Starting the job search", add_job_search: "Saving the job title", remove_job_search: "Removing the job title",
  list_job_searches: "Reading your job searches", set_job_filter: "Saving your job filter",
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
// Model sets by job, matched to the free daily limits on Ahmed's key (Dec 2026):
// Flash Lite 3.5 and 3.1 allow 500 a day each, Gemma 4 allows 14,400, Flash 3.6/3.8 only 20.
// chat needs tool calls (Gemini only); batch scoring is high volume; write is for comments, where quality matters most.
const MODEL_SETS: Record<string, string[]> = {
  chat: ["gemini-3.5-flash-lite", "gemini-3.1-flash-lite", "gemini-flash-lite-latest", "gemini-3.6-flash"],
  batch: ["gemini-3.5-flash-lite", "gemini-3.1-flash-lite", "gemma-4-31b-it", "gemma-4-26b-it", "gemini-flash-lite-latest"],
  write: ["gemini-3.6-flash", "gemini-3.5-flash-lite", "gemini-3.1-flash-lite", "gemma-4-31b-it"],
};
async function gemini(body: any, fast: boolean | "write" = false): Promise<any> {
  const reasons: string[] = [];
  const pinned = Deno.env.get("GEMINI_MODELS");
  const list = pinned ? pinned.split(",") : MODEL_SETS[fast === true ? "chat" : fast === "write" ? "write" : "batch"];
  for (const m of list) {
    if (/^gemma/.test(m) && (body.tools || body.systemInstruction)) continue;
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

// Hiring watchers: recruiters and design leads. Only their posts that mention hiring are fetched and paid for.
const HIRING_WORDS = ["hiring", "we're hiring", "we are hiring", "looking for", "join our team", "open role", "vacancy",
  "designer", "presentation", "pitch deck", "\u0646\u0628\u062d\u062b \u0639\u0646", "\u0645\u0637\u0644\u0648\u0628", "\u062a\u0648\u0638\u064a\u0641", "\u0641\u0631\u0635\u0629 \u0648\u0638\u064a\u0641\u064a\u0629", "\u0627\u0646\u0636\u0645"];

async function startDirect(key: string, announce: boolean, days = 0) {
  const token = Deno.env.get("APIFY_TOKEN");
  if (!token) { await send("Tracker note: APIFY_TOKEN is missing in the Supabase secrets."); return; }
  // Apify's free plan runs at most 5 jobs at once and each check uses 2, so never start a check while one is running.
  const running = await fetch(`https://api.apify.com/v2/acts/${ACTOR}/runs?status=RUNNING&limit=10&token=${token}`).then((r) => r.json()).catch(() => ({}));
  const busy = (running?.data?.items ?? []).length;
  if (busy) {
    const since = running.data.items[0]?.startedAt ? Math.max(1, Math.round((Date.now() - Date.parse(running.data.items[0].startedAt)) / 60000)) : 0;
    await send(`A LinkedIn check is already running${since ? ` (started ${since} min ago)` : ""}. Its results will arrive here when it finishes, usually within 5 minutes. No need to start another.`);
    return;
  }
  const { data: all } = await db.from("watchlist").select("profile_url,persona").eq("active", true);
  const watchers = (all ?? []).filter((p: any) => p.persona === "Hiring watchers");
  const people = (all ?? []).filter((p: any) => p.persona !== "Hiring watchers");
  if (watchers.length) {
    const wHook = btoa(JSON.stringify([{ eventTypes: ["ACTOR.RUN.SUCCEEDED", "ACTOR.RUN.FAILED", "ACTOR.RUN.TIMED_OUT"],
      requestUrl: `${SELF}?task=apify_done&announce=0&look=${days ? 1 : 0}&key=${key}` }]));
    const wInput = days
      ? { profileUrls: watchers.map((p: any) => p.profile_url), maxPosts: 20, since: `${Math.min(days, 30)}d`, includeKeywords: HIRING_WORDS }
      : { profileUrls: watchers.map((p: any) => p.profile_url), maxPosts: 20, since: "2d", includeKeywords: HIRING_WORDS,
        deltaMode: true, deltaName: "icp-radar-hiring", skipFirstRun: true };
    const wr = await fetch(`https://api.apify.com/v2/acts/${ACTOR}/runs?token=${token}&webhooks=${encodeURIComponent(wHook)}`, {
      method: "POST", headers: { "Content-Type": "application/json" }, body: JSON.stringify(wInput),
    });
    if (wr.ok) await logUse("apify_run", 1, `${watchers.length} hiring watchers`);
    else await send(`Tracker note: could not start the hiring watchers check. Apify says: HTTP ${wr.status} ${String(((await wr.json().catch(() => ({}))).error ?? {}).message ?? "").slice(0, 300)}`);
  }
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
    await send((r.status === 402 && /concurrent/.test(String(err.type ?? err.message))
      ? "Too many LinkedIn checks are running at once (the free Apify plan allows 5). Your credit is fine. Wait about 5 minutes and ask again."
      : `Tracker note: could not start the LinkedIn check. Apify says: HTTP ${r.status} ${err.type ?? ""} ${err.message ?? ""}`).slice(0, 500));
  }
}

const isArabic = (t: string) => (t.match(/[\u0600-\u06FF]/g) ?? []).length > (t.match(/[A-Za-z]/g) ?? []).length * 0.3;

// Ahmed's targeting: which posts deserve a comment today.
const SCORING = `Score each post 1 to 10 for how worth it is for Ahmed to comment today. Ahmed wants clients in Saudi Arabia and the UAE: founders raising money, executives presenting to boards or government, speakers with upcoming talks, creative studios with overflow work.
High (8 to 10): the author is raising or just raised, launching, hiring, starting a new role, preparing a pitch, board meeting, bid, report or event talk, or posts about presentations, storytelling or design; original post by the author; Saudi or UAE context; a comment from a deck expert adds real value.
Medium (5 to 7): relevant business update or opinion where a short, smart comment gets seen by the right people.
Low (1 to 4): reposts, congratulations to others, personal or holiday posts, job ads for unrelated roles, generic motivation, politics, anything where a comment from Ahmed looks random.
Lower the score by 2 if Ahmed has nothing real to add from his experience or beliefs.
Persona "Hiring watchers" are recruiters, HR and design leads: score their post 9 or 10 only if they are hiring for something that overlaps at least 80% with Ahmed's skills (presentations, pitch decks, PowerPoint, visual storytelling, data visualization, design for decks or reports, graphic or brand design with decks), remote or in Saudi Arabia or the UAE; start "why" with "HIRING:". Any other post from them scores 1.
If the author says they are hiring or looking for someone whose skills overlap with presentation design, pitch decks, PowerPoint, visual storytelling, data visualization or design for decks (even if the role is not named exactly), give 10 and start "why" with "HIRING:".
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
    const res = await gemini({ contents: [{ parts: [{ text: `${SCORING}\n\nThen write one LinkedIn comment Ahmed could post on each. ${VOICE}\n\nReply with ONLY a JSON array, one object per post, same order: {"score": 1-10, "why": "...", "comment": "..."}\n\n${list}` }] }] }, "write").catch(() => null);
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


// ---------- Job radar: remote roles that fit Ahmed's CV ----------
const JOB_PROFILE = `Candidate: Ahmed Fetyan, based in Egypt, needs remote work he can do from Egypt (worldwide, EMEA, MENA, Gulf remote, or contract/freelance). Arabic native, professional English.
Title: Senior Presentation Designer, Data Visualization and Storytelling Strategist. 4+ years, 1,900+ hours on high-stakes decks, $51M+ raised by client decks, Upwork Expert-Vetted Top 1%.
Experience: Data Visualization and Storytelling Strategist at Star, Riyadh, remote (Dec 2024 to Apr 2026): decks and sector reports for Saudi ministries (Culture, Tourism, Film Commission, LPTC), PowerPoint template systems built at XML level. Freelance pitch deck designer (2023 to now): investor decks, sales decks, corporate profiles, webinars; clients include Novo Nordisk, HRCI, Javlin Capital, JeelPay.
Education: Bachelor of Medicine (former doctor). McKinsey Forward certified. IxDF Information Visualization.
Tools: PowerPoint (expert, template systems), Google Slides, Illustrator, Photoshop, InDesign, Figma, Canva.
Best next step: Senior or Lead Presentation Designer, Presentation Design Manager, Visual Graphics or Presentation Specialist in consulting, Executive Communications or Visual Storytelling Designer, Pitch and sales deck designer at a top agency, Data Visualization or Information Designer for reports.
Best employers: Fortune 500 and global firms with presentation teams (consulting such as McKinsey, BCG, Bain, Deloitte, PwC, EY, KPMG, Accenture, Kearney, Oliver Wyman, Strategy&; banks and advisory such as Goldman Sachs, JPMorgan, Morgan Stanley, Houlihan Lokey, Lazard, Evercore; tech such as Salesforce, Microsoft, Google, Amazon, Oracle, Adobe, Intuit; pharma such as Novo Nordisk, Pfizer, AstraZeneca), presentation agencies (Superside, Prezlab, 24Slides, BrightCarbon, Buffalo 7, Duarte, SlideGenius), and Gulf entities (PIF and giga projects, ministries, Mubadala, ADQ, Gulf consultancies).
Not a fit: pure UI/UX or product design, motion-only, video editing, marketing generalist, junior or intern roles, roles requiring on-site work or a specific country's work authorization he does not have.`;

const JOB_TITLE_RE = /(presentation|pitch ?deck|powerpoint|slide|\bdeck|visual story|storytell|data vis|information design|executive comm|visual graphics|visual communication|graphics specialist|creative services)/i;

async function liSearch(q: string, location: string) {
  const u = "https://www.linkedin.com/jobs-guest/jobs/api/seeMoreJobPostings/search?" +
    new URLSearchParams({ keywords: q, location, f_WT: "2", f_TPR: "r86400", start: "0" });
  const h = await fetch(u, { headers: { "User-Agent": "Mozilla/5.0" } }).then((r) => r.ok ? r.text() : "").catch(() => "");
  const out: any[] = [];
  for (const m of h.matchAll(/data-entity-urn="urn:li:jobPosting:(\d+)"[\s\S]*?base-search-card__title">\s*([\s\S]*?)\s*<\/h3>[\s\S]*?hidden-nested-link[^>]*href="([^"?]*)[^>]*>\s*([\s\S]*?)\s*<\/a>[\s\S]*?job-search-card__location">\s*([\s\S]*?)\s*<\/span>/g)) {
    out.push({ id: "li:" + m[1], title: decode(m[2]), company: decode(m[4]), companyUrl: m[3], location: decode(m[5]),
      url: `https://www.linkedin.com/jobs/view/${m[1]}`, source: "LinkedIn", liId: m[1] });
  }
  return out;
}
const decode = (t: string) => t.replace(/&amp;/g, "&").replace(/&#39;/g, "'").replace(/&quot;/g, '"').replace(/<[^>]+>/g, "").trim();

async function remotive(q: string) {
  const j = await fetch("https://remotive.com/api/remote-jobs?" + new URLSearchParams({ search: q })).then((r) => r.json()).catch(() => ({ jobs: [] }));
  return (j.jobs ?? []).map((x: any) => ({ id: "rm:" + x.id, title: x.title, company: x.company_name, location: x.candidate_required_location,
    url: x.url, source: "Remotive", desc: String(x.description ?? "").replace(/<[^>]+>/g, " ").slice(0, 1500) }));
}
async function wwr() {
  const xml = await fetch("https://weworkremotely.com/categories/remote-design-jobs.rss").then((r) => r.text()).catch(() => "");
  const out: any[] = [];
  for (const m of xml.matchAll(/<item>[\s\S]*?<title>([\s\S]*?)<\/title>[\s\S]*?<region>([\s\S]*?)<\/region>[\s\S]*?<link>([\s\S]*?)<\/link>/g)) {
    const [company, ...rest] = decode(m[1].replace(/<!\[CDATA\[|\]\]>/g, "")).split(":");
    out.push({ id: "wwr:" + m[3].trim(), title: rest.join(":").trim(), company: company.trim(), location: decode(m[2].replace(/<!\[CDATA\[|\]\]>/g, "")), url: m[3].trim(), source: "We Work Remotely" });
  }
  return out;
}
async function liDetail(id: string) {
  const h = await fetch(`https://www.linkedin.com/jobs-guest/jobs/api/jobPosting/${id}`, { headers: { "User-Agent": "Mozilla/5.0" } }).then((r) => r.ok ? r.text() : "").catch(() => "");
  const m = h.match(/show-more-less-html__markup[^>]*>([\s\S]*?)<\/div>/);
  return m ? decode(m[1].replace(/<br\s*\/?>/g, "\n").replace(/<\/li>/g, "\n")).slice(0, 1800) : "";
}

const peopleSearch = (kw: string) => "https://www.linkedin.com/search/results/people/?" + new URLSearchParams({ keywords: kw });

// Stage 1: collect matching jobs into a queue (fast). Stage 2: score 10 at a time, each batch in its own short run.
async function scanJobs(announce: boolean) {
  const { data: qs } = await db.from("job_searches").select("q").eq("active", true);
  const locations = ["Worldwide", "Saudi Arabia", "United Arab Emirates", "Egypt"];
  const found: any[] = [];
  for (const { q } of qs ?? []) {
    (await Promise.all(locations.map((loc) => liSearch(q, loc)))).forEach((r) => found.push(...r));
    await new Promise((r) => setTimeout(r, 300));
  }
  (await Promise.all([...["presentation", "pitch deck", "powerpoint", "data visualization"].map(remotive), wwr()])).forEach((r) => found.push(...r));
  const liCount = found.filter((x) => x.source === "LinkedIn").length;
  const byId = new Map<string, any>();
  for (const j of found) if (JOB_TITLE_RE.test(j.title) && !byId.has(j.id)) byId.set(j.id, j);
  // skip jobs already scored (marked only after scoring, so a cut-off run loses nothing)
  const ids = [...byId.keys()];
  const { data: seenRows } = ids.length ? await db.from("seen").select("key").in("key", ids.map((i) => "job:" + i)) : { data: [] };
  const seenSet = new Set((seenRows ?? []).map((r: any) => String(r.key).slice(4)));
  const fresh = ids.filter((i) => !seenSet.has(i)).map((i) => byId.get(i));
  if (fresh.length) await db.from("job_queue").upsert(fresh.map((j) => ({ id: j.id, data: j })), { onConflict: "id", ignoreDuplicates: true });
  await setSetting("job_run", JSON.stringify({ announce, found: fresh.length, sent: 0, skipped: 0, li: liCount }));
  await fetch(`${SELF}?task=jobs_score&key=${await setting("radar_key")}`, { method: "POST" }).catch(() => {});
}

async function scoreJobs() {
  const { data: rows } = await db.from("job_queue").select("id,data").order("created_at").limit(10);
  const run = JSON.parse((await setting("job_run")) ?? "{}");
  if (!rows?.length) {
    await logUse("jobs_found", run.found ?? 0, `${run.sent ?? 0} sent, ${run.li ?? 0} from LinkedIn`);
    if (run.announce || run.sent) {
      await send(`Job check done: ${run.found ?? 0} new matching job(s), ${run.sent ?? 0} worth applying${run.skipped ? `, ${run.skipped} skipped as weaker or not open from Egypt` : ""}.${run.li === 0 ? "\nNote: LinkedIn returned nothing this time (it may be limiting automated searches); other boards still ran." : ""}`);
    }
    await setSetting("job_run", "{}");
    return;
  }
  const batch = rows.map((r: any) => r.data);
  await Promise.all(batch.map(async (j: any) => { if (j.liId && !j.desc) j.desc = await liDetail(j.liId); }));
  const list = batch.map((j: any, i: number) => `${i + 1}. ${j.title} at ${j.company} (${j.location}, via ${j.source})\n${(j.desc ?? "").slice(0, 1200)}`).join("\n\n");
  const res = await gemini({ contents: [{ parts: [{ text: `${JOB_PROFILE}

Score each job 1 to 10 for how good a next step it is for this candidate. 9 to 10: senior presentation or visual storytelling role at a Fortune 500, top consulting, bank or top agency, open to someone working from Egypt. 7 to 8: strong fit with a good employer. 5 to 6: partial fit. 1 to 4: wrong role, junior, or clearly not open to him.
"eligible": "yes" if he can do it from Egypt (worldwide, EMEA, MENA, contract), "no" if it needs a specific country's residence or work authorization or is on-site, "unclear" if the post does not say.
"tier": "Fortune 500", "Consulting", "Finance", "Big Tech", "Agency", "Gulf", or "Other".
"why": 6 to 12 words linking the job to his real experience.
"contacts": two job titles of people at this company most likely to hire for it (for example "Presentation Design Manager", "Head of Creative Services", "Talent Acquisition Partner").
"note": a LinkedIn connection note to the hiring manager, under 200 characters, in his calm senior voice, mentions one real fact from his CV that matches the job, no flattery, no begging, no emojis.
Reply with ONLY a JSON array, one object per job, same order: {"score":0,"eligible":"","tier":"","why":"","contacts":["",""],"note":""}

${list}` }] }] }).catch(() => null);
  if (!res) { // Gemini busy: keep the queue and try again in a minute
    await new Promise((r) => setTimeout(r, 60000));
    await fetch(`${SELF}?task=jobs_score&key=${await setting("radar_key")}`, { method: "POST" }).catch(() => {});
    return;
  }
  const scored = jsonList(textOf(res));
  const max = Number(await setting("job_max") ?? 5);
  const min = Number(await setting("job_min") ?? 7);
  for (const [i, j] of batch.entries()) {
    Object.assign(j, { score: Number(scored[i]?.score ?? 0), eligible: String(scored[i]?.eligible ?? "unclear"),
      tier: String(scored[i]?.tier ?? "Other"), why: String(scored[i]?.why ?? ""), contacts: scored[i]?.contacts ?? [], note: String(scored[i]?.note ?? "") });
    await db.from("seen").upsert({ key: "job:" + j.id });
    if (j.score >= min && j.eligible !== "no" && (run.sent ?? 0) < max * 2) {
      run.sent = (run.sent ?? 0) + 1;
      const people = [`${j.company} recruiter`, ...j.contacts.slice(0, 2).map((t: string) => `${j.company} ${t}`)]
        .map((kw) => `<a href="${peopleSearch(kw)}">${esc(kw)}</a>`).join("\n");
      await send(`<b>JOB ${j.score}/10</b> [${esc(j.tier)}] <b>${esc(j.title)}</b>\n${esc(j.company)}, ${esc(j.location)}. Open to you from Egypt: ${esc(j.eligible)}\n<i>${esc(j.why)}</i>\n\n<a href="${j.url}">Apply</a> (via ${esc(j.source)})\n\n<b>Who to contact:</b>\n${people}\n\n<b>Connection note:</b>\n${esc(j.note)}`);
    } else run.skipped = (run.skipped ?? 0) + 1;
  }
  await db.from("job_queue").delete().in("id", batch.map((j: any) => j.id));
  await setSetting("job_run", JSON.stringify(run));
  await new Promise((r) => setTimeout(r, 4000));
  await fetch(`${SELF}?task=jobs_score&key=${await setting("radar_key")}`, { method: "POST" }).catch(() => {});
}


// ---------- "We're hiring" posts on LinkedIn (found through Google, free) ----------
async function groundedSearch(prompt: string) {
  const body = { contents: [{ parts: [{ text: prompt }] }], tools: [{ google_search: {} }] };
  const reasons: string[] = [];
  for (const m of ["gemini-2.5-flash", "gemini-2.5-flash-lite"]) { // these allow free Google Search grounding
    const r = await fetch(`https://generativelanguage.googleapis.com/v1beta/models/${m}:generateContent?key=${Deno.env.get("GEMINI_API_KEY")}`,
      { method: "POST", headers: { "Content-Type": "application/json" }, body: JSON.stringify(body) });
    if (r.ok) { await logUse("gemini", 1, m + " search"); return await r.json(); }
    const err = (await r.json().catch(() => ({}))).error ?? {};
    reasons.push(`${m}: ${r.status} ${String(err.message ?? "").slice(0, 120)}`);
  }
  try { return await gemini(body); } catch (e) { throw new Error([...reasons, (e as Error).message].join(" | ").slice(0, 600)); }
}

async function scanHiring(announce: boolean) {
  const res = await groundedSearch(`${JOB_PROFILE}

Use Google Search to find LinkedIn posts from the last 14 days where a person or company says they are hiring or looking for someone whose skills overlap at least 80% with this candidate: presentation designer, pitch deck designer, PowerPoint or Google Slides expert, visual storyteller, executive or investor presentation designer, data visualization or report designer, graphic designer for decks. The post may not name the exact role. Prefer remote, Saudi Arabia or UAE.
Search examples: site:linkedin.com/posts hiring "presentation designer"; site:linkedin.com/posts "looking for" "pitch deck" designer; site:linkedin.com/posts hiring powerpoint designer remote; site:linkedin.com/posts نبحث عن مصمم عروض تقديمية.
Reply with ONLY a JSON array (empty if nothing real): {"url":"the linkedin.com/posts/... URL you saw","author":"","author_title":"","company":"","summary":"one line on what they need","score":1-10,"why":"6 to 12 words linking it to his CV","dm":"a short reply or DM in the post's language, under 200 characters, calm and senior, one real fact from his CV, no begging, no emojis"}
Only include URLs you actually saw in the search results. Never invent a URL.`).catch(async (e) => {
    await logUse("hiring_error", 1, (e as Error).message.slice(0, 300));
    if (announce) await send(`Hiring posts check failed. Google says: ${esc((e as Error).message)}`);
    return null;
  });
  const items = res ? jsonList(textOf(res)) : [];
  const min = Number(await setting("job_min") ?? 7);
  let sent = 0;
  for (const h of items.sort((a: any, b: any) => Number(b.score) - Number(a.score))) {
    const url = String(h.url ?? "");
    if (!/linkedin\.com\/(posts|feed\/update)\//.test(url) || Number(h.score) < min) continue; // guard against made-up links
    if (!(await isNew("hire:" + norm(url)))) continue;
    sent++;
    const who = h.author ? `${esc(h.author)}${h.author_title ? ", " + esc(h.author_title) : ""}${h.company ? " (" + esc(h.company) + ")" : ""}` : esc(h.company ?? "");
    await send(`<b>HIRING POST ${Number(h.score)}/10</b>\n${who}\n${esc(h.summary)}\n<i>${esc(h.why)}</i>\n\n<a href="${url}">Open the post</a>${h.author ? `\n<a href="${peopleSearch(h.author + " " + (h.company ?? ""))}">Find ${esc(h.author)} on LinkedIn</a>` : ""}\n\n<b>Your reply or DM:</b>\n${esc(h.dm)}`);
    if (sent >= 5) break;
  }
  await logUse("hiring_posts", sent);
  if (announce) await send(sent ? `Hiring posts check done: ${sent} worth a reply above.` : "Hiring posts check done: nothing strong found this time.");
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
  const kinds = ["gemini", "chat", "apify_run", "linkedin_posts", "news_items", "jobs_found", "hiring_posts"];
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
        persona: { type: "STRING", enum: ["Founders", "Executives", "Speakers", "Creative directors", "Hiring watchers"] } },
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
    { name: "run_job_scan", description: "Search now for remote jobs that fit Ahmed's CV (LinkedIn jobs, Remotive, We Work Remotely) and for LinkedIn posts by people saying they are hiring. Best matches arrive in the channel within a few minutes.",
      parameters: { type: "OBJECT", properties: {} } },
    { name: "add_job_search", description: "Add a job title to search for.", parameters: { type: "OBJECT", properties: { q: { type: "STRING" } }, required: ["q"] } },
    { name: "remove_job_search", description: "Stop searching for a job title.", parameters: { type: "OBJECT", properties: { q: { type: "STRING" } }, required: ["q"] } },
    { name: "list_job_searches", description: "List the job titles being searched.", parameters: { type: "OBJECT", properties: {} } },
    { name: "set_job_filter", description: "How many jobs per check (job_max, default 5) and minimum score (job_min, default 7).",
      parameters: { type: "OBJECT", properties: { job_max: { type: "INTEGER" }, job_min: { type: "INTEGER" } } } },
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
  if (name === "run_job_scan") {
    bg(fetch(`${SELF}?task=jobs&announce=1&key=${key}`, { method: "POST" }));
    return { started: true, note: "Job matches arrive in the channel within a few minutes. The open-web hiring-post search is paused: this Gemini key has no free Google Search quota. Hiring posts by tracked people are still caught in the LinkedIn checks." };
  }
  if (name === "add_job_search") { await db.from("job_searches").upsert({ q: a.q, active: true }); return { added: a.q }; }
  if (name === "remove_job_search") { await db.from("job_searches").update({ active: false }).ilike("q", a.q); return { removed: a.q }; }
  if (name === "list_job_searches") { const { data } = await db.from("job_searches").select("q").eq("active", true); return { searches: data?.map((r: any) => r.q) }; }
  if (name === "set_job_filter") {
    if (a.job_max) await setSetting("job_max", String(Math.max(1, Math.min(20, Number(a.job_max)))));
    if (a.job_min) await setSetting("job_min", String(Math.max(1, Math.min(10, Number(a.job_min)))));
    return { job_max: await setting("job_max") ?? "5", job_min: await setting("job_min") ?? "7" };
  }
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
You track ${count} LinkedIn people in five groups: Founders, Executives, Speakers, Creative directors, and Hiring watchers (recruiters, HR and design leads whose hiring posts are caught; add recruiters and hiring managers there), plus Google News searches for funding and events.
Automatic checks run at 07:00 and 19:00 Egypt time and read posts directly from LinkedIn, so a post shows up at the next check, within about 12 hours. He can ask for a check any time.
Format for Telegram HTML only: <b>bold</b> and <a href="URL">text</a>. Never use Markdown (no ** or #). Escape & < > in normal text.
Every time you name a tracked person, make the name a link to their LinkedIn profile: <a href="profile_url">Name</a>.
For posts from the last week or N days, call run_scan with days; for a normal "anything new" check, call it without days. A normal check only returns posts made since the previous check, so "no new posts" right after another check is expected; suggest a 3-day lookback if he wants to see recent posts. Apify's free plan allows 5 runs at once, which is a run limit, not a money limit.
Each check sends only the top posts by score (default 5, score 6 or more) and lists the rest as skipped. If he wants more or fewer, call set_alert_filter.
When he asks for a comment or DM, use the post's language, ground it in his real experience and beliefs only, and follow the comment rules exactly. If there is nothing real to add, say so and suggest just liking it.
You also run a job radar: remote roles that fit his CV, checked twice a day, best ones sent with who to contact and a connection note. Use run_job_scan when he asks for jobs now, and the job search tools to change titles or the filter.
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
    if (task === "jobs") bg(scanJobs(url.searchParams.get("announce") === "1").catch(async (e) => {
      await logUse("jobs_error", 1, String((e as Error)?.message ?? e).slice(0, 300));
      await send(`Job check failed: ${esc(String((e as Error)?.message ?? e).slice(0, 300))}`);
    }));
    if (task === "hiring") bg(scanHiring(url.searchParams.get("announce") === "1"));
    if (task === "jobs_score") bg(scoreJobs().catch(async (e) => { await logUse("jobs_error", 1, String((e as Error)?.message ?? e).slice(0, 300)); }));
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
