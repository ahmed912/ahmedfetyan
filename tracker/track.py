"""LinkedIn and trigger tracker. Sends new items to a Telegram channel.

Runs in GitHub Actions. Standard library only.
Secrets (env): TELEGRAM_BOT_TOKEN, TELEGRAM_CHAT_ID, WATCHLIST_CSV, GEMINI_API_KEY.
All free: Gemini API free tier with Google Search grounding finds indexed LinkedIn posts.
Mode (env MODE): "posts" = LinkedIn posts via Gemini search, "news" = Google News triggers, "all" = both.
State: tracker/state/seen.json (kept in the Actions cache, never committed).
Logs never print names or links, because the repository is public.
"""
import csv, io, json, os, sys, time, urllib.error, urllib.parse, urllib.request
import xml.etree.ElementTree as ET

HERE = os.path.dirname(os.path.abspath(__file__))
STATE = os.path.join(HERE, "state", "seen.json")
BATCH = 6  # people per Gemini request: 36 people = 6 requests per run, 12 a day

VOICE = (
    "For each post also write \"comment\": a LinkedIn comment Ahmed Fetyan could post. "
    "Ahmed is a senior presentation designer and pitch deck specialist (1,900+ hours on high-stakes decks, "
    "clients raised $51M+, ex-doctor). Rules: 2 to 3 short sentences, plain words, no em dashes, no emojis, "
    "no hashtags, no praise openers like 'Great post'. Add one specific insight or question from the angle of "
    "storytelling, clarity or how this would land in a deck or in front of investors, boards or audiences. "
    "Never pitch his services. Match the language of the post (Arabic or English)."
)
MAX_SEEN = 5000


def env(name, required=True):
    v = os.environ.get(name, "").strip()
    if required and not v:
        sys.exit(f"Missing secret {name}. Add it in GitHub: Settings > Secrets and variables > Actions.")
    return v


def http(url, data=None, timeout=60):
    req = urllib.request.Request(url, data=data, headers={"Content-Type": "application/json", "User-Agent": "tracker/1.0"})
    with urllib.request.urlopen(req, timeout=timeout) as r:
        return r.read()


CURRENT = {}  # the loaded state, so watchlist() can apply Telegram /add and /remove


def load_state():
    global CURRENT
    try:
        with open(STATE) as f:
            CURRENT = json.load(f)
    except Exception:
        CURRENT = {"seen": [], "first_run_done": {"posts": False, "news": False}}
    return CURRENT


def save_state(st):
    os.makedirs(os.path.dirname(STATE), exist_ok=True)
    st["seen"] = st["seen"][-MAX_SEEN:]
    with open(STATE, "w") as f:
        json.dump(st, f)


def send(text):
    token, chat = env("TELEGRAM_BOT_TOKEN"), env("TELEGRAM_CHAT_ID")
    body = json.dumps({"chat_id": chat, "text": text[:4000], "disable_web_page_preview": False}).encode()
    try:
        http(f"https://api.telegram.org/bot{token}/sendMessage", body)
    except Exception as e:
        print("Telegram send failed:", type(e).__name__)
    time.sleep(1.2)  # stay under Telegram's channel rate limit


def watchlist():
    """The WATCHLIST_CSV secret, plus people added and minus people removed from Telegram."""
    rows = list(csv.DictReader(io.StringIO(env("WATCHLIST_CSV"))))
    rows += CURRENT.get("added", [])
    removed = set(CURRENT.get("removed", []))
    out, slugs = [], set()
    for r in rows:
        u = r.get("profile_url") or ""
        sl = norm(u).split("/in/")[-1]
        if u.startswith("http") and sl not in removed and sl not in slugs:
            slugs.add(sl)
            out.append(r)
    return out


def news_queries():
    path = os.path.join(HERE, "news_queries.txt")
    qs = [q.strip() for q in open(path) if q.strip() and not q.startswith("#")]
    qs += CURRENT.get("news_added", [])
    removed = {q.lower() for q in CURRENT.get("news_removed", [])}
    return [q for q in dict.fromkeys(qs) if q.lower() not in removed]


def pick(d, *keys):
    """Read the first present key; supports dotted paths like author.name."""
    for k in keys:
        cur = d
        for part in k.split("."):
            cur = cur.get(part) if isinstance(cur, dict) else None
            if cur is None:
                break
        if cur not in (None, "", []):
            return cur
    return None


def norm(u):
    return (u or "").split("?")[0].rstrip("/").lower()


def slug(u):
    return norm(u).split("/in/")[-1]


def parse_json_list(text):
    t = text.strip()
    if "```" in t:
        t = t.split("```")[1].removeprefix("json").strip()
    i, j = t.find("["), t.rfind("]")
    try:
        return json.loads(t[i:j + 1]) if i >= 0 else []
    except Exception:
        return []


def gemini_reason(e):
    """Google's error message, without the request URL (which holds the key)."""
    try:
        err = json.loads(e.read()).get("error", {})
        return f"{err.get('status', '')} {err.get('message', '')}".strip()[:300]
    except Exception:
        return ""


def run_posts(st):
    key = env("GEMINI_API_KEY")
    models = [m for m in os.environ.get("GEMINI_MODEL", "gemini-2.5-flash,gemini-2.5-flash-lite,gemini-flash-latest").split(",") if m]
    last_reason = ""
    people = watchlist()
    by_slug = {slug(p["profile_url"]): p for p in people}
    first = not st["first_run_done"].get("posts")
    new, errors = 0, 0
    for i in range(0, len(people), BATCH):
        batch = people[i:i + BATCH]
        lines = "\n".join(f"- {p['name']}, {p['role']}, LinkedIn username: {slug(p['profile_url'])}" for p in batch)
        prompt = (
            "Use Google Search to find LinkedIn posts published in the last 3 days by each person below. "
            "Search for example: site:linkedin.com/posts <username>. Their post URLs start with linkedin.com/posts/<username>_ .\n"
            f"{lines}\n\n"
            'Reply with ONLY a JSON array, one object per post found: {"username": "...", "url": "...", "date": "...", "summary": "one sentence", "comment": "..."}. '
            "Only include URLs you actually saw in search results. Never invent a URL. If nothing is found, reply [].\n\n"
            + VOICE
        )
        body = json.dumps({"contents": [{"parts": [{"text": prompt}]}], "tools": [{"google_search": {}}]}).encode()
        text = None
        for m in list(models):
            url = f"https://generativelanguage.googleapis.com/v1beta/models/{m}:generateContent?key={key}"
            try:
                res = json.loads(http(url, body, timeout=120))
                text = "".join(pt.get("text", "") for pt in res["candidates"][0]["content"]["parts"])
                break
            except urllib.error.HTTPError as e:
                reason = gemini_reason(e)
                last_reason = f"{m}: HTTP {e.code} {reason}"
                print(f"Batch {i // BATCH + 1} failed on {m}: HTTP {e.code} {reason}")
                if e.code in (400, 403, 404) and "API key" not in reason and len(models) > 1:
                    models.remove(m)  # model or tool not allowed on this key: try the next model
                    continue
                break
            except Exception as e:
                last_reason = f"{m}: {type(e).__name__}"
                print(f"Batch {i // BATCH + 1} failed on {m}:", type(e).__name__)
                break
        if text is None:
            errors += 1
            time.sleep(15)
            continue
        for it in parse_json_list(text):
            link = norm(str(it.get("url", "")))
            user = str(it.get("username", "")).lower()
            person = by_slug.get(user)
            # Guard against made-up links: must be a post URL owned by that person.
            if not person or f"linkedin.com/posts/{user}_" not in link or link in st["seen"]:
                continue
            st["seen"].append(link)
            if first:
                continue
            msg = (f"[{person['persona']}] {person['name']} ({person['role']}) posted {it.get('date', 'recently')}\n\n"
                   f"{it.get('summary', '')}\n\nOpen: https://www.{link.split('www.')[-1]}\n\n"
                   f"Your comment (edit before posting):\n{it.get('comment', '')}")
            send(msg)
            new += 1
        time.sleep(15)  # free tier: stay under 5 requests a minute
    st["first_run_done"]["posts"] = True
    print(f"Posts: {new} new sent, {errors} failed batches, first run: {first}")
    if errors == (len(people) + BATCH - 1) // BATCH:
        send(f"Tracker note: every LinkedIn search failed. Reason from Gemini: {last_reason[:400]}")


def run_news(st):
    queries = news_queries()
    first = not st["first_run_done"].get("news")
    new = 0
    for q in queries:
        url = "https://news.google.com/rss/search?" + urllib.parse.urlencode({"q": q + " when:2d", "hl": "en", "gl": "AE", "ceid": "AE:en"})
        try:
            root = ET.fromstring(http(url))
        except Exception as e:
            print("News query failed:", type(e).__name__)
            continue
        for item in root.iter("item"):
            link = item.findtext("link") or ""
            title = item.findtext("title") or ""
            key = "news:" + title.lower()[:120]
            if key in st["seen"]:
                continue
            st["seen"].append(key)
            if first:
                continue
            send(f"[Trigger] {title}\n\nFind the founder, add them to the watchlist, comment on their announcement.\n{link}")
            new += 1
    st["first_run_done"]["news"] = True
    print(f"News: {new} new sent, first run: {first}")


def main():
    mode = os.environ.get("MODE", "all")
    st = load_state()
    first_any = not any(st["first_run_done"].values())
    if mode in ("posts", "all") and os.environ.get("GEMINI_API_KEY"):
        run_posts(st)
    if mode in ("news", "all"):
        run_news(st)
    save_state(st)
    if first_any:
        send(f"Tracker is live. Watching {len(watchlist())} LinkedIn profiles and funding news. Old posts were skipped; you will get only new ones from now on.")


if __name__ == "__main__":
    main()
