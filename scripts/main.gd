extends Control

const MENU_BAR_HEIGHT := 28

var _engine: CountdownEngine
var _audio: AudioDirector
var _leaderboard: LeaderboardService
var _debug_opts: Dictionary = {}
var _is_ranked_run: bool = true

# Scene layers
var _stage_root: Control
var _title_layer: Control
var _bunker_layer: Control
var _bunker_tex_rect: TextureRect
var _bunker_mat: ShaderMaterial
var _clock: SplitFlapClock
var _terminal: TerminalConsole
var _execute_btn: Button
var _svga_layer: CanvasLayer
var _svga_mat: ShaderMaterial
var _chrome_layer: CanvasLayer
var _dialog_layer: Control

# Sierra menu popups
var _menu_game: PopupMenu
var _menu_display: PopupMenu
var _menu_audio: PopupMenu
var _menu_leaderboard: PopupMenu
var _menu_help: PopupMenu

# State & timing
var _in_bunker: bool = false
var _last_tick_usec: int = 0
var _failure_seq_active: bool = false
var _failure_seq_elapsed: float = 0.0
var _failure_dialog_shown: bool = false
var _pending_final_resets: int = 0
var _pending_final_elapsed: float = 0.0
var _svga_mode_enabled: bool = false
var _open_dialog_count: int = 0
var _screenshot_timer: float = -1.0
var _screenshot_taken: bool = false


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = SierraTheme.build_theme()

	_debug_opts = GameConfig.parse_debug_options()
	_is_ranked_run = GameConfig.is_ranked_run(_debug_opts)

	_engine = CountdownEngine.new()
	_engine.second_ticked.connect(_on_second_ticked)
	_engine.phase_changed.connect(_on_phase_changed)
	_engine.input_unlocked.connect(_on_input_unlocked)
	_engine.timer_reset.connect(_on_timer_reset)
	_engine.system_failed.connect(_on_system_failed)

	_audio = AudioDirector.new()
	add_child(_audio)

	_leaderboard = LeaderboardService.new()
	add_child(_leaderboard)

	# Restore persisted display & audio settings
	var settings := _leaderboard.load_settings()
	_svga_mode_enabled = bool(settings.get("svga_mode", false))
	if int(_debug_opts.get("svga_override", -1)) == 0:
		_svga_mode_enabled = false
	elif int(_debug_opts.get("svga_override", -1)) == 1:
		_svga_mode_enabled = true
	_audio.set_muted(bool(settings.get("muted", false)))
	_audio.set_volume(float(settings.get("volume", 0.85)))

	_build_scene()
	_apply_visual_mode()
	_refresh_menu_states()

	# Optional CLI debug hooks for automated visual verification (strictly unranked)
	if bool(_debug_opts.get("auto_start", false)) or float(_debug_opts.get("debug_start_seconds", -1.0)) >= 0.0:
		var start_sec := float(_debug_opts.get("debug_start_seconds", -1.0))
		if start_sec < 0.0:
			start_sec = GameConfig.CYCLE_DURATION_SECONDS
		_begin_shift(start_sec)
		if bool(_debug_opts.get("trigger_failure", false)):
			_engine.advance(start_sec + 1.0)
	else:
		_show_title_screen()

	if bool(_debug_opts.get("show_about", false)):
		call_deferred("_open_about_dialog")
	elif bool(_debug_opts.get("show_leaderboard", false)):
		call_deferred("_open_leaderboard_dialog")

	if not str(_debug_opts.get("screenshot_path", "")).is_empty():
		_screenshot_timer = maxf(0.1, float(_debug_opts.get("screenshot_delay", 0.4)))


func _build_scene() -> void:
	# 1. Main visual stage (full 1280x720)
	_stage_root = Control.new()
	_stage_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_stage_root)

	_build_title_layer()
	_build_bunker_layer()

	# 2. Mid-90s Sierra SVGA / Clean HD post-process CanvasLayer (above world, below Sierra chrome)
	_svga_layer = CanvasLayer.new()
	_svga_layer.layer = 5
	add_child(_svga_layer)

	var post_rect := ColorRect.new()
	post_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	post_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_svga_mat = ShaderMaterial.new()
	_svga_mat.shader = load("res://shaders/sierra_svga_post.gdshader")
	_svga_mat.set_shader_parameter("u_svga_mode", 1.0 if _svga_mode_enabled else 0.0)
	post_rect.material = _svga_mat
	_svga_layer.add_child(post_rect)

	# 3. Classic Sierra On-Line Menu Bar + Modal Dialogs CanvasLayer (always crisp)
	_chrome_layer = CanvasLayer.new()
	_chrome_layer.layer = 10
	add_child(_chrome_layer)

	var chrome_root := Control.new()
	SierraTheme.apply_full_rect(chrome_root)
	chrome_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chrome_root.theme = theme
	_chrome_layer.add_child(chrome_root)

	_build_sierra_menu_bar(chrome_root)

	_dialog_layer = Control.new()
	SierraTheme.apply_full_rect(_dialog_layer)
	_dialog_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chrome_root.add_child(_dialog_layer)


func _build_title_layer() -> void:
	_title_layer = Control.new()
	_title_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_stage_root.add_child(_title_layer)

	var bg := TextureRect.new()
	bg.texture = load("res://assets/textures/hatch_title.jpg")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_title_layer.add_child(bg)

	# Subtle top/bottom atmospheric gradient scrim for legibility
	var scrim := ColorRect.new()
	scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	scrim.color = Color(0.02, 0.04, 0.04, 0.28)
	scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_layer.add_child(scrim)

	# Title typography positioned cleanly in the upper misty sky area
	var title_box := VBoxContainer.new()
	title_box.set_anchors_preset(Control.PRESET_TOP_WIDE)
	title_box.offset_top = 62
	title_box.offset_bottom = 260
	title_box.add_theme_constant_override("separation", 6)
	_title_layer.add_child(title_box)

	var title_lbl := Label.new()
	title_lbl.text = GameConfig.GAME_TITLE
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_lbl.add_theme_font_override("font", SierraTheme.create_serif_font(800))
	title_lbl.add_theme_font_size_override("font_size", 64)
	title_lbl.add_theme_color_override("font_color", Color(0.95, 0.94, 0.88))
	title_lbl.add_theme_color_override("font_shadow_color", Color(0.02, 0.04, 0.05, 0.90))
	title_lbl.add_theme_constant_override("shadow_offset_x", 3)
	title_lbl.add_theme_constant_override("shadow_offset_y", 4)
	title_box.add_child(title_lbl)

	var sub_lbl := Label.new()
	sub_lbl.text = "STATION 03  •  108-MINUTE REAL-TIME ENDURANCE SIMULATION"
	sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub_lbl.add_theme_font_override("font", SierraTheme.create_mono_font(700))
	sub_lbl.add_theme_font_size_override("font_size", 15)
	sub_lbl.add_theme_color_override("font_color", Color(0.76, 0.92, 0.80))
	sub_lbl.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.85))
	sub_lbl.add_theme_constant_override("shadow_offset_x", 2)
	sub_lbl.add_theme_constant_override("shadow_offset_y", 2)
	title_box.add_child(sub_lbl)

	# Classic Sierra beveled action plaque near the lower frame
	var plaque_center := CenterContainer.new()
	plaque_center.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	plaque_center.offset_top = -175
	plaque_center.offset_bottom = -34
	_title_layer.add_child(plaque_center)

	var plaque := PanelContainer.new()
	var psb := SierraTheme.make_bevel_box(Color(0.76, 0.77, 0.74, 0.94), true, 2, 22, 14)
	psb.shadow_color = Color(0, 0, 0, 0.65)
	psb.shadow_size = 8
	psb.shadow_offset = Vector2(4, 4)
	plaque.add_theme_stylebox_override("panel", psb)
	plaque_center.add_child(plaque)

	var plaque_col := VBoxContainer.new()
	plaque_col.add_theme_constant_override("separation", 10)
	plaque.add_child(plaque_col)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 14)
	plaque_col.add_child(btn_row)

	var start_btn := Button.new()
	start_btn.text = "  Begin 108-Minute Shift  "
	start_btn.add_theme_font_override("font", SierraTheme.create_ui_font(700))
	start_btn.pressed.connect(func() -> void: _begin_shift(GameConfig.CYCLE_DURATION_SECONDS))
	btn_row.add_child(start_btn)

	var lb_btn := Button.new()
	lb_btn.text = "  Leaderboard  "
	lb_btn.pressed.connect(_open_leaderboard_dialog)
	btn_row.add_child(lb_btn)

	var about_btn := Button.new()
	about_btn.text = "  About  "
	about_btn.pressed.connect(_open_about_dialog)
	btn_row.add_child(about_btn)

	var quit_btn := Button.new()
	quit_btn.text = "  Quit  "
	quit_btn.pressed.connect(func() -> void: get_tree().quit())
	btn_row.add_child(quit_btn)

	var rule_lbl := Label.new()
	rule_lbl.text = "Strict Desert Bus Rules: Real-time 108:00 countdown. No pausing. Enter 4 8 15 16 23 42 + Return (Execute) at 004:00."
	rule_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rule_lbl.add_theme_font_size_override("font_size", 12)
	rule_lbl.add_theme_color_override("font_color", SierraTheme.INK_MUTED)
	plaque_col.add_child(rule_lbl)


func _build_bunker_layer() -> void:
	_bunker_layer = Control.new()
	_bunker_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bunker_layer.visible = false
	_stage_root.add_child(_bunker_layer)

	_bunker_tex_rect = TextureRect.new()
	_bunker_tex_rect.texture = load("res://assets/textures/bunker_main.jpg")
	_bunker_tex_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bunker_tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bunker_tex_rect.stretch_mode = TextureRect.STRETCH_SCALE

	_bunker_mat = ShaderMaterial.new()
	_bunker_mat.shader = load("res://shaders/bunker_atmosphere.gdshader")
	_bunker_mat.set_shader_parameter("u_beacon_left", GameConfig.BEACON_LEFT_NORM)
	_bunker_mat.set_shader_parameter("u_beacon_right", GameConfig.BEACON_RIGHT_NORM)
	_bunker_mat.set_shader_parameter("u_alert_intensity", 0.0)
	_bunker_mat.set_shader_parameter("u_em_intensity", 0.0)
	_bunker_mat.set_shader_parameter("u_whiteout", 0.0)
	_bunker_tex_rect.material = _bunker_mat
	_bunker_layer.add_child(_bunker_tex_rect)

	# Wall-mounted mechanical 5-flap countdown clock anchored precisely inside steel housing
	_clock = SplitFlapClock.new()
	_clock.anchor_left = GameConfig.CLOCK_RECT_NORM.position.x
	_clock.anchor_top = GameConfig.CLOCK_RECT_NORM.position.y
	_clock.anchor_right = GameConfig.CLOCK_RECT_NORM.end.x
	_clock.anchor_bottom = GameConfig.CLOCK_RECT_NORM.end.y
	_clock.offset_left = 0
	_clock.offset_top = 0
	_clock.offset_right = 0
	_clock.offset_bottom = 0
	_bunker_layer.add_child(_clock)

	# Vintage Apple II Plus monochrome green CRT terminal anchored inside monitor glass
	_terminal = TerminalConsole.new()
	_terminal.anchor_left = GameConfig.CRT_RECT_NORM.position.x
	_terminal.anchor_top = GameConfig.CRT_RECT_NORM.position.y
	_terminal.anchor_right = GameConfig.CRT_RECT_NORM.end.x
	_terminal.anchor_bottom = GameConfig.CRT_RECT_NORM.end.y
	_terminal.offset_left = 0
	_terminal.offset_top = 0
	_terminal.offset_right = 0
	_terminal.offset_bottom = 0
	_terminal.code_submitted.connect(_on_terminal_code_submitted)
	_terminal.key_typed.connect(func() -> void: _audio.play_key_click())
	_terminal.locked_key_pressed.connect(func() -> void: _audio.play_error_buzz())
	_bunker_layer.add_child(_terminal)

	# Subtle diegetic EXECUTE keycap badge aligned over the Return key on the physical desk keyboard
	_execute_btn = Button.new()
	_execute_btn.text = "EXECUTE"
	_execute_btn.tooltip_text = "Mapped to Return / Enter on your keyboard"
	_execute_btn.focus_mode = Control.FOCUS_NONE
	_execute_btn.anchor_left = 0.506
	_execute_btn.anchor_top = 0.916
	_execute_btn.anchor_right = 0.548
	_execute_btn.anchor_bottom = 0.946
	_execute_btn.offset_left = 0
	_execute_btn.offset_top = 0
	_execute_btn.offset_right = 0
	_execute_btn.offset_bottom = 0
	_execute_btn.add_theme_font_override("font", SierraTheme.create_mono_font(700))
	_execute_btn.add_theme_font_size_override("font_size", 10)
	_execute_btn.pressed.connect(func() -> void: _terminal.trigger_execute_from_ui())
	_bunker_layer.add_child(_execute_btn)
	_update_execute_keycap_style(false)


func _update_execute_keycap_style(unlocked: bool) -> void:
	if _execute_btn == null:
		return
	var bg := Color(0.14, 0.34, 0.16, 0.92) if unlocked else Color(0.62, 0.60, 0.54, 0.84)
	var border := Color(0.32, 0.92, 0.44, 0.95) if unlocked else Color(0.36, 0.35, 0.31, 0.85)
	var ink := Color(0.75, 1.0, 0.80) if unlocked else Color(0.16, 0.16, 0.14)
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_width_left = 1
	sb.border_width_top = 1
	sb.border_width_right = 2
	sb.border_width_bottom = 2
	sb.border_color = border
	sb.content_margin_left = 2
	sb.content_margin_right = 2
	sb.content_margin_top = 1
	sb.content_margin_bottom = 1
	_execute_btn.add_theme_stylebox_override("normal", sb)
	_execute_btn.add_theme_stylebox_override("hover", sb)
	_execute_btn.add_theme_stylebox_override("pressed", sb)
	_execute_btn.add_theme_color_override("font_color", ink)
	_execute_btn.add_theme_color_override("font_hover_color", ink)


func _build_sierra_menu_bar(parent: Control) -> void:
	var bar_panel := PanelContainer.new()
	bar_panel.set_anchors_preset(Control.PRESET_TOP_WIDE)
	bar_panel.custom_minimum_size = Vector2(0, MENU_BAR_HEIGHT)
	bar_panel.offset_bottom = MENU_BAR_HEIGHT

	var bar_sb := StyleBoxFlat.new()
	bar_sb.bg_color = SierraTheme.BAR_BG
	bar_sb.border_width_top = 1
	bar_sb.border_width_bottom = 2
	bar_sb.border_color = SierraTheme.BEVEL_SHADOW
	bar_sb.content_margin_left = 6
	bar_sb.content_margin_right = 10
	bar_sb.content_margin_top = 1
	bar_sb.content_margin_bottom = 1
	bar_panel.add_theme_stylebox_override("panel", bar_sb)
	parent.add_child(bar_panel)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 2)
	bar_panel.add_child(hbox)

	# Game Menu
	var mb_game := MenuButton.new()
	mb_game.text = "Game"
	mb_game.switch_on_hover = true
	_menu_game = mb_game.get_popup()
	_menu_game.add_item("Begin New Shift", 10)
	_menu_game.add_item("Abandon Shift (System Failure)", 11)
	_menu_game.add_separator()
	_menu_game.add_item("Return to Title Screen", 12)
	_menu_game.add_separator()
	_menu_game.add_item("Quit", 13)
	_menu_game.id_pressed.connect(_on_game_menu_id)
	hbox.add_child(mb_game)

	# Display Menu (instant SVGA <-> Clean HD pivot!)
	var mb_display := MenuButton.new()
	mb_display.text = "Display"
	mb_display.switch_on_hover = true
	_menu_display = mb_display.get_popup()
	_menu_display.add_radio_check_item("Mid-90s Sierra SVGA (Dithered)", 20)
	_menu_display.add_radio_check_item("Clean HD Photorealistic", 21)
	_menu_display.add_separator()
	_menu_display.add_item("Toggle Fullscreen (F11)", 22)
	_menu_display.id_pressed.connect(_on_display_menu_id)
	hbox.add_child(mb_display)

	# Audio Menu
	var mb_audio := MenuButton.new()
	mb_audio.text = "Audio"
	mb_audio.switch_on_hover = true
	_menu_audio = mb_audio.get_popup()
	_menu_audio.add_check_item("Mute Audio", 30)
	_menu_audio.add_separator()
	_menu_audio.add_radio_check_item("Volume: 100%", 31)
	_menu_audio.add_radio_check_item("Volume: 85%", 32)
	_menu_audio.add_radio_check_item("Volume: 50%", 33)
	_menu_audio.add_radio_check_item("Volume: 25%", 34)
	_menu_audio.id_pressed.connect(_on_audio_menu_id)
	hbox.add_child(mb_audio)

	# Leaderboard Menu
	var mb_lb := MenuButton.new()
	mb_lb.text = "Leaderboard"
	mb_lb.switch_on_hover = true
	_menu_leaderboard = mb_lb.get_popup()
	_menu_leaderboard.add_item("High Scores...", 40)
	_menu_leaderboard.id_pressed.connect(_on_leaderboard_menu_id)
	hbox.add_child(mb_lb)

	# Help Menu
	var mb_help := MenuButton.new()
	mb_help.text = "Help"
	mb_help.switch_on_hover = true
	_menu_help = mb_help.get_popup()
	_menu_help.add_item("Station 03 Manual...", 50)
	_menu_help.add_separator()
	_menu_help.add_item("About The Hatch: 108...", 51)
	_menu_help.id_pressed.connect(_on_help_menu_id)
	hbox.add_child(mb_help)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbox.add_child(spacer)

	# Subtle classic Sierra right-aligned title stamp (never shows reset count!)
	var stamp := Label.new()
	stamp.text = "STATION 03  •  NO PAUSE"
	stamp.add_theme_font_override("font", SierraTheme.create_mono_font(600))
	stamp.add_theme_font_size_override("font_size", 11)
	stamp.add_theme_color_override("font_color", SierraTheme.INK_MUTED)
	hbox.add_child(stamp)


func _show_title_screen() -> void:
	_in_bunker = false
	_failure_seq_active = false
	_failure_dialog_shown = false
	_title_layer.visible = true
	_bunker_layer.visible = false
	_terminal.set_accepting_keyboard(false)
	_audio.set_alarm_phase(CountdownEngine.AlarmPhase.NONE)
	_audio.stop_ambience()
	_refresh_menu_states()


func _begin_shift(initial_remaining: float) -> void:
	_clear_dialogs()
	_in_bunker = true
	_failure_seq_active = false
	_failure_dialog_shown = false
	_title_layer.visible = false
	_bunker_layer.visible = true

	_bunker_mat.set_shader_parameter("u_alert_intensity", 0.0)
	_bunker_mat.set_shader_parameter("u_alert_speed", 2.5)
	_bunker_mat.set_shader_parameter("u_em_intensity", 0.0)
	_bunker_mat.set_shader_parameter("u_whiteout", 0.0)

	_terminal.reset_for_new_shift()
	_engine.start_shift(initial_remaining)
	var parts := _engine.get_display_parts()
	_clock.set_time_immediate(parts[0], parts[1])
	_terminal.set_input_unlocked(_engine.is_input_unlocked())
	_terminal.set_accepting_keyboard(true)
	_update_execute_keycap_style(_engine.is_input_unlocked())

	_audio.start_ambience()
	_audio.set_alarm_phase(_engine.alarm_phase)
	if _is_ranked_run:
		_leaderboard.start_remote_session()
	else:
		_leaderboard.clear_remote_session()
	_last_tick_usec = Time.get_ticks_usec()
	_refresh_menu_states()


func _process(delta: float) -> void:
	var now_sec := Time.get_ticks_msec() * 0.001
	if _svga_mat:
		_svga_mat.set_shader_parameter("u_time", now_sec)

	if _in_bunker and _bunker_mat:
		_bunker_mat.set_shader_parameter("u_time", now_sec)

		# Strict Desert Bus monotonic real-time advancement (no pause, never freezes on dialogs!)
		if _engine.is_running():
			var now_usec := Time.get_ticks_usec()
			var real_delta := maxf(0.0, float(now_usec - _last_tick_usec) / 1000000.0)
			_last_tick_usec = now_usec
			_engine.advance(real_delta)
			_update_bunker_alert_visuals()
		elif _failure_seq_active:
			_process_failure_cinematic(delta)

	# Optional automated screenshot capture for verification runs
	if _screenshot_timer >= 0.0 and not _screenshot_taken:
		_screenshot_timer -= delta
		if _screenshot_timer <= 0.0:
			_screenshot_taken = true
			_capture_debug_screenshot()


func _update_bunker_alert_visuals() -> void:
	var alert_intensity := 0.0
	var alert_speed := 2.5
	var em_intensity := 0.0

	match _engine.alarm_phase:
		CountdownEngine.AlarmPhase.WARNING_4MIN:
			alert_intensity = 0.22
			alert_speed = 3.0
		CountdownEngine.AlarmPhase.KLAXON_1MIN:
			alert_intensity = 0.92
			alert_speed = 6.5
			em_intensity = 0.06
		CountdownEngine.AlarmPhase.CRITICAL_10SEC:
			alert_intensity = 1.35
			alert_speed = 13.0
			em_intensity = 0.22
		_:
			alert_intensity = 0.0
			em_intensity = 0.0

	_bunker_mat.set_shader_parameter("u_alert_intensity", alert_intensity)
	_bunker_mat.set_shader_parameter("u_alert_speed", alert_speed)
	_bunker_mat.set_shader_parameter("u_em_intensity", em_intensity)
	_terminal.set_em_glitch(em_intensity * 1.4)


func _process_failure_cinematic(delta: float) -> void:
	_failure_seq_elapsed += delta
	var t := _failure_seq_elapsed

	# Build electromagnetic distortion, red beacons, and camera shake up to climax at 3.5s
	var ramp := clampf(t / 3.4, 0.0, 1.0)
	_bunker_mat.set_shader_parameter("u_alert_intensity", 1.55)
	_bunker_mat.set_shader_parameter("u_alert_speed", 15.0)
	_bunker_mat.set_shader_parameter("u_em_intensity", 0.35 + ramp * 1.35)
	_terminal.set_em_glitch(0.6 + ramp * 0.9)

	# White-blue electromagnetic flash peak around 3.5s -> settles for End Screen at 4.0s
	var whiteout := 0.0
	if t >= 3.25 and t < 3.75:
		whiteout = clampf((t - 3.25) / 0.45, 0.0, 1.0)
	elif t >= 3.75:
		whiteout = clampf(1.0 - (t - 3.75) / 0.65, 0.0, 1.0)
	_bunker_mat.set_shader_parameter("u_whiteout", whiteout)

	if t >= 3.85 and not _failure_dialog_shown:
		_failure_dialog_shown = true
		_failure_seq_active = false
		_bunker_mat.set_shader_parameter("u_em_intensity", 0.25)
		_bunker_mat.set_shader_parameter("u_whiteout", 0.0)
		_open_game_over_dialog()


func _on_second_ticked(display_minutes: int, display_seconds: int) -> void:
	if not _in_bunker:
		return
	var flipped := _clock.update_time(display_minutes, display_seconds)
	if flipped > 0:
		_audio.play_flap_clack()


func _on_phase_changed(_old_phase: int, new_phase: int) -> void:
	_audio.set_alarm_phase(new_phase)


func _on_input_unlocked() -> void:
	_terminal.set_input_unlocked(true)
	_update_execute_keycap_style(true)


func _on_terminal_code_submitted(raw_input: String) -> void:
	var result := _engine.submit_code(raw_input)
	if bool(result.get("ok", false)):
		return
	var reason := str(result.get("reason", "INVALID"))
	_audio.play_error_buzz()
	if reason == "LOCKED":
		_terminal.show_locked_feedback()
	else:
		_terminal.show_invalid_input()


func _on_timer_reset() -> void:
	_audio.play_execute_reset()
	_clock.play_reset_cascade()
	_terminal.show_reset_accepted()
	_update_execute_keycap_style(false)
	_bunker_mat.set_shader_parameter("u_alert_intensity", 0.0)
	_bunker_mat.set_shader_parameter("u_em_intensity", 0.0)
	if _is_ranked_run:
		_leaderboard.report_remote_reset()


func _on_system_failed(final_reset_count: int, total_elapsed_seconds: float) -> void:
	_pending_final_resets = final_reset_count
	_pending_final_elapsed = total_elapsed_seconds
	_failure_seq_active = true
	_failure_seq_elapsed = 0.0
	_failure_dialog_shown = false

	_terminal.set_accepting_keyboard(false)
	_terminal.trigger_system_failure()
	_clock.trigger_hieroglyph_failure()
	_update_execute_keycap_style(false)
	_refresh_menu_states()


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_F11:
			_toggle_fullscreen()
			get_viewport().set_input_as_handled()


func _on_game_menu_id(id: int) -> void:
	match id:
		10:
			_begin_shift(GameConfig.CYCLE_DURATION_SECONDS)
		11:
			if _engine.is_running():
				_engine.abandon_shift()
		12:
			if not _engine.is_running():
				_clear_dialogs()
				_show_title_screen()
		13:
			get_tree().quit()


func _on_display_menu_id(id: int) -> void:
	match id:
		20:
			_svga_mode_enabled = true
			_apply_visual_mode()
			_leaderboard.save_settings({"svga_mode": true})
		21:
			_svga_mode_enabled = false
			_apply_visual_mode()
			_leaderboard.save_settings({"svga_mode": false})
		22:
			_toggle_fullscreen()
	_refresh_menu_states()


func _on_audio_menu_id(id: int) -> void:
	match id:
		30:
			_audio.set_muted(not _audio.is_muted())
		31:
			_audio.set_volume(1.0)
		32:
			_audio.set_volume(0.85)
		33:
			_audio.set_volume(0.50)
		34:
			_audio.set_volume(0.25)
	_leaderboard.save_settings({
		"muted": _audio.is_muted(),
		"volume": _audio.get_volume(),
	})
	_refresh_menu_states()


func _on_leaderboard_menu_id(_id: int) -> void:
	_open_leaderboard_dialog()


func _on_help_menu_id(id: int) -> void:
	match id:
		50:
			_open_manual_dialog()
		51:
			_open_about_dialog()


func _apply_visual_mode() -> void:
	if _svga_mat:
		_svga_mat.set_shader_parameter("u_svga_mode", 1.0 if _svga_mode_enabled else 0.0)


func _toggle_fullscreen() -> void:
	var mode := DisplayServer.window_get_mode()
	if mode == DisplayServer.WINDOW_MODE_FULLSCREEN:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)


func _refresh_menu_states() -> void:
	if _menu_game == null:
		return
	var running := _engine.is_running()
	_menu_game.set_item_disabled(_menu_game.get_item_index(10), running)
	_menu_game.set_item_disabled(_menu_game.get_item_index(11), not running)
	_menu_game.set_item_disabled(_menu_game.get_item_index(12), running)

	_menu_display.set_item_checked(_menu_display.get_item_index(20), _svga_mode_enabled)
	_menu_display.set_item_checked(_menu_display.get_item_index(21), not _svga_mode_enabled)

	_menu_audio.set_item_checked(_menu_audio.get_item_index(30), _audio.is_muted())
	var v := _audio.get_volume()
	_menu_audio.set_item_checked(_menu_audio.get_item_index(31), absf(v - 1.0) < 0.05)
	_menu_audio.set_item_checked(_menu_audio.get_item_index(32), absf(v - 0.85) < 0.05)
	_menu_audio.set_item_checked(_menu_audio.get_item_index(33), absf(v - 0.50) < 0.05)
	_menu_audio.set_item_checked(_menu_audio.get_item_index(34), absf(v - 0.25) < 0.05)


func _push_dialog(dlg: Control) -> void:
	_open_dialog_count += 1
	if _terminal:
		_terminal.set_accepting_keyboard(false)
	dlg.tree_exited.connect(func() -> void:
		_open_dialog_count = maxi(0, _open_dialog_count - 1)
		if _open_dialog_count == 0 and _in_bunker and _engine.is_running() and _terminal:
			_terminal.set_accepting_keyboard(true)
	)
	SierraTheme.apply_full_rect(dlg)
	_dialog_layer.add_child(dlg)


func _clear_dialogs() -> void:
	for child in _dialog_layer.get_children():
		child.queue_free()
	_open_dialog_count = 0


func _open_about_dialog() -> void:
	var dlg := AboutDialog.new()
	_push_dialog(dlg)


func _open_leaderboard_dialog() -> void:
	var dlg := LeaderboardDialog.new()
	dlg.setup(_leaderboard)
	_push_dialog(dlg)


func _open_manual_dialog() -> void:
	var holder := Control.new()
	holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	holder.theme = theme
	var win := SierraTheme.create_sierra_window("Station 03 — Orientation Manual", 540, 340, false)
	holder.add_child(win["root"])
	var body: VBoxContainer = win["body"]

	var txt := Label.new()
	txt.text = (
		"OPERATOR DUTIES:\n\n"
		+ "1. The mechanical countdown timer runs in real time for 108 minutes (108:00).\n"
		+ "2. The terminal remains LOCKED until 004:00, when a steady warning beep begins.\n"
		+ "3. Between 004:00 and 000:01, type the exact sequence:\n"
		+ "       4 8 15 16 23 42\n"
		+ "   and press RETURN (mapped to EXECUTE) to discharge the pocket and reset to 108:00.\n"
		+ "4. At 001:00 the klaxon and red emergency beacons activate. At 000:10 the alarm accelerates.\n"
		+ "5. If the clock reaches 000:00, System Failure occurs and your shift ends immediately.\n\n"
		+ "NOTE: Opening menus or dialogs does NOT pause the countdown."
	)
	txt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	txt.add_theme_font_size_override("font_size", 13)
	txt.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(txt)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	body.add_child(row)

	var ok := Button.new()
	ok.text = "  Understood  "
	ok.pressed.connect(func() -> void: holder.queue_free())
	row.add_child(ok)
	_push_dialog(holder)


func _open_game_over_dialog() -> void:
	var dlg := GameOverDialog.new()
	dlg.setup(_pending_final_resets, _pending_final_elapsed, _is_ranked_run, _leaderboard)
	dlg.restart_requested.connect(func() -> void:
		_is_ranked_run = true
		_begin_shift(GameConfig.CYCLE_DURATION_SECONDS)
	)
	dlg.leaderboard_requested.connect(_open_leaderboard_dialog)
	dlg.title_requested.connect(func() -> void:
		_clear_dialogs()
		_show_title_screen()
	)
	_push_dialog(dlg)


func _capture_debug_screenshot() -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := str(_debug_opts.get("screenshot_path", ""))
	if img != null and not path.is_empty():
		var err := img.save_png(path)
		print("DEBUG_SCREENSHOT saved=%s err=%d" % [path, err])
	get_tree().quit(0)
