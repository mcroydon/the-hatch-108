# The Hatch: 108 — Cloudflare Workers + D1 Leaderboard

Lightweight, scales-to-zero global leaderboard API built on **Cloudflare Workers** and **Cloudflare D1** (serverless SQLite).

## Anti-Spam & Integrity Design (MIT Open-Source Safe)
Because **THE HATCH: 108** is open source under the MIT License, leaderboard protection never relies on hidden client secrets. Instead it combines:
1. **Server-Verified Proof-of-Time (`shift_sessions` table):** Starting a ranked shift creates a session timestamped by Cloudflare's server clock. Every reset request must arrive **103.5–110 real wall-clock minutes** after the previous cycle—spoofing resets in seconds is impossible.
2. **Chained Server Challenges + SHA-256 Proof-of-Work:** Each reset and final score submission requires a valid 16-bit SHA-256 PoW nonce bound to the unpredictable server challenge (`4` leading hex zeros), thwarting automated flood spam.
3. **Single-Use Atomic Consumption & Minimum Reset Gate:** `POST /api/scores` requires at least `1` server-verified reset, derives elapsed duration strictly from server timestamps, and atomically marks the session `submitted` so it cannot be replayed.
4. **Anonymized Per-IP Rate Limiting:** Tracks salted SHA-256 IP hashes (never raw IPs) to cap session creation and score submissions per hour.

## Endpoints
- `GET /` — Public in-world Station 03 CRT HTML leaderboard powered by `/api/scores`.
- `GET /api/health` — Health check and current `pow_difficulty`.
- `GET /api/scores?limit=25` — Top verified shifts ordered by resets, then duration.
- `POST /api/sessions/start` — Begin a server-tracked shift session (`{ session_id, challenge, pow_difficulty }`).
- `POST /api/sessions/reset` — Submit `{ session_id, pow_nonce }` on a `004:00` reset; verifies PoW + real-time elapsed interval and rotates `challenge`.
- `POST /api/scores` — Submit `{ session_id, name, pow_nonce, platform, client_version }` after System Failure; consumes the session and records the verified shift.

## Deploy / Migrate
```bash
cd leaderboard-worker
npm install
npx wrangler login
npx wrangler d1 create hatch-leaderboard
# Paste database_id into wrangler.toml, then:
npm run db:migrate:remote
npx wrangler secret put RATE_LIMIT_SALT
npm run deploy
```
