class_name LeaderboardService
extends Node

signal local_scores_updated(scores: Array)
signal global_scores_loaded(scores: Array, error_msg: String)
signal score_submitted_global(ok: bool, message: String)

const MAX_LOCAL_ENTRIES := 50
const MAX_RESET_RETRIES := 3

var worker_url: String = GameConfig.DEFAULT_WORKER_URL
var last_player_name: String = "DESMOND"

var _local_scores: Array = []
var _http_fetch: HTTPRequest
var _http_submit: HTTPRequest
var _http_session: HTTPRequest
var _http_reset: HTTPRequest

# Server-verified anti-spam shift session state
var _session_id: String = ""
var _session_challenge: String = ""
var _pow_difficulty: int = 4
var _verified_resets: int = 0
var _pending_reset_num: int = 0
var _reset_retry_count: int = 0
var _reset_retry_timer: float = -1.0
var _last_reset_nonce: String = ""


func _ready() -> void:
	_http_fetch = HTTPRequest.new()
	_http_fetch.timeout = 10.0
	_http_fetch.request_completed.connect(_on_fetch_completed)
	add_child(_http_fetch)

	_http_submit = HTTPRequest.new()
	_http_submit.timeout = 12.0
	_http_submit.request_completed.connect(_on_submit_completed)
	add_child(_http_submit)

	_http_session = HTTPRequest.new()
	_http_session.timeout = 10.0
	_http_session.request_completed.connect(_on_session_start_completed)
	add_child(_http_session)

	_http_reset = HTTPRequest.new()
	_http_reset.timeout = 12.0
	_http_reset.request_completed.connect(_on_session_reset_completed)
	add_child(_http_reset)

	load_settings()
	load_local_scores()


func _process(delta: float) -> void:
	if _reset_retry_timer > 0.0:
		_reset_retry_timer -= delta
		if _reset_retry_timer <= 0.0:
			_reset_retry_timer = -1.0
			_send_reset_request(_last_reset_nonce)


func has_remote_backend() -> bool:
	return not GameConfig.DEFAULT_WORKER_URL.strip_edges().is_empty()


func has_verified_remote_session() -> bool:
	return not _session_id.is_empty() and _verified_resets >= GameConfig.MIN_RESETS_FOR_LEADERBOARD


func set_player_name(raw_name: String) -> String:
	last_player_name = sanitize_player_name(raw_name)
	save_settings()
	return last_player_name


func load_settings() -> Dictionary:
	var data := {
		"last_player_name": "DESMOND",
		"svga_mode": false,
		"muted": false,
		"volume": 0.85,
	}
	if FileAccess.file_exists(GameConfig.SETTINGS_PATH):
		var raw := FileAccess.get_file_as_string(GameConfig.SETTINGS_PATH)
		var parsed: Variant = JSON.parse_string(raw)
		if parsed is Dictionary:
			for k in parsed.keys():
				if k != "worker_url":
					data[k] = parsed[k]
	worker_url = GameConfig.DEFAULT_WORKER_URL.strip_edges().trim_suffix("/")
	last_player_name = str(data.get("last_player_name", "DESMOND"))
	return data


func save_settings(extra: Dictionary = {}) -> void:
	var current := load_settings() if FileAccess.file_exists(GameConfig.SETTINGS_PATH) else {}
	current.erase("worker_url")
	current["last_player_name"] = last_player_name
	for k in extra.keys():
		if k != "worker_url":
			current[k] = extra[k]
	var f := FileAccess.open(GameConfig.SETTINGS_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(current, "\t"))


func clear_remote_session() -> void:
	_session_id = ""
	_session_challenge = ""
	_pow_difficulty = 4
	_verified_resets = 0
	_pending_reset_num = 0
	_reset_retry_count = 0
	_reset_retry_timer = -1.0
	_last_reset_nonce = ""


func start_remote_session() -> void:
	clear_remote_session()
	if not has_remote_backend():
		return
	var endpoint := "%s/api/sessions/start" % worker_url
	var headers := PackedStringArray([
		"Content-Type: application/json",
		"Accept: application/json",
	])
	_http_session.request(endpoint, headers, HTTPClient.METHOD_POST, "{}")


func report_remote_reset() -> void:
	if not has_remote_backend() or _session_id.is_empty() or _session_challenge.is_empty():
		return
	_pending_reset_num = _verified_resets + 1
	_reset_retry_count = 0
	var prefix := "%s:reset:%d:%s" % [_session_id, _pending_reset_num, _session_challenge]
	_last_reset_nonce = PowSolver.solve_pow(prefix, _pow_difficulty)
	if not _last_reset_nonce.is_empty():
		_send_reset_request(_last_reset_nonce)


func _send_reset_request(pow_nonce: String) -> void:
	if _session_id.is_empty():
		return
	var endpoint := "%s/api/sessions/reset" % worker_url
	var payload := JSON.stringify({
		"session_id": _session_id,
		"pow_nonce": pow_nonce,
	})
	var headers := PackedStringArray([
		"Content-Type: application/json",
		"Accept: application/json",
	])
	_http_reset.request(endpoint, headers, HTTPClient.METHOD_POST, payload)


func load_local_scores() -> Array:
	_local_scores.clear()
	if FileAccess.file_exists(GameConfig.LOCAL_LEADERBOARD_PATH):
		var raw := FileAccess.get_file_as_string(GameConfig.LOCAL_LEADERBOARD_PATH)
		var parsed: Variant = JSON.parse_string(raw)
		if parsed is Array:
			_local_scores = parsed
	_sort_scores(_local_scores)
	return _local_scores.duplicate(true)


func get_local_scores() -> Array:
	return _local_scores.duplicate(true)


func sanitize_player_name(raw_name: String) -> String:
	var cleaned := raw_name.strip_edges()
	var out := ""
	for i in range(cleaned.length()):
		var ch := cleaned.substr(i, 1)
		var code := ch.unicode_at(0)
		var ok := (
			(code >= 48 and code <= 57) or
			(code >= 65 and code <= 90) or
			(code >= 97 and code <= 122) or
			ch in [" ", "_", "-", "."]
		)
		if ok:
			out += ch
	out = out.strip_edges()
	if out.length() > 16:
		out = out.substr(0, 16)
	return out if not out.is_empty() else "OPERATOR"


func record_score(player_name: String, resets: int, elapsed_seconds: float, platform: String = "") -> Dictionary:
	if resets < GameConfig.MIN_RESETS_FOR_LEADERBOARD:
		return {}
	var clean_name := sanitize_player_name(player_name)
	last_player_name = clean_name
	save_settings()

	var plat := platform if not platform.is_empty() else OS.get_name()
	var entry := {
		"name": clean_name,
		"resets": maxi(0, resets),
		"elapsed_seconds": maxi(0, int(round(elapsed_seconds))),
		"platform": plat,
		"created_at": Time.get_datetime_string_from_system(true, true),
	}

	_local_scores.append(entry)
	_sort_scores(_local_scores)
	if _local_scores.size() > MAX_LOCAL_ENTRIES:
		_local_scores.resize(MAX_LOCAL_ENTRIES)
	_save_local_scores()
	local_scores_updated.emit(get_local_scores())

	if has_remote_backend():
		if has_verified_remote_session():
			_submit_remote(entry)
		else:
			score_submitted_global.emit(
				false,
				"Saved locally. Global upload requires an online verified shift session."
			)
	return entry


func fetch_global_scores(limit: int = 25) -> void:
	if not has_remote_backend():
		global_scores_loaded.emit([], "Global leaderboard is currently unavailable.")
		return
	var endpoint := "%s/api/scores?limit=%d" % [worker_url, clampi(limit, 1, 100)]
	var err := _http_fetch.request(endpoint, ["Accept: application/json"], HTTPClient.METHOD_GET)
	if err != OK:
		global_scores_loaded.emit([], "Failed to start network request (error %d)." % err)


func _submit_remote(entry: Dictionary) -> void:
	var prefix := "%s:submit:%s:%s" % [_session_id, entry["name"], _session_challenge]
	var pow_nonce := PowSolver.solve_pow(prefix, _pow_difficulty)
	if pow_nonce.is_empty():
		score_submitted_global.emit(false, "Saved locally. Proof-of-work generation failed.")
		return

	var endpoint := "%s/api/scores" % worker_url
	var payload := JSON.stringify({
		"session_id": _session_id,
		"name": entry["name"],
		"pow_nonce": pow_nonce,
		"platform": entry["platform"],
		"client_version": GameConfig.GAME_VERSION,
	})
	var headers := PackedStringArray([
		"Content-Type: application/json",
		"Accept: application/json",
	])
	var err := _http_submit.request(endpoint, headers, HTTPClient.METHOD_POST, payload)
	if err != OK:
		score_submitted_global.emit(false, "Saved locally. Could not reach leaderboard server.")


func _on_session_start_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or response_code < 200 or response_code >= 300:
		return
	var parsed: Variant = JSON.parse_string(body.get_string_from_utf8())
	if parsed is Dictionary and bool(parsed.get("ok", false)):
		_session_id = str(parsed.get("session_id", ""))
		_session_challenge = str(parsed.get("challenge", ""))
		_pow_difficulty = clampi(int(parsed.get("pow_difficulty", 4)), 1, 6)
		_verified_resets = 0


func _on_session_reset_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result == HTTPRequest.RESULT_SUCCESS and response_code >= 200 and response_code < 300:
		var parsed: Variant = JSON.parse_string(body.get_string_from_utf8())
		if parsed is Dictionary and bool(parsed.get("ok", false)):
			_verified_resets = _pending_reset_num
			_session_challenge = str(parsed.get("challenge", _session_challenge))
			_pow_difficulty = clampi(int(parsed.get("pow_difficulty", _pow_difficulty)), 1, 6)
			_reset_retry_count = 0
			_reset_retry_timer = -1.0
			return

	# Retry transient network/5xx errors without losing a legitimate shift
	if (result != HTTPRequest.RESULT_SUCCESS or response_code >= 500) and _reset_retry_count < MAX_RESET_RETRIES:
		_reset_retry_count += 1
		_reset_retry_timer = 5.0 * float(_reset_retry_count)


func _on_fetch_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or response_code < 200 or response_code >= 300:
		global_scores_loaded.emit([], "Server unreachable (HTTP %d)." % response_code)
		return
	var text := body.get_string_from_utf8()
	var parsed: Variant = JSON.parse_string(text)
	if parsed is Dictionary and parsed.has("scores") and parsed["scores"] is Array:
		var list: Array = parsed["scores"]
		_sort_scores(list)
		global_scores_loaded.emit(list, "")
	else:
		global_scores_loaded.emit([], "Invalid leaderboard response format.")


func _on_submit_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result == HTTPRequest.RESULT_SUCCESS and response_code >= 200 and response_code < 300:
		var parsed: Variant = JSON.parse_string(body.get_string_from_utf8())
		clear_remote_session()
		if parsed is Dictionary and parsed.has("rank"):
			score_submitted_global.emit(true, "Verified & uploaded to global leaderboard (Rank #%d)." % int(parsed["rank"]))
		else:
			score_submitted_global.emit(true, "Verified & uploaded to global leaderboard.")
	else:
		var msg := "Saved locally. Global upload failed (HTTP %d)." % response_code
		var parsed: Variant = JSON.parse_string(body.get_string_from_utf8())
		if parsed is Dictionary and parsed.has("error"):
			msg = "Saved locally. Server: %s" % str(parsed["error"])
		score_submitted_global.emit(false, msg)


func _save_local_scores() -> void:
	var f := FileAccess.open(GameConfig.LOCAL_LEADERBOARD_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(_local_scores, "\t"))


static func _sort_scores(scores: Array) -> void:
	scores.sort_custom(func(a: Variant, b: Variant) -> bool:
		var ra := int(a.get("resets", 0))
		var rb := int(b.get("resets", 0))
		if ra != rb:
			return ra > rb
		return int(a.get("elapsed_seconds", 0)) > int(b.get("elapsed_seconds", 0))
	)
