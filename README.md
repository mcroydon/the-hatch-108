# THE HATCH: 108

A cross-platform, *Desert Bus*-inspired 108-minute real-time subterranean bunker countdown game built in **Godot 4**, featuring Clean HD photorealistic rendering by default with an instant toggle to a mid-1990s **Sierra On-Line SVGA** dithered mode.

## Gameplay Rules
- **Real-time 108:00 cycle:** A mechanical 5-flap split-flap display (3 white-on-black minute flaps + 2 black-on-white second flaps) counts down in real time with no pause.
- **4-minute input window:** The vintage green-phosphor terminal stays locked until `004:00`, when the prompt unlocks and a warning beep begins.
- **Enter The Numbers:** Type `4 8 15 16 23 42` and press **Return / Enter** (mapped to **EXECUTE**) before `000:00` to discharge the pocket and reset the timer back to `108:00`.
- **Escalating alarms:**
  - `004:00` — Periodic warning beep and terminal unlock.
  - `001:00` — Blaring industrial klaxon and dual flashing red warning beacons.
  - `000:10` — Rapid final countdown alarm.
  - `000:00` — **System Failure**: the split-flap cards spin to the five red-and-black Egyptian hieroglyphs (*"underworld"*), the terminal floods with `SYSTEM FAILURE`, and the shift ends immediately.
- **Hidden reset counter:** Total resets are tracked internally and never shown during a shift. When System Failure occurs, your total resets and elapsed duration are revealed and can be recorded to the local and global leaderboards.

## Running Locally

```bash
godot --path .
```

### Visual Style Toggle (Clean HD ↔ Sierra SVGA)
Open the top **Display** menu at any time to switch instantly between:
- **Clean HD Photorealistic** — default crisp native high-resolution rendering.
- **Mid-90s Sierra SVGA (Dithered)** — optional ordered Bayer dither & subtle SVGA scanlines.

### Developer Verification Flags (Unranked)
For testing alarm transitions and System Failure without waiting 104 minutes (leaderboard submission is automatically disabled when any debug flag is used):

```bash
godot --path . -- --debug-auto-start --debug-start-seconds=245
godot --path . -- --debug-auto-start --debug-start-seconds=15
```

### Headless Automated Tests
```bash
godot --headless --path . --script res://tests/test_countdown_engine.gd
```

## Cross-Platform Export (Windows, macOS, Linux, Web)
Pre-configured export presets are included in `export_presets.cfg`. Open the project in Godot 4 (`godot --editor --path .`), install the official Godot export templates (`Editor -> Manage Export Templates`), and export via `Project -> Export`.

## Global Leaderboard (Cloudflare Workers + D1)
See [`leaderboard-worker/README.md`](leaderboard-worker/README.md) for 5-step deployment instructions using Cloudflare Workers and Cloudflare D1 SQLite.

## Disclaimer
**THE HATCH: 108** is an independent, unofficial fan tribute and parody game. It is **not** affiliated with, endorsed by, sponsored by, or associated in any way with *LOST*, ABC Studios, Touchstone Television, Bad Robot Productions, Grass Skirt Productions, or The Walt Disney Company. All related trademarks belong to their respective owners.
