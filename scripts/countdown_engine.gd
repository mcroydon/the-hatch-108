class_name CountdownEngine
extends RefCounted

enum State {
	IDLE,
	RUNNING,
	SYSTEM_FAILURE,
}

enum AlarmPhase {
	NONE,
	WARNING_4MIN,
	KLAXON_1MIN,
	CRITICAL_10SEC,
	FAILURE,
}

signal second_ticked(display_minutes: int, display_seconds: int)
signal phase_changed(old_phase: int, new_phase: int)
signal input_unlocked()
signal timer_reset()
signal system_failed(final_reset_count: int, total_elapsed_seconds: float)

var state: int = State.IDLE
var remaining_seconds: float = GameConfig.CYCLE_DURATION_SECONDS
var total_elapsed_seconds: float = 0.0
var alarm_phase: int = AlarmPhase.NONE

# Internally tracked — strictly hidden from HUD while shift is active.
var _reset_count: int = 0
var _last_whole_second: int = -1
var _was_input_unlocked: bool = false


func start_shift(initial_remaining: float = GameConfig.CYCLE_DURATION_SECONDS) -> void:
	state = State.RUNNING
	remaining_seconds = clampf(initial_remaining, 0.0, GameConfig.CYCLE_DURATION_SECONDS)
	total_elapsed_seconds = 0.0
	_reset_count = 0
	_last_whole_second = get_display_total_seconds()
	alarm_phase = _compute_phase(remaining_seconds)
	_was_input_unlocked = is_input_unlocked()
	var parts := get_display_parts()
	second_ticked.emit(parts[0], parts[1])
	if _was_input_unlocked:
		input_unlocked.emit()
	if remaining_seconds <= 0.0:
		_trigger_system_failure()


func is_running() -> bool:
	return state == State.RUNNING


func is_failed() -> bool:
	return state == State.SYSTEM_FAILURE


func is_input_unlocked() -> bool:
	return state == State.RUNNING and remaining_seconds <= GameConfig.WINDOW_UNLOCK_SECONDS and remaining_seconds > 0.0


func get_display_total_seconds() -> int:
	if state == State.SYSTEM_FAILURE:
		return 0
	return maxi(0, int(ceil(remaining_seconds)))


func get_display_parts() -> Array[int]:
	var total := get_display_total_seconds()
	var mins := total / 60
	var secs := total % 60
	return [mins, secs]


# Only returns the true reset count once the shift has ended (Desert Bus rule).
func get_final_reset_count() -> int:
	assert(state == State.SYSTEM_FAILURE, "Reset count is strictly hidden until game over.")
	return _reset_count


# Strict Desert Bus tick: no pause, monotonic real-time delta advancement.
func advance(delta_seconds: float) -> void:
	if state != State.RUNNING or delta_seconds <= 0.0:
		return

	var prev_remaining := remaining_seconds
	remaining_seconds = maxf(0.0, remaining_seconds - delta_seconds)
	total_elapsed_seconds += (prev_remaining - remaining_seconds)

	var new_whole := get_display_total_seconds()
	if new_whole != _last_whole_second:
		_last_whole_second = new_whole
		var parts := get_display_parts()
		second_ticked.emit(parts[0], parts[1])

	var unlocked_now := is_input_unlocked()
	if unlocked_now and not _was_input_unlocked:
		_was_input_unlocked = true
		input_unlocked.emit()

	var next_phase := _compute_phase(remaining_seconds)
	if next_phase != alarm_phase:
		var old := alarm_phase
		alarm_phase = next_phase
		phase_changed.emit(old, next_phase)

	if remaining_seconds <= 0.0:
		_trigger_system_failure()


func validate_code(raw_input: String) -> bool:
	var trimmed := raw_input.strip_edges()
	if trimmed.is_empty():
		return false
	var tokens := trimmed.split(" ", false)
	if tokens.size() != GameConfig.VALID_TOKENS.size():
		return false
	for i in range(GameConfig.VALID_TOKENS.size()):
		if tokens[i] != GameConfig.VALID_TOKENS[i]:
			return false
	return true


func submit_code(raw_input: String) -> Dictionary:
	if state != State.RUNNING:
		return {"ok": false, "reason": "INACTIVE"}
	if not is_input_unlocked():
		return {"ok": false, "reason": "LOCKED"}
	if not validate_code(raw_input):
		return {"ok": false, "reason": "INVALID"}

	# Valid sequence executed inside the 4-minute window!
	_reset_count += 1
	remaining_seconds = GameConfig.CYCLE_DURATION_SECONDS
	_last_whole_second = get_display_total_seconds()
	_was_input_unlocked = false
	var old_phase := alarm_phase
	alarm_phase = AlarmPhase.NONE
	if old_phase != alarm_phase:
		phase_changed.emit(old_phase, alarm_phase)

	var parts := get_display_parts()
	second_ticked.emit(parts[0], parts[1])
	timer_reset.emit()
	return {"ok": true, "reason": "RESET"}


func abandon_shift() -> void:
	if state != State.RUNNING:
		return
	_trigger_system_failure()


func _trigger_system_failure() -> void:
	if state == State.SYSTEM_FAILURE:
		return
	state = State.SYSTEM_FAILURE
	remaining_seconds = 0.0
	var old_phase := alarm_phase
	alarm_phase = AlarmPhase.FAILURE
	if old_phase != alarm_phase:
		phase_changed.emit(old_phase, alarm_phase)
	system_failed.emit(_reset_count, total_elapsed_seconds)


func _compute_phase(sec: float) -> int:
	if sec <= 0.0:
		return AlarmPhase.FAILURE
	if sec <= GameConfig.RAPID_ALARM_THRESHOLD_SECONDS:
		return AlarmPhase.CRITICAL_10SEC
	if sec <= GameConfig.KLAXON_THRESHOLD_SECONDS:
		return AlarmPhase.KLAXON_1MIN
	if sec <= GameConfig.WINDOW_UNLOCK_SECONDS:
		return AlarmPhase.WARNING_4MIN
	return AlarmPhase.NONE
