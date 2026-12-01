class_name GameConfig
extends RefCounted

const GAME_TITLE := "THE HATCH: 108"
const GAME_VERSION := "1.0.0"

# Canon Lost Swan Station timing constants (in seconds)
const CYCLE_DURATION_SECONDS: float = 108.0 * 60.0   # 6480s (108:00)
const WINDOW_UNLOCK_SECONDS: float = 4.0 * 60.0      # 240s  (004:00)
const KLAXON_THRESHOLD_SECONDS: float = 60.0         # 60s   (001:00)
const RAPID_ALARM_THRESHOLD_SECONDS: float = 10.0    # 10s   (000:10)

# The Numbers
const VALID_TOKENS: Array[String] = ["4", "8", "15", "16", "23", "42"]
const VALID_CODE_DISPLAY := "4 8 15 16 23 42"
const MIN_RESETS_FOR_LEADERBOARD := 1

# Exact normalized layout coordinates matched to assets/textures/bunker_main.jpg (1376x768)
const CLOCK_RECT_NORM := Rect2(0.3175, 0.2400, 0.3745, 0.1590)
const CRT_RECT_NORM := Rect2(0.3985, 0.5205, 0.2030, 0.2895)
const BEACON_LEFT_NORM := Vector2(0.1003, 0.1337)
const BEACON_RIGHT_NORM := Vector2(0.8984, 0.1321)

# Persistent user file paths
const SETTINGS_PATH := "user://settings.json"
const LOCAL_LEADERBOARD_PATH := "user://leaderboard.json"

# Default Cloudflare Worker URL (isolated Workers + D1 leaderboard)
const DEFAULT_WORKER_URL := "https://hatch-108-leaderboard.mcroydon.workers.dev"

# Parsed developer CLI options (strictly unranked — never shown in gameplay UI)
static func parse_debug_options() -> Dictionary:
	var opts := {
		"debug_start_seconds": -1.0,
		"auto_start": false,
		"screenshot_path": "",
		"screenshot_delay": 0.4,
		"svga_override": -1,
		"trigger_failure": false,
		"show_about": false,
		"show_leaderboard": false,
	}
	var all_args := PackedStringArray()
	all_args.append_array(OS.get_cmdline_args())
	all_args.append_array(OS.get_cmdline_user_args())
	for arg in all_args:
		if arg.begins_with("--debug-start-seconds="):
			opts["debug_start_seconds"] = float(arg.get_slice("=", 1))
		elif arg == "--debug-auto-start":
			opts["auto_start"] = true
		elif arg.begins_with("--debug-screenshot="):
			opts["screenshot_path"] = arg.get_slice("=", 1)
		elif arg.begins_with("--debug-screenshot-delay="):
			opts["screenshot_delay"] = float(arg.get_slice("=", 1))
		elif arg == "--debug-hd":
			opts["svga_override"] = 0
		elif arg == "--debug-svga":
			opts["svga_override"] = 1
		elif arg == "--debug-trigger-failure":
			opts["trigger_failure"] = true
		elif arg == "--debug-show-about":
			opts["show_about"] = true
		elif arg == "--debug-show-leaderboard":
			opts["show_leaderboard"] = true
	return opts


static func is_ranked_run(debug_opts: Dictionary) -> bool:
	return float(debug_opts.get("debug_start_seconds", -1.0)) < 0.0 and not bool(debug_opts.get("trigger_failure", false))


static func format_duration_hms(total_seconds: float) -> String:
	var s := maxi(0, int(floor(total_seconds)))
	var hours := s / 3600
	var mins := (s % 3600) / 60
	var secs := s % 60
	if hours > 0:
		return "%dh %02dm %02ds" % [hours, mins, secs]
	return "%dm %02ds" % [mins, secs]
