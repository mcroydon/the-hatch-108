extends SceneTree

var _passed := 0
var _failed := 0


func _assert_true(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		printerr("FAIL: " + msg)


func _assert_eq(actual: Variant, expected: Variant, msg: String) -> void:
	if actual == expected:
		_passed += 1
	else:
		_failed += 1
		printerr("FAIL: %s (expected=%s actual=%s)" % [msg, str(expected), str(actual)])


func _init() -> void:
	_test_countdown_lifecycle()
	_test_validation_rules()
	_test_leaderboard_helpers()
	_test_pow_solver()
	print("TEST_SUMMARY passed=%d failed=%d" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _test_countdown_lifecycle() -> void:
	var engine := CountdownEngine.new()
	var phases_seen: Array[int] = []
	var unlocks := [0]
	var resets_emitted := [0]
	var fail_payload := {}

	engine.phase_changed.connect(func(_old: int, new_p: int) -> void: phases_seen.append(new_p))
	engine.input_unlocked.connect(func() -> void: unlocks[0] += 1)
	engine.timer_reset.connect(func() -> void: resets_emitted[0] += 1)
	engine.system_failed.connect(func(cnt: int, elapsed: float) -> void:
		fail_payload["resets"] = cnt
		fail_payload["elapsed"] = elapsed
	)

	engine.start_shift()
	_assert_eq(engine.get_display_parts(), [108, 0], "Starts at 108:00")
	_assert_true(not engine.is_input_unlocked(), "Locked at 108:00")

	# Early attempt before 04:00 must be rejected
	var early := engine.submit_code("4 8 15 16 23 42")
	_assert_true(not bool(early["ok"]) and early["reason"] == "LOCKED", "Rejects code before 04:00")

	# Advance 104 minutes (6240s) -> reaches exactly 04:00 (240s)
	engine.advance(6240.0)
	_assert_eq(engine.get_display_parts(), [4, 0], "Displays 004:00 at 240s")
	_assert_true(engine.is_input_unlocked(), "Unlocks at 004:00")
	_assert_eq(unlocks[0], 1, "input_unlocked emitted once")
	_assert_eq(engine.alarm_phase, CountdownEngine.AlarmPhase.WARNING_4MIN, "Enters WARNING_4MIN at 240s")

	# Wrong code during active window must fail without resetting
	var wrong := engine.submit_code("4 8 15 16 23 32")
	_assert_true(not bool(wrong["ok"]) and wrong["reason"] == "INVALID", "Rejects wrong sequence")
	_assert_eq(engine.get_display_parts(), [4, 0], "Clock unaffected by wrong input")

	# Valid code resets to 108:00 and re-locks terminal
	var ok1 := engine.submit_code("4 8 15 16 23 42")
	_assert_true(bool(ok1["ok"]) and ok1["reason"] == "RESET", "Accepts valid numbers")
	_assert_eq(resets_emitted[0], 1, "timer_reset signal fired")
	_assert_eq(engine.get_display_parts(), [108, 0], "Resets display to 108:00")
	_assert_true(not engine.is_input_unlocked(), "Re-locks after reset")
	_assert_eq(engine.alarm_phase, CountdownEngine.AlarmPhase.NONE, "Clears alarm phase on reset")

	# Second cycle: test 1-min klaxon and 10-sec critical before resetting with extra whitespace
	engine.advance(6420.0) # 60s remaining
	_assert_eq(engine.alarm_phase, CountdownEngine.AlarmPhase.KLAXON_1MIN, "Enters KLAXON_1MIN at 60s")
	engine.advance(50.0)   # 10s remaining
	_assert_eq(engine.alarm_phase, CountdownEngine.AlarmPhase.CRITICAL_10SEC, "Enters CRITICAL_10SEC at 10s")
	var ok2 := engine.submit_code("  4   8 15 16 23 42 ")
	_assert_true(bool(ok2["ok"]), "Accepts valid numbers with extra whitespace")

	# Third cycle: let it expire to 000:00 -> immediate System Failure
	engine.advance(6480.0)
	_assert_true(engine.is_failed(), "Enters SYSTEM_FAILURE at 000:00")
	_assert_eq(engine.get_display_parts(), [0, 0], "Display reads 000:00 on failure")
	_assert_eq(engine.get_final_reset_count(), 2, "Reveals hidden reset count = 2 on game over")
	_assert_eq(int(fail_payload.get("resets", -1)), 2, "system_failed emitted reset count = 2")
	_assert_true(absf(float(fail_payload.get("elapsed", 0.0)) - (6240.0 + 6470.0 + 6480.0)) < 0.01, "Tracks total elapsed shift time accurately")

	# Submitting after System Failure must fail
	var late := engine.submit_code("4 8 15 16 23 42")
	_assert_true(not bool(late["ok"]) and late["reason"] == "INACTIVE", "Rejects code after System Failure")

	# Abandoning a shift records true elapsed time rather than full 108m cycle
	var e2 := CountdownEngine.new()
	var abandon_elapsed := [-1.0]
	e2.system_failed.connect(func(_r: int, el: float) -> void: abandon_elapsed[0] = el)
	e2.start_shift()
	e2.advance(12.5)
	e2.abandon_shift()
	_assert_true(e2.is_failed(), "abandon_shift transitions to SYSTEM_FAILURE")
	_assert_true(absf(abandon_elapsed[0] - 12.5) < 0.01, "abandon_shift logs true elapsed duration")
	_assert_eq(e2.get_final_reset_count(), 0, "abandon_shift preserves 0 resets")


func _test_validation_rules() -> void:
	var engine := CountdownEngine.new()
	_assert_true(engine.validate_code("4 8 15 16 23 42"), "Canonical code valid")
	_assert_true(not engine.validate_code("4815162342"), "Unspaced digits rejected")
	_assert_true(not engine.validate_code("4 8 15 16 23"), "Truncated sequence rejected")
	_assert_true(not engine.validate_code("4 8 15 16 23 42 108"), "Extra token rejected")
	_assert_true(not engine.validate_code("04 08 15 16 23 42"), "Zero-padded numbers rejected")
	_assert_true(not engine.validate_code(""), "Empty string rejected")


func _test_leaderboard_helpers() -> void:
	var svc := LeaderboardService.new()
	_assert_eq(svc.sanitize_player_name("  Desmond!! <script>  "), "Desmond script", "Sanitizes unsafe chars and length")
	_assert_eq(svc.sanitize_player_name("   "), "OPERATOR", "Falls back to OPERATOR on blank")
	_assert_true(svc.record_score("DESMOND", 0, 120.0).is_empty(), "Rejects 0-reset score locally")

	var list := [
		{"name": "A", "resets": 1, "elapsed_seconds": 7000},
		{"name": "B", "resets": 3, "elapsed_seconds": 20000},
		{"name": "C", "resets": 3, "elapsed_seconds": 21500},
		{"name": "D", "resets": 0, "elapsed_seconds": 6480},
	]
	LeaderboardService._sort_scores(list)
	_assert_eq(list[0]["name"], "C", "Sorts highest resets + longest shift first")
	_assert_eq(list[1]["name"], "B", "Secondary sort by elapsed_seconds")
	_assert_eq(list[2]["name"], "A", "Third place correct")
	_assert_eq(list[3]["name"], "D", "Zero resets last")


func _test_pow_solver() -> void:
	var prefix := "test-session:reset:1:abcdef0123456789"
	var nonce := PowSolver.solve_pow(prefix, 3)
	_assert_true(not nonce.is_empty(), "Solves 12-bit PoW nonce")
	_assert_true(PowSolver.verify_pow(prefix + ":" + nonce, 3), "Solved PoW hash verifies cleanly")
	_assert_true(not PowSolver.verify_pow(prefix + ":tampered", 4), "Rejects tampered PoW nonce")
	var nonce4 := PowSolver.solve_pow("test-session:submit:MATT:deadbeef", 4)
	_assert_true(not nonce4.is_empty(), "Solves 16-bit (difficulty 4) PoW nonce")
	_assert_true(PowSolver.verify_pow("test-session:submit:MATT:deadbeef:" + nonce4, 4), "Difficulty 4 PoW verifies cleanly")
