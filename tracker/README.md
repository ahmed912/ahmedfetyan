# LinkedIn tracker

Sends new LinkedIn posts from the people on your watchlist, plus funding and event news, to a Telegram channel.

- Posts: Sun and Wed 07:00 Egypt time, via Apify (free $5 a month covers about 36 profiles twice a week).
- Triggers: daily 06:30 Egypt time, via Google News (free).
- First run sends nothing old, only a "Tracker is live" message.

## One-time setup (about 15 minutes, all free)
1. Telegram: message @BotFather, send /newbot, copy the bot token.
2. Create a private Telegram channel. Add the bot as admin. Get the channel ID by forwarding a channel post to @userinfobot (starts with -100).
3. Apify: sign up free at apify.com, copy the API token from Settings > Integrations.
4. GitHub: Settings > Secrets and variables > Actions > New repository secret. Add:
   - TELEGRAM_BOT_TOKEN
   - TELEGRAM_CHAT_ID
   - APIFY_TOKEN
   - WATCHLIST_CSV: paste the whole watchlist CSV (columns persona,name,role,profile_url).
5. The schedule runs only from the default branch, so merge this branch into it.
6. Actions tab > LinkedIn tracker > Run workflow, to start it now.

## Change who you track
Edit the WATCHLIST_CSV secret. The watchlist stays in a secret because this repository is public.

## Change news searches
Edit tracker/news_queries.txt, one search per line.
