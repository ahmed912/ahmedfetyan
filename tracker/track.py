"""LinkedIn and trigger tracker. Sends new items to a Telegram channel.

Runs in GitHub Actions. Standard library only.
Secrets (env): TELEGRAM_BOT_TOKEN, TELEGRAM_CHAT_ID, WATCHLIST_CSV, APIFY_TOKEN (optional).
Mode (env MODE): "posts" = LinkedIn posts via Apify, "news" = Google News triggers, "all" = both.
State: tracker/state/seen.json (kept in the Actions cache, never committed).
Logs never print names or links, because the repository is public.
"""
import csv, io, json, os, sys, time, urllib.parse, urllib.request
import xml.etree.ElementTree as ET

HERE = os.path.dirname(os.path.abspath(__file__))
STATE = os.path.join(HERE, "state", "seen.json")
ACTOR = "datadoping~linkedin-profile-posts-scraper"
BATCH = 4          # free tier of this actor: 4 profiles per run
POSTS_PER_PROFILE = 10  # actor minimum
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


def load_state():
    try:
        with open(STATE) as f:
            return json.load(f)
    except Exception:
        return {"seen": [], "first_run_done": {"posts": False, "news": False}}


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
    rows = list(csv.DictReader(io.StringIO(env("WATCHLIST_CSV"))))
    return [r for r in rows if (r.get("profile_url") or "").startswith("http")]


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


def run_posts(st):
    token = env("APIFY_TOKEN")
    people = watchlist()
    by_url = {norm(p["profile_url"]): p for p in people}
    first = not st["first_run_done"].get("posts")
    new, errors = 0, 0
    for i in range(0, len(people), BATCH):
        batch = people[i:i + BATCH]
        payload = json.dumps({"profiles": [p["profile_url"] for p in batch], "max_posts": POSTS_PER_PROFILE}).encode()
        url = f"https://api.apify.com/v2/acts/{ACTOR}/run-sync-get-dataset-items?token={token}&timeout=280"
        try:
            items = json.loads(http(url, payload, timeout=300))
        except Exception as e:
            errors += 1
            print(f"Batch {i // BATCH + 1} failed:", type(e).__name__)
            continue
        for it in items if isinstance(items, list) else []:
            link = pick(it, "url", "post_url", "postUrl", "share_url", "link")
            if not link or link in st["seen"]:
                continue
            st["seen"].append(link)
            if first:
                continue
            author_url = norm(pick(it, "author.profile_url", "author.url", "author_profile_url", "profile_url", "profileUrl", "input"))
            person = by_url.get(author_url)
            if person is None:  # match by username if the actor returns one
                user = str(pick(it, "author.username", "username", "author_username") or "").lower()
                person = next((p for k, p in by_url.items() if user and k.endswith("/" + user)), None)
            name = person["name"] if person else (pick(it, "author.name", "author_name", "authorName") or "Someone on your list")
            tag = person["persona"] if person else "Watchlist"
            role = person["role"] if person else ""
            text = str(pick(it, "text", "content", "post_text", "postText", "commentary") or "").strip().replace("\n", " ")
            when = pick(it, "posted_at.relative", "posted_at.date", "date", "postedAt", "time") or ""
            msg = f"[{tag}] {name}" + (f" ({role})" if role else "") + f" posted {when}\n\n{text[:500]}{'...' if len(text) > 500 else ''}\n\nComment: {link}"
            send(msg)
            new += 1
    st["first_run_done"]["posts"] = True
    print(f"Posts: {new} new sent, {errors} failed batches, first run: {first}")
    if errors:
        send(f"Tracker note: {errors} LinkedIn batch(es) failed this run. Check the Actions log or your Apify credit.")


def run_news(st):
    path = os.path.join(HERE, "news_queries.txt")
    queries = [q.strip() for q in open(path) if q.strip() and not q.startswith("#")]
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
    if mode in ("posts", "all") and os.environ.get("APIFY_TOKEN"):
        run_posts(st)
    if mode in ("news", "all"):
        run_news(st)
    save_state(st)
    if first_any:
        send(f"Tracker is live. Watching {len(watchlist())} LinkedIn profiles and funding news. Old posts were skipped; you will get only new ones from now on.")


if __name__ == "__main__":
    main()
