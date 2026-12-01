class_name LeaderboardDialog
extends Control

signal closed()

var _service: LeaderboardService
var _tab_local_btn: Button
var _tab_global_btn: Button
var _status_lbl: Label
var _table_text: RichTextLabel
var _callsign_input: LineEdit
var _showing_global: bool = true


func setup(service: LeaderboardService) -> void:
	_service = service


func _ready() -> void:
	SierraTheme.apply_full_rect(self)
	theme = SierraTheme.build_theme()

	var win := SierraTheme.create_sierra_window("Station 03 — Shift Endurance Leaderboard", 640, 480, false)
	add_child(win["root"])
	var body: VBoxContainer = win["body"]

	# Tabs + Refresh
	var tab_row := HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 8)
	body.add_child(tab_row)

	_tab_global_btn = Button.new()
	_tab_global_btn.text = "Global High Scores"
	_tab_global_btn.pressed.connect(_show_global)
	tab_row.add_child(_tab_global_btn)

	_tab_local_btn = Button.new()
	_tab_local_btn.text = "Local High Scores"
	_tab_local_btn.pressed.connect(_show_local)
	tab_row.add_child(_tab_local_btn)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tab_row.add_child(spacer)

	var refresh_btn := Button.new()
	refresh_btn.text = "Refresh"
	refresh_btn.pressed.connect(func() -> void:
		if _showing_global:
			_show_global()
		else:
			_show_local()
	)
	tab_row.add_child(refresh_btn)

	_status_lbl = Label.new()
	_status_lbl.add_theme_font_size_override("font_size", 12)
	_status_lbl.add_theme_color_override("font_color", SierraTheme.INK_MUTED)
	body.add_child(_status_lbl)

	# Recessed terminal-style high score ledger
	var ledger_panel := PanelContainer.new()
	ledger_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ledger_panel.add_theme_stylebox_override("panel", SierraTheme.make_bevel_box(Color(0.08, 0.10, 0.08), false, 2, 12, 10))
	body.add_child(ledger_panel)

	_table_text = RichTextLabel.new()
	_table_text.bbcode_enabled = false
	_table_text.selection_enabled = true
	_table_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_table_text.add_theme_font_override("normal_font", SierraTheme.create_mono_font(600))
	_table_text.add_theme_font_size_override("normal_font_size", 13)
	_table_text.add_theme_color_override("default_color", Color(0.36, 0.96, 0.48))
	ledger_panel.add_child(_table_text)

	# Operator Callsign editor row (persists for leaderboard submissions)
	var callsign_row := HBoxContainer.new()
	callsign_row.add_theme_constant_override("separation", 8)
	body.add_child(callsign_row)

	var cs_lbl := Label.new()
	cs_lbl.text = "Operator Callsign:"
	cs_lbl.add_theme_font_size_override("font_size", 12)
	callsign_row.add_child(cs_lbl)

	_callsign_input = LineEdit.new()
	_callsign_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_callsign_input.max_length = 16
	_callsign_input.placeholder_text = "Enter your callsign (1-16 chars)..."
	if _service:
		_callsign_input.text = _service.last_player_name
	_callsign_input.text_submitted.connect(func(_t: String) -> void: _on_save_callsign())
	callsign_row.add_child(_callsign_input)

	var save_cs_btn := Button.new()
	save_cs_btn.text = "Save Callsign"
	save_cs_btn.pressed.connect(_on_save_callsign)
	callsign_row.add_child(save_cs_btn)

	# Bottom close row
	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_END
	body.add_child(btn_row)

	var close_btn := Button.new()
	close_btn.text = "  Close  "
	close_btn.pressed.connect(func() -> void:
		closed.emit()
		queue_free()
	)
	btn_row.add_child(close_btn)

	if _service:
		_service.global_scores_loaded.connect(_on_global_loaded)

	if _service and _service.has_remote_backend():
		_show_global()
	else:
		_show_local()


func _exit_tree() -> void:
	if _service and _service.global_scores_loaded.is_connected(_on_global_loaded):
		_service.global_scores_loaded.disconnect(_on_global_loaded)


func _on_save_callsign() -> void:
	if _service == null:
		return
	var saved := _service.set_player_name(_callsign_input.text)
	_callsign_input.text = saved
	_status_lbl.text = "Operator callsign saved as '%s'." % saved


func _show_local() -> void:
	_showing_global = false
	var scores := _service.get_local_scores() if _service else []
	_status_lbl.text = "Showing local records stored on this machine (%d entries)." % scores.size()
	_render_table(scores)


func _show_global() -> void:
	_showing_global = true
	if _service == null or not _service.has_remote_backend():
		_status_lbl.text = "Global leaderboard is currently unavailable."
		_table_text.text = "GLOBAL LEADERBOARD UNAVAILABLE\n\nSwitch to Local High Scores to view your personal records."
		return
	_status_lbl.text = "Connecting to global leaderboard..."
	_table_text.text = "LOADING GLOBAL RECORDS..."
	_service.fetch_global_scores(25)


func _on_global_loaded(scores: Array, error_msg: String) -> void:
	if not _showing_global:
		return
	if not error_msg.is_empty():
		_status_lbl.text = "Offline / Error: " + error_msg
		_table_text.text = "UNABLE TO REACH GLOBAL LEADERBOARD\n\n" + error_msg
		return
	_status_lbl.text = "Global Leaderboard (%d top shifts)." % scores.size()
	_render_table(scores)


func _render_table(scores: Array) -> void:
	if scores.is_empty():
		_table_text.text = "NO QUALIFYING SHIFTS RECORDED YET.\n\nComplete at least 1 timer reset before System Failure to qualify for the leaderboard."
		return

	var lines: Array[String] = []
	lines.append("RANK  OPERATOR           RESETS   DURATION     OS")
	lines.append("----  ----------------   ------   ----------   -------")
	for i in range(scores.size()):
		var entry: Dictionary = scores[i]
		var rank_str := "%2d." % (i + 1)
		var name_str := str(entry.get("name", "OPERATOR")).rpad(16).substr(0, 16)
		var resets_str := ("%d" % int(entry.get("resets", 0))).lpad(6)
		var dur_str := GameConfig.format_duration_hms(float(entry.get("elapsed_seconds", 0))).rpad(10)
		var os_str := str(entry.get("platform", "")).substr(0, 7)
		lines.append("%s   %s   %s   %s   %s" % [rank_str, name_str, resets_str, dur_str, os_str])
	_table_text.text = "\n".join(lines)
