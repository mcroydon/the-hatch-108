import { renderLeaderboardHtml } from "./leaderboard_page";

export interface Env {
  DB: D1Database;
  RATE_LIMIT_SALT?: string;
}

interface ScoreRow {
  id: number;
  name: string;
  resets: number;
  elapsed_seconds: number;
  platform: string;
  client_version: string;
  created_at: string;
}

interface SessionRow {
  id: string;
  started_at_ms: number;
  last_reset_at_ms: number;
  resets_verified: number;
  challenge: string;
  status: string;
  ip_hash: string;
}

interface ResetPayload {
  session_id?: unknown;
  pow_nonce?: unknown;
}

interface SubmitPayload {
  session_id?: unknown;
  name?: unknown;
  pow_nonce?: unknown;
  platform?: unknown;
  client_version?: unknown;
}

// Anti-spam & Desert Bus server-enforced Proof-of-Time constants
// 4 leading hex zeros = 16 bits (~65,536 SHA-256 hashes): ~50-150ms for a legit player, blocks floods
const POW_DIFFICULTY = 4;
const MIN_RESET_INTERVAL_MS = 6210 * 1000; // 104m lock window minus 30s clock-skew grace
const MAX_RESET_INTERVAL_MS = 6600 * 1000; // 108m cycle plus 2m network-retry grace
const MAX_CYCLE_SECONDS = 108 * 60;
const MAX_SESSIONS_PER_HOUR = 30;
const MAX_SUBMISSIONS_PER_HOUR = 10;

const CORS_HEADERS: Record<string, string> = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Methods": "GET, POST, OPTIONS",
  "Access-Control-Allow-Headers": "Content-Type, Accept",
};

function htmlResponse(html: string, status = 200): Response {
  return new Response(html, {
    status,
    headers: {
      "Content-Type": "text/html; charset=utf-8",
      "Cache-Control": "public, max-age=60",
      "X-Content-Type-Options": "nosniff",
      "X-Frame-Options": "SAMEORIGIN",
      "Content-Security-Policy":
        "default-src 'none'; style-src 'unsafe-inline'; script-src 'unsafe-inline'; connect-src 'self'; img-src 'self' data:; base-uri 'none'; form-action 'none'",
    },
  });
}

function jsonResponse(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: {
      "Content-Type": "application/json; charset=utf-8",
      "Cache-Control": "no-store",
      ...CORS_HEADERS,
    },
  });
}

function sanitizeName(raw: unknown): string | null {
  if (typeof raw !== "string") return null;
  const cleaned = raw
    .trim()
    .replace(/[^A-Za-z0-9 _.-]/g, "")
    .trim()
    .slice(0, 16);
  return cleaned.length > 0 ? cleaned : null;
}

function sanitizeShortField(raw: unknown, fallback: string, maxLen: number): string {
  if (typeof raw !== "string") return fallback;
  const cleaned = raw
    .trim()
    .replace(/[^A-Za-z0-9 _.-]/g, "")
    .slice(0, maxLen);
  return cleaned.length > 0 ? cleaned : fallback;
}

function sanitizeToken(raw: unknown, maxLen: number): string | null {
  if (typeof raw !== "string") return null;
  const trimmed = raw.trim();
  if (trimmed.length === 0 || trimmed.length > maxLen) return null;
  if (!/^[A-Za-z0-9_-]+$/.test(trimmed)) return null;
  return trimmed;
}

function randomHex(numBytes: number): string {
  const bytes = new Uint8Array(numBytes);
  crypto.getRandomValues(bytes);
  return Array.from(bytes)
    .map((b) => b.toString(16).padStart(2, "0"))
    .join("");
}

async function sha256Hex(input: string): Promise<string> {
  const data = new TextEncoder().encode(input);
  const digest = await crypto.subtle.digest("SHA-256", data);
  return Array.from(new Uint8Array(digest))
    .map((b) => b.toString(16).padStart(2, "0"))
    .join("");
}

async function verifyPow(input: string, difficulty: number): Promise<boolean> {
  const hex = await sha256Hex(input);
  return hex.startsWith("0".repeat(difficulty));
}

async function hashIp(ip: string, salt: string): Promise<string> {
  const hex = await sha256Hex(`${salt}:${ip}`);
  return hex.slice(0, 24);
}

export default {
  async fetch(request: Request, env: Env): Promise<Response> {
    if (request.method === "OPTIONS") {
      return new Response(null, { status: 204, headers: CORS_HEADERS });
    }

    const url = new URL(request.url);

    if (
      (request.method === "GET" || request.method === "HEAD") &&
      (url.pathname === "/" || url.pathname === "/index.html")
    ) {
      const resp = htmlResponse(renderLeaderboardHtml());
      return request.method === "HEAD" ? new Response(null, { status: resp.status, headers: resp.headers }) : resp;
    }

    if (request.method === "GET" && url.pathname === "/api/health") {
      return jsonResponse({
        ok: true,
        service: "hatch-108-leaderboard",
        pow_difficulty: POW_DIFFICULTY,
      });
    }

    if (request.method === "GET" && url.pathname === "/api/scores") {
      return handleGetScores(url, env);
    }

    if (request.method === "POST" && url.pathname === "/api/sessions/start") {
      return handleSessionStart(request, env);
    }

    if (request.method === "POST" && url.pathname === "/api/sessions/reset") {
      return handleSessionReset(request, env);
    }

    if (request.method === "POST" && url.pathname === "/api/scores") {
      return handlePostScore(request, env);
    }

    return jsonResponse({ error: "Not found" }, 404);
  },
};

async function handleGetScores(url: URL, env: Env): Promise<Response> {
  const rawLimit = Number.parseInt(url.searchParams.get("limit") ?? "25", 10);
  const limit = Number.isFinite(rawLimit) ? Math.min(100, Math.max(1, rawLimit)) : 25;

  const { results } = await env.DB.prepare(
    `SELECT id, name, resets, elapsed_seconds, platform, client_version, created_at
     FROM scores
     ORDER BY resets DESC, elapsed_seconds DESC, created_at ASC
     LIMIT ?1`
  )
    .bind(limit)
    .all<ScoreRow>();

  return jsonResponse({ scores: results ?? [] });
}

async function handleSessionStart(request: Request, env: Env): Promise<Response> {
  const clientIp = request.headers.get("CF-Connecting-IP") ?? "local";
  const ipHash = await hashIp(clientIp, env.RATE_LIMIT_SALT ?? "hatch-108");

  const recent = await env.DB.prepare(
    `SELECT COUNT(*) AS cnt
     FROM shift_sessions
     WHERE ip_hash = ?1
       AND created_at >= strftime('%Y-%m-%dT%H:%M:%SZ', 'now', '-1 hour')`
  )
    .bind(ipHash)
    .first<{ cnt: number }>();

  if ((recent?.cnt ?? 0) >= MAX_SESSIONS_PER_HOUR) {
    return jsonResponse({ error: "Too many shifts started recently. Try again later." }, 429);
  }

  const sessionId = crypto.randomUUID();
  const challenge = randomHex(16);
  const nowMs = Date.now();

  await env.DB.prepare(
    `INSERT INTO shift_sessions (id, started_at_ms, last_reset_at_ms, resets_verified, challenge, status, ip_hash)
     VALUES (?1, ?2, ?2, 0, ?3, 'active', ?4)`
  )
    .bind(sessionId, nowMs, challenge, ipHash)
    .run();

  return jsonResponse(
    {
      ok: true,
      session_id: sessionId,
      challenge,
      pow_difficulty: POW_DIFFICULTY,
    },
    201
  );
}

async function handleSessionReset(request: Request, env: Env): Promise<Response> {
  let payload: ResetPayload;
  try {
    payload = (await request.json()) as ResetPayload;
  } catch {
    return jsonResponse({ error: "Invalid JSON body" }, 400);
  }

  const sessionId = sanitizeToken(payload.session_id, 64);
  const powNonce = sanitizeToken(payload.pow_nonce, 40);
  if (!sessionId || !powNonce) {
    return jsonResponse({ error: "Missing session_id or pow_nonce" }, 400);
  }

  const session = await env.DB.prepare(
    `SELECT id, started_at_ms, last_reset_at_ms, resets_verified, challenge, status, ip_hash
     FROM shift_sessions
     WHERE id = ?1`
  )
    .bind(sessionId)
    .first<SessionRow>();

  if (!session || session.status !== "active") {
    return jsonResponse({ error: "Invalid or inactive shift session" }, 404);
  }

  const nextResetNum = session.resets_verified + 1;
  const powInput = `${session.id}:reset:${nextResetNum}:${session.challenge}:${powNonce}`;
  if (!(await verifyPow(powInput, POW_DIFFICULTY))) {
    return jsonResponse({ error: "Invalid proof-of-work hash" }, 403);
  }

  const nowMs = Date.now();
  const elapsedMs = nowMs - session.last_reset_at_ms;
  if (elapsedMs < MIN_RESET_INTERVAL_MS) {
    return jsonResponse(
      { error: "Reset arrived before the real-time 104-minute lock window elapsed" },
      422
    );
  }
  if (elapsedMs > MAX_RESET_INTERVAL_MS) {
    await env.DB.prepare(`UPDATE shift_sessions SET status = 'expired' WHERE id = ?1`)
      .bind(session.id)
      .run();
    return jsonResponse({ error: "Shift session expired past the 108-minute deadline" }, 410);
  }

  const nextChallenge = randomHex(16);
  const update = await env.DB.prepare(
    `UPDATE shift_sessions
     SET resets_verified = ?1, last_reset_at_ms = ?2, challenge = ?3
     WHERE id = ?4 AND status = 'active' AND resets_verified = ?5`
  )
    .bind(nextResetNum, nowMs, nextChallenge, session.id, session.resets_verified)
    .run();

  if (!update.meta.changes) {
    return jsonResponse({ error: "Session state conflict; retry ignored" }, 409);
  }

  return jsonResponse({
    ok: true,
    challenge: nextChallenge,
    pow_difficulty: POW_DIFFICULTY,
  });
}

async function handlePostScore(request: Request, env: Env): Promise<Response> {
  let payload: SubmitPayload;
  try {
    payload = (await request.json()) as SubmitPayload;
  } catch {
    return jsonResponse({ error: "Invalid JSON body" }, 400);
  }

  const sessionId = sanitizeToken(payload.session_id, 64);
  const powNonce = sanitizeToken(payload.pow_nonce, 40);
  const name = sanitizeName(payload.name);

  if (!sessionId || !powNonce) {
    return jsonResponse({ error: "Verified shift session and proof-of-work are required" }, 400);
  }
  if (!name) {
    return jsonResponse({ error: "Callsign must be 1-16 alphanumeric characters" }, 400);
  }

  const session = await env.DB.prepare(
    `SELECT id, started_at_ms, last_reset_at_ms, resets_verified, challenge, status, ip_hash
     FROM shift_sessions
     WHERE id = ?1`
  )
    .bind(sessionId)
    .first<SessionRow>();

  if (!session || session.status !== "active") {
    return jsonResponse({ error: "Shift session is invalid or already submitted" }, 404);
  }

  if (session.resets_verified < 1) {
    return jsonResponse(
      { error: "At least 1 server-verified timer reset is required for the leaderboard" },
      400
    );
  }

  const powInput = `${session.id}:submit:${name}:${session.challenge}:${powNonce}`;
  if (!(await verifyPow(powInput, POW_DIFFICULTY))) {
    return jsonResponse({ error: "Invalid proof-of-work hash" }, 403);
  }

  const clientIp = request.headers.get("CF-Connecting-IP") ?? "local";
  const ipHash = await hashIp(clientIp, env.RATE_LIMIT_SALT ?? "hatch-108");

  const recent = await env.DB.prepare(
    `SELECT COUNT(*) AS cnt
     FROM scores
     WHERE ip_hash = ?1
       AND created_at >= strftime('%Y-%m-%dT%H:%M:%SZ', 'now', '-1 hour')`
  )
    .bind(ipHash)
    .first<{ cnt: number }>();

  if ((recent?.cnt ?? 0) >= MAX_SUBMISSIONS_PER_HOUR) {
    return jsonResponse({ error: "Rate limit exceeded. Try again later." }, 429);
  }

  // Atomically consume the session so it can never be replayed
  const consume = await env.DB.prepare(
    `UPDATE shift_sessions SET status = 'submitted' WHERE id = ?1 AND status = 'active'`
  )
    .bind(session.id)
    .run();

  if (!consume.meta.changes) {
    return jsonResponse({ error: "Shift session has already been submitted" }, 409);
  }

  // Derive duration strictly from server timestamps (capped at 108m after the final verified reset)
  const nowMs = Date.now();
  const maxValidEndMs = session.last_reset_at_ms + MAX_CYCLE_SECONDS * 1000;
  const effectiveEndMs = Math.min(nowMs, maxValidEndMs);
  const elapsedSeconds = Math.max(
    session.resets_verified * 6240,
    Math.round((effectiveEndMs - session.started_at_ms) / 1000)
  );

  const platform = sanitizeShortField(payload.platform, "Unknown", 16);
  const clientVersion = sanitizeShortField(payload.client_version, "1.0.1", 16);

  const insertResult = await env.DB.prepare(
    `INSERT INTO scores (name, resets, elapsed_seconds, platform, client_version, ip_hash)
     VALUES (?1, ?2, ?3, ?4, ?5, ?6)`
  )
    .bind(name, session.resets_verified, elapsedSeconds, platform, clientVersion, ipHash)
    .run();

  const rankRow = await env.DB.prepare(
    `SELECT COUNT(*) + 1 AS rank
     FROM scores
     WHERE resets > ?1 OR (resets = ?1 AND elapsed_seconds > ?2)`
  )
    .bind(session.resets_verified, elapsedSeconds)
    .first<{ rank: number }>();

  return jsonResponse(
    {
      ok: true,
      id: insertResult.meta.last_row_id,
      rank: rankRow?.rank ?? 1,
      resets: session.resets_verified,
      elapsed_seconds: elapsedSeconds,
    },
    201
  );
}
