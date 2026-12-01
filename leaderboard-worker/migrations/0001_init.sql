-- Cloudflare D1 SQLite schema for The Hatch: 108 Global Leaderboard
CREATE TABLE IF NOT EXISTS scores (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  name TEXT NOT NULL,
  resets INTEGER NOT NULL CHECK (resets >= 0),
  elapsed_seconds INTEGER NOT NULL CHECK (elapsed_seconds >= 0),
  platform TEXT NOT NULL DEFAULT 'Unknown',
  client_version TEXT NOT NULL DEFAULT '1.0.0',
  ip_hash TEXT NOT NULL DEFAULT '',
  created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%SZ', 'now'))
);

-- Covering index for instant top-N leaderboard queries ordered by resets DESC, then shift endurance DESC
CREATE INDEX IF NOT EXISTS idx_scores_rank
  ON scores (resets DESC, elapsed_seconds DESC, created_at ASC);

-- Index for lightweight per-IP-hash sliding-window rate limiting
CREATE INDEX IF NOT EXISTS idx_scores_rate_limit
  ON scores (ip_hash, created_at DESC);
