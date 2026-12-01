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

interface SubmitPayload {
  name?: unknown;
  resets?: unknown;
  elapsed_seconds?: unknown;
  platform?: unknown;
  client_version?: unknown;
}

// Minimum real-time seconds required per completed reset (104-minute lock window minus small clock-drift grace)
const MIN_SECONDS_PER_RESET = 6200;
const MAX_RESETS = 10000;
const MAX_SUBMISSIONS_PER_HOUR = 10;

const CORS_HEADERS: Record<string, string> = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Methods": "GET, POST, OPTIONS",
  "Access-Control-Allow-Headers": "Content-Type, Accept",
};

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

async function hashIp(ip: string, salt: string): Promise<string> {
  const data = new TextEncoder().encode(`${salt}:${ip}`);
  const digest = await crypto.subtle.digest("SHA-256", data);
  return Array.from(new Uint8Array(digest))
    .slice(0, 12)
    .map((b) => b.toString(16).padStart(2, "0"))
    .join("");
}

export default {
  async fetch(request: Request, env: Env): Promise<Response> {
    if (request.method === "OPTIONS") {
      return new Response(null, { status: 204, headers: CORS_HEADERS });
    }

    const url = new URL(request.url);

    if (request.method === "GET" && url.pathname === "/api/health") {
      return jsonResponse({ ok: true, service: "hatch-108-leaderboard" });
    }

    if (request.method === "GET" && url.pathname === "/api/scores") {
      return handleGetScores(url, env);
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

async function handlePostScore(request: Request, env: Env): Promise<Response> {
  let payload: SubmitPayload;
  try {
    payload = (await request.json()) as SubmitPayload;
  } catch {
    return jsonResponse({ error: "Invalid JSON body" }, 400);
  }

  const name = sanitizeName(payload.name);
  if (!name) {
    return jsonResponse({ error: "Callsign must be 1-16 alphanumeric characters" }, 400);
  }

  const resets = Number(payload.resets);
  const elapsedSeconds = Number(payload.elapsed_seconds);

  if (!Number.isInteger(resets) || resets < 1 || resets > MAX_RESETS) {
    return jsonResponse(
      { error: "At least 1 completed timer reset is required for the leaderboard" },
      400
    );
  }
  if (!Number.isInteger(elapsedSeconds) || elapsedSeconds < 0 || elapsedSeconds > 60 * 60 * 24 * 365) {
    return jsonResponse({ error: "Invalid shift duration" }, 400);
  }
  // Enforce Desert Bus physics: each reset requires waiting through the 104-minute lock window
  if (elapsedSeconds < resets * MIN_SECONDS_PER_RESET) {
    return jsonResponse({ error: "Shift duration is inconsistent with reset count" }, 422);
  }

  const platform = sanitizeShortField(payload.platform, "Unknown", 16);
  const clientVersion = sanitizeShortField(payload.client_version, "1.0.0", 16);

  const clientIp = request.headers.get("CF-Connecting-IP") ?? "local";
  const ipHash = await hashIp(clientIp, env.RATE_LIMIT_SALT ?? "hatch-108");

  // Sliding 1-hour rate limit per anonymized IP hash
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

  const insertResult = await env.DB.prepare(
    `INSERT INTO scores (name, resets, elapsed_seconds, platform, client_version, ip_hash)
     VALUES (?1, ?2, ?3, ?4, ?5, ?6)`
  )
    .bind(name, resets, elapsedSeconds, platform, clientVersion, ipHash)
    .run();

  const rankRow = await env.DB.prepare(
    `SELECT COUNT(*) + 1 AS rank
     FROM scores
     WHERE resets > ?1 OR (resets = ?1 AND elapsed_seconds > ?2)`
  )
    .bind(resets, elapsedSeconds)
    .first<{ rank: number }>();

  return jsonResponse(
    {
      ok: true,
      id: insertResult.meta.last_row_id,
      rank: rankRow?.rank ?? 1,
    },
    201
  );
}
