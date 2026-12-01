-- Server-verified shift sessions for Proof-of-Time + chained SHA-256 Proof-of-Work anti-spam
CREATE TABLE IF NOT EXISTS shift_sessions (
  id TEXT PRIMARY KEY,
  started_at_ms INTEGER NOT NULL,
  last_reset_at_ms INTEGER NOT NULL,
  resets_verified INTEGER NOT NULL DEFAULT 0 CHECK (resets_verified >= 0),
  challenge TEXT NOT NULL,
  status TEXT NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'submitted', 'expired')),
  ip_hash TEXT NOT NULL DEFAULT '',
  created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%SZ', 'now'))
);

CREATE INDEX IF NOT EXISTS idx_sessions_ip_created
  ON shift_sessions (ip_hash, created_at DESC);
