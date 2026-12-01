# The Hatch: 108 — Cloudflare Workers + D1 Leaderboard

Lightweight, scales-to-zero global leaderboard API built on **Cloudflare Workers** and **Cloudflare D1** (serverless SQLite).

## Why Cloudflare D1?
- **\$0 idle cost** on Cloudflare's free tier (5 GB storage, 5M row reads/day, 100K writes/day).
- **Indexed SQL leaderboard queries** (`ORDER BY resets DESC, elapsed_seconds DESC`) without KV eventual-consistency issues.
- **Built-in Desert Bus plausibility checks** (verifies elapsed shift duration is physically consistent with completed 104-minute lock cycles) and anonymized per-IP rate limiting.

## Deploy in 5 Commands

```bash
cd leaderboard-worker
npm install
npx wrangler login
npx wrangler d1 create hatch-leaderboard
```

Copy the returned `database_id` into `wrangler.toml`, then apply the schema and deploy:

```bash
npm run db:migrate:remote
npx wrangler secret put RATE_LIMIT_SALT
npm run deploy
```

Wrangler will output your live URL (e.g. `https://hatch-108-leaderboard.<your-subdomain>.workers.dev`).
Paste that URL into **Leaderboard -> Worker URL** inside the game (or set `DEFAULT_WORKER_URL` in `scripts/game_config.gd` before exporting release builds).

## API Reference
- `GET /api/health` — Health check.
- `GET /api/scores?limit=25` — Top scores ordered by resets, then shift duration.
- `POST /api/scores` — Submit `{ name, resets, elapsed_seconds, platform, client_version }`.
