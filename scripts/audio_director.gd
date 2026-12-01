class_name AudioDirector
extends Node

var _hum_player: AudioStreamPlayer
var _sfx_flap: AudioStreamPlayer
var _sfx_cascade: AudioStreamPlayer
var _sfx_key: AudioStreamPlayer
var _sfx_beep: AudioStreamPlayer
var _sfx_klaxon: AudioStreamPlayer
var _sfx_rapid: AudioStreamPlayer
var _sfx_execute: AudioStreamPlayer
var _sfx_error: AudioStreamPlayer
var _sfx_failure: AudioStreamPlayer

var _alarm_phase: int = CountdownEngine.AlarmPhase.NONE
var _alarm_timer: float = 0.0
var _muted: bool = false
var _volume_linear: float = 0.85


func _ready() -> void:
	_hum_player = _make_player("res://assets/audio/bunker_hum.wav", -10.0, true)
	_sfx_flap = _make_player("res://assets/audio/flap_clack.wav", -12.0, false)
	_sfx_cascade = _make_player("res://assets/audio/flap_cascade.wav", -6.0, false)
	_sfx_key = _make_player("res://assets/audio/key_click.wav", -8.0, false)
	_sfx_beep = _make_player("res://assets/audio/alarm_4min_beep.wav", -4.0, false)
	_sfx_klaxon = _make_player("res://assets/audio/alarm_1min_klaxon.wav", -2.0, false)
	_sfx_rapid = _make_player("res://assets/audio/alarm_10sec_rapid.wav", -1.5, false)
	_sfx_execute = _make_player("res://assets/audio/execute_confirm.wav", -3.0, false)
	_sfx_error = _make_player("res://assets/audio/error_buzz.wav", -6.0, false)
	_sfx_failure = _make_player("res://assets/audio/system_failure.wav", -1.0, false)
	_apply_master_volume()


func _make_player(path: String, base_db: float, should_loop: bool) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	var stream := load(path) as AudioStreamWAV
	if stream != null:
		if should_loop:
			stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
			stream.loop_begin = 0
			stream.loop_end = int(stream.get_length() * stream.mix_rate)
		p.stream = stream
	p.volume_db = base_db
	add_child(p)
	return p


func start_ambience() -> void:
	if _hum_player and not _hum_player.playing:
		_hum_player.play()


func stop_ambience() -> void:
	if _hum_player and _hum_player.playing:
		_hum_player.stop()


func set_alarm_phase(phase: int) -> void:
	if phase == _alarm_phase:
		return
	_alarm_phase = phase
	_alarm_timer = 0.0
	# Trigger immediate cue on entering an alarm phase
	match _alarm_phase:
		CountdownEngine.AlarmPhase.WARNING_4MIN:
			_play_safe(_sfx_beep)
		CountdownEngine.AlarmPhase.KLAXON_1MIN:
			_play_safe(_sfx_klaxon)
		CountdownEngine.AlarmPhase.CRITICAL_10SEC:
			_play_safe(_sfx_rapid)
		CountdownEngine.AlarmPhase.FAILURE:
			_play_safe(_sfx_cascade)
			_play_safe(_sfx_failure)


func play_flap_clack() -> void:
	if _sfx_flap:
		_sfx_flap.pitch_scale = randf_range(0.95, 1.05)
		_play_safe(_sfx_flap)


func play_key_click() -> void:
	if _sfx_key:
		_sfx_key.pitch_scale = randf_range(0.94, 1.06)
		_play_safe(_sfx_key)


func play_execute_reset() -> void:
	_alarm_phase = CountdownEngine.AlarmPhase.NONE
	_alarm_timer = 0.0
	_play_safe(_sfx_execute)
	_play_safe(_sfx_cascade)


func play_error_buzz() -> void:
	_play_safe(_sfx_error)


func set_muted(muted: bool) -> void:
	_muted = muted
	_apply_master_volume()


func is_muted() -> bool:
	return _muted


func set_volume(linear_val: float) -> void:
	_volume_linear = clampf(linear_val, 0.0, 1.0)
	_apply_master_volume()


func get_volume() -> float:
	return _volume_linear


func _apply_master_volume() -> void:
	var bus_idx := AudioServer.get_bus_index("Master")
	if bus_idx >= 0:
		AudioServer.set_bus_mute(bus_idx, _muted)
		AudioServer.set_bus_volume_db(bus_idx, linear_to_db(maxf(0.0001, _volume_linear)))


func _process(delta: float) -> void:
	match _alarm_phase:
		CountdownEngine.AlarmPhase.WARNING_4MIN:
			_alarm_timer += delta
			if _alarm_timer >= 2.0:
				_alarm_timer -= 2.0
				_play_safe(_sfx_beep)
		CountdownEngine.AlarmPhase.KLAXON_1MIN:
			_alarm_timer += delta
			if _alarm_timer >= 1.15:
				_alarm_timer -= 1.15
				_play_safe(_sfx_klaxon)
		CountdownEngine.AlarmPhase.CRITICAL_10SEC:
			_alarm_timer += delta
			if _alarm_timer >= 0.48:
				_alarm_timer -= 0.48
				_play_safe(_sfx_rapid)


func _play_safe(player: AudioStreamPlayer) -> void:
	if player != null and player.stream != null:
		player.play()
