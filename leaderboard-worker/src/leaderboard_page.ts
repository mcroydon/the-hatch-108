export function renderLeaderboardHtml(): string {
  return `<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1" />
  <title>STATION 03 // THE HATCH: 108 — Global Endurance Ledger</title>
  <meta name="description" content="Station 03 real-time global shift endurance leaderboard for THE HATCH: 108." />
  <style>
    :root {
      --bg-concrete: #141716;
      --bezel-outer: #7f7c6e;
      --bezel-mid: #a39f8e;
      --bezel-inner: #2a2c26;
      --crt-bg: #040d06;
      --crt-glow: #0b2410;
      --p39-bright: #4cff78;
      --p39-med: #29c94e;
      --p39-dim: #176b2c;
      --p39-muted: #1b5128;
      --alert-red: #ff473a;
      --mono: "IBM Plex Mono", "Menlo", "Consolas", "Liberation Mono", "DejaVu Sans Mono", "Courier New", monospace;
    }

    * {
      box-sizing: border-box;
    }

    html, body {
      margin: 0;
      padding: 0;
      min-height: 100%;
      background:
        radial-gradient(ellipse at 50% 0%, rgba(54, 72, 60, 0.25) 0%, rgba(16, 19, 18, 0.96) 65%),
        repeating-linear-gradient(
          90deg,
          rgba(255, 255, 255, 0.012) 0px,
          rgba(255, 255, 255, 0.012) 1px,
          transparent 1px,
          transparent 96px
        ),
        var(--bg-concrete);
      color: var(--p39-med);
      font-family: var(--mono);
      -webkit-font-smoothing: antialiased;
    }

    .bunker-frame {
      max-width: 980px;
      margin: 0 auto;
      padding: 24px 16px 40px;
    }

    /* Classic physical beige 1979 CRT monitor housing */
    .monitor-casing {
      background: linear-gradient(180deg, #b6b2a1 0%, #9b9786 55%, #848070 100%);
      border-radius: 18px;
      padding: 20px 22px 24px;
      box-shadow:
        inset 0 2px 2px rgba(255, 255, 245, 0.55),
        inset 0 -3px 6px rgba(30, 28, 22, 0.55),
        0 24px 60px rgba(0, 0, 0, 0.72),
        0 0 90px rgba(40, 220, 88, 0.08);
      border: 2px solid #59564b;
    }

    .monitor-top-bar {
      display: flex;
      align-items: center;
      justify-content: space-between;
      margin-bottom: 12px;
      padding: 0 4px;
      color: #2f2e28;
      font-size: 11px;
      font-weight: 700;
      letter-spacing: 0.12em;
      text-transform: uppercase;
    }

    .power-led {
      display: inline-flex;
      align-items: center;
      gap: 7px;
    }

    .led-dot {
      width: 9px;
      height: 9px;
      border-radius: 50%;
      background: #3bff68;
      box-shadow: 0 0 8px #3bff68, inset 0 1px 2px rgba(255, 255, 255, 0.7);
    }

    .crt-recess {
      background: #171915;
      border-radius: 14px;
      padding: 12px;
      box-shadow:
        inset 0 5px 14px rgba(0, 0, 0, 0.9),
        inset 0 -2px 4px rgba(255, 255, 255, 0.12);
    }

    .crt-screen {
      position: relative;
      background: radial-gradient(ellipse at 50% 42%, var(--crt-glow) 0%, var(--crt-bg) 78%);
      border-radius: 10px;
      padding: 24px 26px 22px;
      min-height: 540px;
      overflow: hidden;
      border: 1px solid #12331b;
      box-shadow: inset 0 0 48px rgba(0, 0, 0, 0.78);
    }

    /* Optional subtle CRT scanline overlay */
    .crt-screen::after {
      content: "";
      position: absolute;
      inset: 0;
      pointer-events: none;
      background:
        repeating-linear-gradient(
          to bottom,
          rgba(0, 0, 0, 0.0) 0px,
          rgba(0, 0, 0, 0.0) 2px,
          rgba(0, 0, 0, 0.22) 3px,
          rgba(0, 0, 0, 0.22) 4px
        ),
        radial-gradient(ellipse at 25% 15%, rgba(160, 255, 190, 0.045) 0%, transparent 45%);
      transition: opacity 0.2s ease;
    }

    body.no-scanlines .crt-screen::after {
      opacity: 0;
    }

    .crt-content {
      position: relative;
      z-index: 1;
    }

    .term-header {
      border-bottom: 1px solid var(--p39-dim);
      padding-bottom: 14px;
      margin-bottom: 16px;
    }

    .station-tag {
      font-size: 12px;
      letter-spacing: 0.16em;
      color: var(--p39-dim);
      margin-bottom: 4px;
    }

    .title-row {
      display: flex;
      flex-wrap: wrap;
      align-items: baseline;
      justify-content: space-between;
      gap: 10px;
    }

    h1 {
      margin: 0;
      font-size: clamp(20px, 3.2vw, 28px);
      letter-spacing: 0.06em;
      color: var(--p39-bright);
      text-shadow: 0 0 12px rgba(76, 255, 120, 0.45);
      font-weight: 700;
    }

    .cursor {
      display: inline-block;
      width: 0.62em;
      height: 0.95em;
      background: var(--p39-bright);
      vertical-align: -0.1em;
      margin-left: 6px;
      box-shadow: 0 0 8px rgba(76, 255, 120, 0.7);
      animation: blink 1.05s steps(1) infinite;
    }

    @keyframes blink {
      0%, 49% { opacity: 1; }
      50%, 100% { opacity: 0; }
    }

    .meta-strip {
      display: flex;
      flex-wrap: wrap;
      justify-content: space-between;
      align-items: center;
      gap: 10px;
      margin-top: 10px;
      font-size: 12px;
      color: var(--p39-med);
    }

    .controls {
      display: flex;
      flex-wrap: wrap;
      gap: 8px;
    }

    .term-btn, a.term-btn {
      appearance: none;
      background: rgba(14, 52, 22, 0.55);
      color: var(--p39-bright);
      border: 1px solid var(--p39-med);
      padding: 5px 11px;
      font-family: var(--mono);
      font-size: 12px;
      font-weight: 700;
      letter-spacing: 0.06em;
      text-transform: uppercase;
      text-decoration: none;
      cursor: pointer;
      transition: background 0.12s ease, color 0.12s ease, box-shadow 0.12s ease;
    }

    .term-btn:hover, a.term-btn:hover {
      background: var(--p39-bright);
      color: #031206;
      box-shadow: 0 0 14px rgba(76, 255, 120, 0.5);
    }

    .term-btn:disabled {
      opacity: 0.5;
      cursor: wait;
    }

    .stats-grid {
      display: grid;
      grid-template-columns: repeat(3, minmax(0, 1fr));
      gap: 10px;
      margin-bottom: 18px;
    }

    .stat-box {
      border: 1px solid var(--p39-muted);
      background: rgba(8, 28, 12, 0.55);
      padding: 10px 12px;
    }

    .stat-label {
      font-size: 11px;
      letter-spacing: 0.12em;
      color: var(--p39-dim);
      margin-bottom: 4px;
    }

    .stat-value {
      font-size: 20px;
      font-weight: 700;
      color: var(--p39-bright);
      text-shadow: 0 0 8px rgba(76, 255, 120, 0.35);
    }

    .table-wrap {
      overflow-x: auto;
      border: 1px solid var(--p39-muted);
      background: rgba(3, 12, 5, 0.6);
    }

    table {
      width: 100%;
      border-collapse: collapse;
      font-size: 13px;
    }

    thead th {
      text-align: left;
      padding: 10px 12px;
      font-size: 11px;
      letter-spacing: 0.14em;
      color: var(--p39-bright);
      border-bottom: 1px solid var(--p39-dim);
      background: rgba(18, 60, 26, 0.38);
      white-space: nowrap;
    }

    tbody td {
      padding: 9px 12px;
      border-bottom: 1px solid rgba(23, 107, 44, 0.28);
      white-space: nowrap;
    }

    tbody tr:last-child td {
      border-bottom: none;
    }

    tbody tr:hover {
      background: rgba(41, 201, 78, 0.10);
    }

    tr.top-rank td {
      color: var(--p39-bright);
      text-shadow: 0 0 8px rgba(76, 255, 120, 0.28);
    }

    .num {
      text-align: right;
      font-variant-numeric: tabular-nums;
    }

    .muted {
      color: var(--p39-dim);
    }

    .state-panel {
      padding: 36px 20px;
      text-align: center;
      line-height: 1.7;
    }

    .state-title {
      color: var(--p39-bright);
      font-size: 15px;
      font-weight: 700;
      letter-spacing: 0.08em;
      margin-bottom: 8px;
    }

    .state-error {
      color: var(--alert-red);
      text-shadow: 0 0 10px rgba(255, 71, 58, 0.4);
    }

    .cta-row {
      margin-top: 18px;
      display: flex;
      justify-content: center;
      gap: 12px;
      flex-wrap: wrap;
    }

    .term-footer {
      margin-top: 18px;
      padding-top: 12px;
      border-top: 1px solid var(--p39-muted);
      display: flex;
      flex-wrap: wrap;
      justify-content: space-between;
      gap: 10px;
      font-size: 11px;
      color: var(--p39-dim);
    }

    .term-footer a {
      color: var(--p39-med);
      text-decoration: underline;
    }

    .term-footer a:hover {
      color: var(--p39-bright);
    }

    .disclaimer {
      margin-top: 14px;
      font-size: 11px;
      line-height: 1.5;
      color: #6b726c;
      text-align: center;
      padding: 0 8px;
    }

    @media (max-width: 680px) {
      .monitor-casing { padding: 12px; border-radius: 12px; }
      .crt-recess { padding: 8px; }
      .crt-screen { padding: 16px 14px; }
      .stats-grid { grid-template-columns: 1fr; }
      .hide-sm { display: none; }
    }
  </style>
</head>
<body>
  <main class="bunker-frame">
    <section class="monitor-casing" aria-label="Station 03 Archival Terminal">
      <div class="monitor-top-bar">
        <span>STATION 03 // TELEMETRY MONITOR</span>
        <span class="power-led"><span class="led-dot" aria-hidden="true"></span>PWR OK</span>
      </div>

      <div class="crt-recess">
        <div class="crt-screen">
          <div class="crt-content">
            <header class="term-header">
              <div class="station-tag">PROTOCOL 108:00 // VERIFIED ENDURANCE ARCHIVE</div>
              <div class="title-row">
                <h1>THE HATCH: 108 LEADERBOARD<span class="cursor" aria-hidden="true"></span></h1>
                <div class="controls">
                  <button id="btn-refresh" class="term-btn" type="button">Refresh</button>
                  <button id="btn-scanlines" class="term-btn" type="button">CRT: ON</button>
                  <a class="term-btn" href="https://mcroydon.itch.io/hatch" target="_blank" rel="noopener noreferrer">Play on itch.io</a>
                </div>
              </div>
              <div class="meta-strip">
                <span id="status-line">&gt;: ESTABLISHING UPLINK TO /api/scores...</span>
                <span id="sync-timer" class="muted">AUTO-SYNC: 60s</span>
              </div>
            </header>

            <section class="stats-grid" aria-label="Archive Telemetry">
              <div class="stat-box">
                <div class="stat-label">QUALIFIED SHIFTS</div>
                <div id="stat-shifts" class="stat-value">--</div>
              </div>
              <div class="stat-box">
                <div class="stat-label">HIGHEST STREAK</div>
                <div id="stat-best" class="stat-value">--</div>
              </div>
              <div class="stat-box">
                <div class="stat-label">TOTAL RESETS LOGGED</div>
                <div id="stat-total" class="stat-value">--</div>
              </div>
            </section>

            <section class="table-wrap" aria-live="polite">
              <div id="ledger-container" class="state-panel">
                <div class="state-title">READING MAGNETIC TAPE ARCHIVE...</div>
                <div class="muted">Querying /api/scores</div>
              </div>
            </section>

            <footer class="term-footer">
              <span>VERIFICATION: SERVER PROOF-OF-TIME (104m+/CYCLE) + SHA-256 POW // MIN 1 RESET</span>
              <span>
                <a href="https://mcroydon.itch.io/hatch" target="_blank" rel="noopener noreferrer">Play / Download</a>
                &middot;
                <a href="/api/scores" target="_blank" rel="noopener noreferrer">JSON API</a>
                &middot;
                <a href="/api/health" target="_blank" rel="noopener noreferrer">Status</a>
              </span>
            </footer>
          </div>
        </div>
      </div>
    </section>

    <p class="disclaimer">
      THE HATCH: 108 is an independent, unofficial fan tribute and parody game.
      Not associated with, affiliated with, endorsed by, or connected in any way to LOST,
      ABC Studios, Touchstone Television, Bad Robot Productions, Grass Skirt Productions,
      or The Walt Disney Company.
    </p>
  </main>

  <script>
    (function () {
      const container = document.getElementById("ledger-container");
      const statusLine = document.getElementById("status-line");
      const syncTimer = document.getElementById("sync-timer");
      const btnRefresh = document.getElementById("btn-refresh");
      const btnScanlines = document.getElementById("btn-scanlines");
      const statShifts = document.getElementById("stat-shifts");
      const statBest = document.getElementById("stat-best");
      const statTotal = document.getElementById("stat-total");

      let secondsUntilSync = 60;
      let loading = false;

      function formatDuration(totalSeconds) {
        const s = Math.max(0, Math.floor(Number(totalSeconds) || 0));
        const h = Math.floor(s / 3600);
        const m = Math.floor((s % 3600) / 60);
        const sec = s % 60;
        const pad = (n) => String(n).padStart(2, "0");
        return h > 0 ? h + "h " + pad(m) + "m " + pad(sec) + "s" : m + "m " + pad(sec) + "s";
      }

      function formatUtcDate(iso) {
        if (!iso || typeof iso !== "string") return "--";
        const d = new Date(iso);
        if (Number.isNaN(d.getTime())) return iso.slice(0, 10);
        return d.toISOString().slice(0, 16).replace("T", " ") + "Z";
      }

      function clearNode(node) {
        while (node.firstChild) node.removeChild(node.firstChild);
      }

      function renderEmpty() {
        clearNode(container);
        container.className = "state-panel";

        const title = document.createElement("div");
        title.className = "state-title";
        title.textContent = "NO VERIFIED SHIFTS RECORDED IN ARCHIVE YET.";
        container.appendChild(title);

        const sub = document.createElement("div");
        sub.textContent = "Survive at least one full 108-minute cycle and press Execute at 004:00 to claim Rank #01.";
        container.appendChild(sub);

        const ctaRow = document.createElement("div");
        ctaRow.className = "cta-row";
        const link = document.createElement("a");
        link.className = "term-btn";
        link.href = "https://mcroydon.itch.io/hatch";
        link.target = "_blank";
        link.rel = "noopener noreferrer";
        link.textContent = "Enter Station 03 on itch.io";
        ctaRow.appendChild(link);
        container.appendChild(ctaRow);
      }

      function renderError(message) {
        clearNode(container);
        container.className = "state-panel";

        const title = document.createElement("div");
        title.className = "state-title state-error";
        title.textContent = "TELEMETRY LINK FAILURE";
        container.appendChild(title);

        const sub = document.createElement("div");
        sub.textContent = message;
        container.appendChild(sub);
      }

      function renderTable(scores) {
        clearNode(container);
        container.className = "";

        const table = document.createElement("table");
        const thead = document.createElement("thead");
        const headRow = document.createElement("tr");
        const cols = [
          { label: "RANK", cls: "" },
          { label: "OPERATOR", cls: "" },
          { label: "RESETS", cls: "num" },
          { label: "SHIFT DURATION", cls: "num" },
          { label: "OS", cls: "hide-sm" },
          { label: "LOGGED (UTC)", cls: "num hide-sm" }
        ];
        for (const c of cols) {
          const th = document.createElement("th");
          th.textContent = c.label;
          if (c.cls) th.className = c.cls;
          headRow.appendChild(th);
        }
        thead.appendChild(headRow);
        table.appendChild(thead);

        const tbody = document.createElement("tbody");
        scores.forEach(function (row, idx) {
          const tr = document.createElement("tr");
          if (idx < 3) tr.className = "top-rank";

          const rankTd = document.createElement("td");
          rankTd.textContent = "[" + String(idx + 1).padStart(2, "0") + "]";
          tr.appendChild(rankTd);

          const nameTd = document.createElement("td");
          nameTd.textContent = String(row.name || "OPERATOR");
          tr.appendChild(nameTd);

          const resetsTd = document.createElement("td");
          resetsTd.className = "num";
          resetsTd.textContent = String(Number(row.resets) || 0);
          tr.appendChild(resetsTd);

          const durTd = document.createElement("td");
          durTd.className = "num";
          durTd.textContent = formatDuration(row.elapsed_seconds);
          tr.appendChild(durTd);

          const osTd = document.createElement("td");
          osTd.className = "hide-sm muted";
          osTd.textContent = String(row.platform || "Unknown");
          tr.appendChild(osTd);

          const dateTd = document.createElement("td");
          dateTd.className = "num hide-sm muted";
          dateTd.textContent = formatUtcDate(row.created_at);
          tr.appendChild(dateTd);

          tbody.appendChild(tr);
        });

        table.appendChild(tbody);
        container.appendChild(table);
      }

      async function loadScores() {
        if (loading) return;
        loading = true;
        btnRefresh.disabled = true;
        statusLine.textContent = ">: SYNCING ARCHIVE FROM /api/scores...";

        try {
          const res = await fetch("/api/scores?limit=50", {
            headers: { "Accept": "application/json" },
            cache: "no-store"
          });
          if (!res.ok) throw new Error("HTTP " + res.status);
          const data = await res.json();
          const scores = Array.isArray(data.scores) ? data.scores : [];

          statShifts.textContent = String(scores.length);
          const best = scores.reduce((m, r) => Math.max(m, Number(r.resets) || 0), 0);
          const total = scores.reduce((s, r) => s + (Number(r.resets) || 0), 0);
          statBest.textContent = best > 0 ? best + (best === 1 ? " RESET" : " RESETS") : "--";
          statTotal.textContent = String(total);

          if (scores.length === 0) {
            renderEmpty();
          } else {
            renderTable(scores);
          }

          const nowUtc = new Date().toISOString().slice(11, 19) + " UTC";
          statusLine.textContent = ">: LINK ONLINE // LAST SYNC " + nowUtc;
        } catch (err) {
          statusLine.textContent = ">: LINK ERROR // UNABLE TO REACH /api/scores";
          renderError("Could not load leaderboard records (" + (err && err.message ? err.message : "network error") + ").");
        } finally {
          loading = false;
          btnRefresh.disabled = false;
          secondsUntilSync = 60;
        }
      }

      btnRefresh.addEventListener("click", loadScores);

      btnScanlines.addEventListener("click", function () {
        const disabled = document.body.classList.toggle("no-scanlines");
        btnScanlines.textContent = disabled ? "CRT: OFF" : "CRT: ON";
      });

      setInterval(function () {
        secondsUntilSync -= 1;
        if (secondsUntilSync <= 0) {
          loadScores();
        } else {
          syncTimer.textContent = "AUTO-SYNC: " + secondsUntilSync + "s";
        }
      }, 1000);

      loadScores();
    })();
  </script>
</body>
</html>`;
}
