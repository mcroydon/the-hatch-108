# THE HATCH: 108

**Play in your browser or download for macOS, Windows, and Linux on itch.io:** https://mcroydon.itch.io/hatch  
**Live Global Leaderboard:** https://hatch-108-leaderboard.mcroydon.workers.dev

A cross-platform, *Desert Bus*-inspired 108-minute real-time subterranean bunker countdown game built in **Godot 4** (v1.0.1), featuring **Clean HD Photorealistic** rendering by default with an instant toggle to a mid-1990s **Sierra On-Line SVGA** dithered mode.

## Screenshots

### Title Screen
![The Hatch: 108 Title Screen](docs/screenshots/01_title_screen.png)

### 108:00 Standby Shift (Terminal Locked)
![108:00 Countdown Standby](docs/screenshots/02_shift_standby.png)

### Final-Minute Red Alert (`000:45` — Terminal Unlocked)
![Final-Minute Red Alert Klaxon](docs/screenshots/03_red_alert_klaxon.png)

### `000:00` System Failure (Hieroglyphs & Electromagnetic Surge)
![000:00 System Failure Hieroglyphs](docs/screenshots/04_system_failure.png)

### Shift Terminated (Hidden Reset Counter Reveal)
![Shift Terminated Game Over Reveal](docs/screenshots/05_game_over_reveal.png)

---

## Gameplay Rules
- **Real-time 108:00 cycle:** A mechanical 5-flap split-flap display (3 white-on-black minute flaps + 2 black-on-white second flaps) counts down in real time with no pause.
- **4-minute input window:** The vintage green-phosphor terminal stays locked until `004:00`, when the prompt unlocks and a warning beep begins.
- **Enter The Numbers:** Type `4 8 15 16 23 42` and press **Return / Enter** (mapped to **EXECUTE**, or click the `EXECUTE` keycap) before `000:00` to discharge the pocket and reset the timer back to `108:00`.
- **Escalating alarms:**
  - `004:00` — Periodic warning beep and terminal unlock.
  - `001:00` — Blaring industrial klaxon and dual flashing red warning beacons.
  - `000:10` — Rapid final countdown alarm.
  - `000:00` — **System Failure**: the split-flap cards spin to the five red-and-black Egyptian hieroglyphs (*"underworld"*), the terminal floods with `SYSTEM FAILURE`, and the shift ends immediately.
- **Hidden reset counter & leaderboard qualification:** Total resets are tracked internally and never displayed during a shift. On System Failure, your total resets and elapsed duration are revealed. Completing **at least 1 timer reset** qualifies your shift for the local and global leaderboards.

### Visual Style Toggle (Clean HD ↔ Sierra SVGA)
Open the top **Display** menu at any time to switch instantly between:
- **Clean HD Photorealistic** — default crisp native high-resolution rendering.
- **Mid-90s Sierra SVGA (Dithered)** — optional ordered Bayer dither & subtle SVGA scanlines.

---

## Running from Source

```bash
godot --path .
```

### Headless Automated Tests
```bash
godot --headless --path . --script res://tests/test_countdown_engine.gd
```

### Developer Verification Flags (Unranked)
For testing alarm phases and System Failure without waiting 104 minutes (ranked leaderboard submission is automatically disabled):
```bash
godot --path . -- --debug-auto-start --debug-start-seconds=245
godot --path . -- --debug-auto-start --debug-start-seconds=15
```

---

## Building Release Packages (macOS, Windows, Linux, Web)

All four release targets can be built in one command using [`tools/build_releases.sh`](tools/build_releases.sh):

```bash
./tools/build_releases.sh
```

This runs the headless test suite and produces:
- `builds/TheHatch108-macos-universal.zip` — Universal Apple Silicon + Intel `.app` signed with Developer ID + Hardened Runtime (`com.postneo.thehatch108`)
- `builds/TheHatch108-windows-x86_64.zip` — Self-contained Windows `.exe`
- `builds/TheHatch108-linux-x86_64.tar.gz` — Self-contained Linux `x86_64` executable
- `builds/TheHatch108-web.zip` — Single-threaded HTML5 WebAssembly bundle ready for itch.io browser play

### Apple Signing & Notarization (macOS)
Store your App-Specific Password once in macOS Keychain:
```bash
xcrun notarytool store-credentials "hatch-notary" \
  --apple-id "YOUR_APPLE_ID" \
  --team-id "YOUR_TEAM_ID"
```
Then run the release script with `CODESIGN_IDENTITY` (and optionally `NOTARY_PROFILE`):
```bash
CODESIGN_IDENTITY="Developer ID Application: Your Name (YOUR_TEAM_ID)" \
NOTARY_PROFILE=hatch-notary \
  ./tools/build_releases.sh
```

### Automated Releases (GitHub Actions)
Pushing a version tag (e.g. `git tag v1.0.0 && git push origin v1.0.0`) runs [`.github/workflows/release.yml`](.github/workflows/release.yml) to test and build macOS, Windows (with embedded `.ico` via `rcedit`), Linux, and Web packages and attach them to a GitHub Release with SHA-256 checksums.

---

## Global Leaderboard & Anti-Spam Protection
The global leaderboard runs on **Cloudflare Workers + Cloudflare D1** (`leaderboard-worker/`). Because this game is open source under MIT, anti-spam protection relies on server-enforced **Proof-of-Time sessions** (103.5–110 real wall-clock minutes required per reset), **chained random server challenges**, **16-bit SHA-256 Proof-of-Work**, single-use session consumption, and anonymized IP rate limiting. See [`leaderboard-worker/README.md`](leaderboard-worker/README.md) for details.

---

## License & Disclaimer
Released under the **MIT License** — see [`LICENSE`](LICENSE) and [`THIRD_PARTY_LICENSES.md`](THIRD_PARTY_LICENSES.md) (bundled OFL-1.1 fonts and Godot Engine notices).

**THE HATCH: 108** is an independent, unofficial fan tribute and parody game. It is **not** affiliated with, endorsed by, sponsored by, or associated in any way with *LOST*, ABC Studios, Touchstone Television, Bad Robot Productions, Grass Skirt Productions, or The Walt Disney Company. All related trademarks belong to their respective owners.
