"""Reads commands posted in the Telegram channel and carries them out.

Runs every 5 minutes in GitHub Actions. Only messages from TELEGRAM_CHAT_ID count.
Changes made here live in the tracker state (Actions cache), on top of the WATCHLIST_CSV secret.
"""
import datetime, json, os, re, sys, urllib.parse

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import track

PERSONAS = {
    "founders": "Founders", "founder": "Founders",
    "execs": "Executives", "exec": "Executives", "executives": "Executives",
    "speakers": "Speakers", "speaker": "Speakers",
    "cds": "Creative directors", "cd": "Creative directors", "creative": "Creative directors",
}

HELP = """Commands (I check every 5 minutes):

/run - check LinkedIn posts and news now
/run posts - LinkedIn posts only
/run news - funding news only

/add <linkedin link> <persona> <Name> | <role>
  persona: founders, execs, speakers, cds
  example: /add https://www.linkedin.com/in/rayan-nawawi founders Rayan Nawawi | Founder, Nawawi Studio
/remove <linkedin link or username>
/list - everyone you track
/backup - the full list as CSV, to paste into the WATCHLIST_CSV secret

/addsearch <words> - add a Google News search
/removesearch <words>
/searches - all news searches

/status - what is tracked and when it last ran
/help - this list"""


def get_updates(offset):
    token = track.env("TELEGRAM_BOT_TOKEN")
    q = urllib.parse.urlencode({"offset": offset, "timeout": 0, "allowed_updates": json.dumps(["channel_post", "message"])})
    return json.loads(track.http(f"https://api.telegram.org/bot{token}/getUpdates?{q}")).get("result", [])


def send_long(text):
    while text:
        cut = text[:3900].rfind("\n") if len(text) > 3900 else len(text)
        cut = cut if cut > 0 else 3900
        track.send(text[:cut])
        text = text[cut:].lstrip("\n")


def cmd_add(st, arg):
    m = re.match(r"(\S*linkedin\.com/in/[^\s/?]+)/?\S*\s+(\w+)\s+(.+)", arg)
    if not m or m.group(2).lower() not in PERSONAS:
        return "Format: /add <linkedin link> <founders|execs|speakers|cds> <Name> | <role>"
    url = m.group(1)
    url = url if url.startswith("http") else "https://" + url
    name, _, role = m.group(3).partition("|")
    row = {"persona": PERSONAS[m.group(2).lower()], "name": name.strip(), "role": role.strip(), "profile_url": url}
    sl = track.slug(url)
    st["added"] = [r for r in st.get("added", []) if track.slug(r["profile_url"]) != sl] + [row]
    st["removed"] = [x for x in st.get("removed", []) if x != sl]
    return f"Added {row['name']} ({row['persona']}). Now tracking {len(track.watchlist())} people."


def cmd_remove(st, arg):
    sl = track.slug(arg.strip()) if "/in/" in arg else arg.strip().lower().strip("/")
    if not sl:
        return "Format: /remove <linkedin link or username>"
    found = [p for p in track.watchlist() if track.slug(p["profile_url"]) == sl]
    if not found:
        return f"{sl} is not on the list."
    st.setdefault("removed", []).append(sl)
    st["added"] = [r for r in st.get("added", []) if track.slug(r["profile_url"]) != sl]
    return f"Removed {found[0]['name']}. Now tracking {len(track.watchlist())} people."


def cmd_list():
    people = track.watchlist()
    groups = {}
    for p in people:
        groups.setdefault(p["persona"], []).append(f"- {p['name']}" + (f", {p['role']}" if p.get("role") else ""))
    return f"Tracking {len(people)} people\n\n" + "\n\n".join(f"{k} ({len(v)})\n" + "\n".join(v) for k, v in groups.items())


def cmd_backup():
    lines = ["persona,name,role,profile_url"]
    for p in track.watchlist():
        lines.append(",".join('"' + str(p.get(k, "")).replace('"', "'") + '"' for k in ("persona", "name", "role", "profile_url")))
    return "Full list. To make it permanent, paste it into the WATCHLIST_CSV secret on GitHub:\n\n" + "\n".join(lines)


def handle(st, text):
    word, _, arg = text.strip().partition(" ")
    cmd = word.split("@")[0].lower()
    arg = arg.strip()
    if cmd == "/run":
        mode = arg.lower() if arg.lower() in ("posts", "news", "all") else "all"
        track.send(f"Running {mode} now...")
        if mode in ("posts", "all"):
            track.run_posts(st)
        if mode in ("news", "all"):
            track.run_news(st)
        return "Run finished. New items, if any, are above."
    if cmd == "/add":
        return cmd_add(st, arg)
    if cmd == "/remove":
        return cmd_remove(st, arg)
    if cmd == "/list":
        return cmd_list()
    if cmd == "/backup":
        return cmd_backup()
    if cmd == "/addsearch" and arg:
        st["news_added"] = [q for q in st.get("news_added", []) if q.lower() != arg.lower()] + [arg]
        st["news_removed"] = [q for q in st.get("news_removed", []) if q.lower() != arg.lower()]
        return f"Added news search: {arg}"
    if cmd == "/removesearch" and arg:
        st.setdefault("news_removed", []).append(arg)
        st["news_added"] = [q for q in st.get("news_added", []) if q.lower() != arg.lower()]
        return f"Removed news search: {arg}"
    if cmd == "/searches":
        return "News searches:\n" + "\n".join(f"- {q}" for q in track.news_queries())
    if cmd == "/status":
        return (f"Tracking {len(track.watchlist())} people and {len(track.news_queries())} news searches.\n"
                f"Automatic runs: 07:00 and 19:00 Egypt time. Items seen so far: {len(st.get('seen', []))}.")
    if cmd in ("/help", "/start"):
        return HELP
    return "I did not understand that. Send /help for the commands."


def auto_slot(now=None):
    """The scheduled run due now: 05:00 and 17:00 UTC (07:00 and 19:00 Egypt)."""
    now = now or datetime.datetime.now(datetime.timezone.utc)
    if now.hour >= 17:
        return now.strftime("%Y-%m-%d") + "-pm"
    if now.hour >= 5:
        return now.strftime("%Y-%m-%d") + "-am"
    return (now - datetime.timedelta(days=1)).strftime("%Y-%m-%d") + "-pm"


def main():
    chat = str(track.env("TELEGRAM_CHAT_ID"))
    st = track.load_state()
    offset = st.get("tg_offset", 0)
    updates = get_updates(offset)
    done = 0
    for u in updates:
        st["tg_offset"] = u["update_id"] + 1
        msg = u.get("channel_post") or u.get("message") or {}
        text = (msg.get("text") or "").strip()
        if str(msg.get("chat", {}).get("id")) != chat or not text.startswith("/"):
            continue  # ignore other chats and normal posts
        try:
            reply = handle(st, text)
        except Exception as e:
            reply = f"That command failed: {type(e).__name__}. Try again or send /help."
        track.save_state(st)  # save after each command
        send_long(reply)
        done += 1
    slot = auto_slot()
    if st.get("last_auto") != slot:
        first_any = not any(st.get("first_run_done", {}).values())
        st["last_auto"] = slot
        track.save_state(st)
        if os.environ.get("GEMINI_API_KEY"):
            track.run_posts(st)
        track.run_news(st)
        if first_any:
            track.send(f"Tracker is live. Watching {len(track.watchlist())} LinkedIn profiles and funding news. "
                       "Old posts were skipped; you will get only new ones from now on. Send /help for commands.")
    track.save_state(st)
    print(f"Commands handled: {done}")


if __name__ == "__main__":
    main()
