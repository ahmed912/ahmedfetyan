# LinkedIn tracker

Sends new LinkedIn posts from the people on your watchlist, plus funding and event news, to a Telegram channel.

- Twice a day, 07:00 and 19:00 Egypt time. Everything is free.
- Each post comes with a suggested comment in your voice. Edit it, then post it.
- Posts: Gemini (free API key) searches Google for each person's new LinkedIn posts. It finds posts Google has indexed, usually within 1 to 3 days, not every post.
- Triggers: Google News searches for new raises and events.
- For instant and complete alerts, also open each profile on LinkedIn, Follow, and tap the bell.
- First run sends nothing old, only a "Tracker is live" message.

## One-time setup (about 15 minutes, all free)
1. Telegram: message @BotFather, send /newbot, copy the bot token.
2. Create a private Telegram channel. Add the bot as admin. Get the channel ID by forwarding a channel post to @userinfobot (starts with -100).
3. Gemini: open aistudio.google.com, Get API key, Create API key (free, no card).
4. GitHub: Settings > Secrets and variables > Actions > New repository secret. Add:
   - TELEGRAM_BOT_TOKEN
   - TELEGRAM_CHAT_ID
   - GEMINI_API_KEY
   - WATCHLIST_CSV: paste the whole watchlist CSV (columns persona,name,role,profile_url).
5. The schedule runs only from the default branch, so merge this branch into it.
6. Actions tab > LinkedIn tracker > Run workflow, to start it now.

## Change who you track
Edit the WATCHLIST_CSV secret. The watchlist stays in a secret because this repository is public.

## Change news searches
Edit tracker/news_queries.txt, one search per line.

## Telegram commands
Post a command in your channel. A GitHub job checks every 5 minutes, so replies take 5 to 15 minutes.
The same job does the automatic runs at 07:00 and 19:00 Egypt time.
Send /help in the channel for the full list: /run, /add, /remove, /list, /backup, /addsearch, /removesearch, /searches, /status.
People added from Telegram live in the tracker state. Send /backup now and then and paste it into WATCHLIST_CSV to make them permanent.
