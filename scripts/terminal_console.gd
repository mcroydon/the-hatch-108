class_name TerminalConsole
extends Control

signal code_submitted(raw_input: String)
signal key_typed()
signal locked_key_pressed()

const MAX_INPUT_LEN := 28
const MAX_HISTORY_LINES := 11

const PHOSPHOR_BRIGHT := Color(0.28, 1.0, 0.44)
const PHOSPHOR_MED := Color(0.18, 0.78, 0.30)
const PHOSPHOR_DIM := Color(0.10, 0.46, 0.18)
const PHOSPHOR_ALERT := Color(0.62, 1.0, 0.68)

var _viewport_container: SubViewportContainer
var _viewport: SubViewport
var _screen_root: Control
var _output_label: RichTextLabel
var _prompt_label: Label
var _footer_label: Label
var _crt_material: ShaderMaterial
var _mono_font: SystemFont

var _input_buffer: String = ""
var _is_unlocked: bool = false
var _is_failed: bool = false
var _cursor_timer: float = 0.0
var _cursor_visible: bool = true
var _status_flash_text: String = ""
var _status_flash_timer: float = 0.0
var _failure_flood_timer: float = 0.0
var _history_lines: Array[String] = []
var _accepting_keyboard: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_mono_font = SystemFont.new()
	_mono_font.font_names = PackedStringArray([
		"Menlo",
		"Consolas",
		"Liberation Mono",
		"DejaVu Sans Mono",
		"Courier New",
		"monospace",
	])
	_mono_font.font_weight = 600
	_build_crt_ui()
	reset_for_new_shift()


func _build_crt_ui() -> void:
	_viewport_container = SubViewportContainer.new()
	_viewport_container.set_anchors_preset(Control.PRESET_FULL_RECT)
	_viewport_container.stretch = true
	_viewport_container.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var shader := load("res://shaders/crt_terminal.gdshader") as Shader
	_crt_material = ShaderMaterial.new()
	_crt_material.shader = shader
	_crt_material.set_shader_parameter("u_active", 0.35)
	_crt_material.set_shader_parameter("u_em_glitch", 0.0)
	_viewport_container.material = _crt_material
	add_child(_viewport_container)

	_viewport = SubViewport.new()
	_viewport.size = Vector2i(360, 270)
	_viewport.transparent_bg = false
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_viewport_container.add_child(_viewport)

	var bg := ColorRect.new()
	bg.color = Color(0.012, 0.036, 0.018)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_viewport.add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 22)
	margin.add_theme_constant_override("margin_bottom", 20)
	_viewport.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	vbox.add_theme_constant_override("separation", 4)
	margin.add_child(vbox)

	var header := Label.new()
	header.text = "STATION 03 // TERMINAL"
	header.add_theme_font_override("font", _mono_font)
	header.add_theme_font_size_override("font_size", 13)
	header.add_theme_color_override("font_color", PHOSPHOR_DIM)
	vbox.add_child(header)

	var sep := ColorRect.new()
	sep.custom_minimum_size = Vector2(0, 1)
	sep.color = Color(0.14, 0.45, 0.20, 0.65)
	vbox.add_child(sep)

	_output_label = RichTextLabel.new()
	_output_label.bbcode_enabled = false
	_output_label.scroll_active = false
	_output_label.fit_content = false
	_output_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_output_label.add_theme_font_override("normal_font", _mono_font)
	_output_label.add_theme_font_size_override("normal_font_size", 14)
	_output_label.add_theme_color_override("default_color", PHOSPHOR_MED)
	vbox.add_child(_output_label)

	_prompt_label = Label.new()
	_prompt_label.add_theme_font_override("font", _mono_font)
	_prompt_label.add_theme_font_size_override("font_size", 17)
	_prompt_label.add_theme_color_override("font_color", PHOSPHOR_BRIGHT)
	_prompt_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	vbox.add_child(_prompt_label)

	_footer_label = Label.new()
	_footer_label.add_theme_font_override("font", _mono_font)
	_footer_label.add_theme_font_size_override("font_size", 11)
	_footer_label.add_theme_color_override("font_color", PHOSPHOR_DIM)
	vbox.add_child(_footer_label)


func set_accepting_keyboard(enabled: bool) -> void:
	_accepting_keyboard = enabled


func reset_for_new_shift() -> void:
	_is_unlocked = false
	_is_failed = false
	_input_buffer = ""
	_status_flash_text = ""
	_status_flash_timer = 0.0
	_failure_flood_timer = 0.0
	_history_lines = [
		"BIOS OK  64K RAM",
		"TIMER SYNC: ACTIVE",
		"PROTOCOL: STANDBY",
	]
	_crt_material.set_shader_parameter("u_active", 0.35)
	_crt_material.set_shader_parameter("u_em_glitch", 0.0)
	_refresh_text()


func set_input_unlocked(unlocked: bool) -> void:
	if _is_failed:
		return
	var changed := unlocked != _is_unlocked
	_is_unlocked = unlocked
	if unlocked and changed:
		_input_buffer = ""
		_push_line("")
		_push_line("ALERT: 04:00 THRESHOLD")
		_push_line("ENTER SEQUENCE + EXECUTE")
		_crt_material.set_shader_parameter("u_active", 1.0)
	elif not unlocked and changed:
		_input_buffer = ""
		_crt_material.set_shader_parameter("u_active", 0.35)
	_refresh_text()


func show_reset_accepted() -> void:
	_input_buffer = ""
	_is_unlocked = false
	_history_lines = [
		"SEQUENCE ACCEPTED",
		"EM POCKET DISCHARGED",
		"CYCLE RESTARTED",
		"PROTOCOL: STANDBY",
	]
	_crt_material.set_shader_parameter("u_active", 0.35)
	_flash_status("EXECUTE CONFIRMED", 2.4)
	_refresh_text()


func show_invalid_input() -> void:
	_push_line(">: " + _input_buffer)
	_push_line("ERR: INVALID SEQUENCE")
	_input_buffer = ""
	_flash_status("INVALID CODE - RETYPE", 1.8)
	_refresh_text()


func show_locked_feedback() -> void:
	_flash_status("LOCKED UNTIL 04:00", 1.6)
	_refresh_text()


func trigger_system_failure() -> void:
	_is_failed = true
	_is_unlocked = false
	_input_buffer = ""
	_failure_flood_timer = 0.0
	_history_lines = ["SYSTEM FAILURE", "SYSTEM FAILURE"]
	_crt_material.set_shader_parameter("u_active", 1.0)
	_crt_material.set_shader_parameter("u_em_glitch", 1.0)
	_refresh_text()


func set_em_glitch(amount: float) -> void:
	if _crt_material:
		_crt_material.set_shader_parameter("u_em_glitch", amount)


func trigger_execute_from_ui() -> void:
	if not _accepting_keyboard or _is_failed:
		return
	if not _is_unlocked:
		locked_key_pressed.emit()
		show_locked_feedback()
		return
	code_submitted.emit(_input_buffer)


func _process(delta: float) -> void:
	_cursor_timer += delta
	if _crt_material:
		_crt_material.set_shader_parameter("u_time", Time.get_ticks_msec() * 0.001)

	if _status_flash_timer > 0.0:
		_status_flash_timer = maxf(0.0, _status_flash_timer - delta)
		if _status_flash_timer == 0.0:
			_status_flash_text = ""
			_refresh_text()

	if _is_failed:
		_failure_flood_timer += delta
		if _failure_flood_timer >= 0.14:
			_failure_flood_timer = 0.0
			_push_line("SYSTEM FAILURE")
			_refresh_text()
		return

	var blink_rate := 0.42 if _is_unlocked else 0.85
	if _cursor_timer >= blink_rate:
		_cursor_timer = 0.0
		_cursor_visible = not _cursor_visible
		_refresh_text()


func _unhandled_input(event: InputEvent) -> void:
	if not _accepting_keyboard or _is_failed:
		return
	if not (event is InputEventKey):
		return
	var key_event := event as InputEventKey
	if not key_event.pressed or key_event.echo:
		return
	if key_event.ctrl_pressed or key_event.meta_pressed or key_event.alt_pressed:
		return

	var keycode := key_event.keycode
	if keycode == KEY_ENTER or keycode == KEY_KP_ENTER:
		get_viewport().set_input_as_handled()
		if not _is_unlocked:
			locked_key_pressed.emit()
			show_locked_feedback()
			return
		code_submitted.emit(_input_buffer)
		return

	if keycode == KEY_BACKSPACE:
		get_viewport().set_input_as_handled()
		if not _is_unlocked:
			locked_key_pressed.emit()
			show_locked_feedback()
			return
		if not _input_buffer.is_empty():
			_input_buffer = _input_buffer.substr(0, _input_buffer.length() - 1)
			key_typed.emit()
			_refresh_text()
		return

	var unicode := key_event.unicode
	var is_digit := unicode >= 48 and unicode <= 57
	var is_space := unicode == 32 or keycode == KEY_SPACE
	if is_digit or is_space:
		get_viewport().set_input_as_handled()
		if not _is_unlocked:
			locked_key_pressed.emit()
			show_locked_feedback()
			return
		if _input_buffer.length() < MAX_INPUT_LEN:
			_input_buffer += " " if is_space else char(unicode)
			_cursor_visible = true
			_cursor_timer = 0.0
			key_typed.emit()
			_refresh_text()


func _push_line(line: String) -> void:
	_history_lines.append(line)
	while _history_lines.size() > MAX_HISTORY_LINES:
		_history_lines.pop_front()


func _flash_status(text: String, seconds: float) -> void:
	_status_flash_text = text
	_status_flash_timer = seconds


func _refresh_text() -> void:
	if _output_label == null:
		return
	_output_label.text = "\n".join(_history_lines)

	if _is_failed:
		_prompt_label.text = "SYSTEM FAILURE"
		_prompt_label.add_theme_color_override("font_color", PHOSPHOR_ALERT)
		_footer_label.text = "CRITICAL EM DISCHARGE"
		return

	var block := "█" if _cursor_visible else " "
	if _is_unlocked:
		_prompt_label.text = ">: " + _input_buffer + block
		_prompt_label.add_theme_color_override("font_color", PHOSPHOR_BRIGHT)
		_footer_label.text = _status_flash_text if not _status_flash_text.is_empty() else "[RETURN = EXECUTE]"
		_footer_label.add_theme_color_override("font_color", PHOSPHOR_MED)
	else:
		_prompt_label.text = ">: " + (block if _cursor_visible else "")
		_prompt_label.add_theme_color_override("font_color", PHOSPHOR_DIM)
		_footer_label.text = _status_flash_text if not _status_flash_text.is_empty() else "INPUT LOCKED (AWAIT 04:00)"
		_footer_label.add_theme_color_override("font_color", PHOSPHOR_DIM)
