class_name GameOverDialog
extends Control

signal restart_requested()
signal leaderboard_requested()
signal title_requested()

var _resets: int = 0
var _elapsed_seconds: float = 0.0
var _is_ranked: bool = true
var _service: LeaderboardService

var _name_input: LineEdit
var _submit_btn: Button
var _feedback_lbl: Label
var _submitted: bool = false


func setup(resets: int, elapsed_seconds: float, is_ranked: bool, service: LeaderboardService) -> void:
	_resets = resets
	_elapsed_seconds = elapsed_seconds
	_is_ranked = is_ranked
	_service = service


func _ready() -> void:
	SierraTheme.apply_full_rect(self)
	theme = SierraTheme.build_theme()

	var win := SierraTheme.create_sierra_window("SYSTEM FAILURE — SHIFT TERMINATED", 560, 420, true)
	add_child(win["root"])
	var body: VBoxContainer = win["body"]

	var banner := Label.new()
	banner.text = "ELECTROMAGNETIC CONTAINMENT LOST AT 000:00"
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.add_theme_font_override("font", SierraTheme.create_mono_font(700))
	banner.add_theme_font_size_override("font_size", 15)
	banner.add_theme_color_override("font_color", Color(0.56, 0.06, 0.06))
	body.add_child(banner)

	# Reveal panel: the hidden reset count is finally shown here!
	var reveal_panel := PanelContainer.new()
	reveal_panel.add_theme_stylebox_override("panel", SierraTheme.make_bevel_box(Color(0.08, 0.09, 0.08), false, 2, 16, 14))
	body.add_child(reveal_panel)

	var reveal_col := VBoxContainer.new()
	reveal_col.add_theme_constant_override("separation", 6)
	reveal_panel.add_child(reveal_col)

	var resets_title := Label.new()
	resets_title.text = "TOTAL TIMER RESETS COMPLETED"
	resets_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	resets_title.add_theme_font_override("font", SierraTheme.create_mono_font(600))
	resets_title.add_theme_font_size_override("font_size", 12)
	resets_title.add_theme_color_override("font_color", Color(0.52, 0.85, 0.56))
	reveal_col.add_child(resets_title)

	var resets_val := Label.new()
	resets_val.text = str(_resets)
	resets_val.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	resets_val.add_theme_font_override("font", SierraTheme.create_mono_font(700))
	resets_val.add_theme_font_size_override("font_size", 52)
	resets_val.add_theme_color_override("font_color", Color(0.32, 1.0, 0.45))
	reveal_col.add_child(resets_val)

	var dur_lbl := Label.new()
	dur_lbl.text = "SHIFT DURATION: %s" % GameConfig.format_duration_hms(_elapsed_seconds)
	dur_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dur_lbl.add_theme_font_override("font", SierraTheme.create_mono_font(600))
	dur_lbl.add_theme_font_size_override("font_size", 14)
	dur_lbl.add_theme_color_override("font_color", Color(0.84, 0.84, 0.78))
	reveal_col.add_child(dur_lbl)

	# Leaderboard Submission Form
	var submit_box := HBoxContainer.new()
	submit_box.add_theme_constant_override("separation", 8)
	body.add_child(submit_box)

	var name_lbl := Label.new()
	name_lbl.text = "Callsign:"
	submit_box.add_child(name_lbl)

	_name_input = LineEdit.new()
	_name_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_input.max_length = 16
	_name_input.placeholder_text = "Enter operator name..."
	if _service:
		_name_input.text = _service.last_player_name
	_name_input.text_submitted.connect(func(_t: String) -> void: _on_submit_pressed())
	submit_box.add_child(_name_input)

	_submit_btn = Button.new()
	_submit_btn.text = "Record Score"
	_submit_btn.pressed.connect(_on_submit_pressed)
	submit_box.add_child(_submit_btn)

	_feedback_lbl = Label.new()
	_feedback_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_feedback_lbl.add_theme_font_size_override("font_size", 12)
	_feedback_lbl.add_theme_color_override("font_color", SierraTheme.INK_MUTED)
	body.add_child(_feedback_lbl)

	if not _is_ranked:
		_name_input.editable = false
		_submit_btn.disabled = true
		_feedback_lbl.text = "Unranked debug/test launch — leaderboard submission is disabled."
	elif _resets < GameConfig.MIN_RESETS_FOR_LEADERBOARD:
		_name_input.editable = false
		_submit_btn.disabled = true
		_feedback_lbl.text = "Complete at least 1 timer reset to qualify for the leaderboard."
	elif _service and _service.has_remote_backend():
		_feedback_lbl.text = "Enter your callsign above to record your shift on the local and global leaderboards."
		_name_input.call_deferred("grab_focus")
		_name_input.call_deferred("select_all")
	else:
		_feedback_lbl.text = "Enter your callsign above to save your shift to the local leaderboard."
		_name_input.call_deferred("grab_focus")
		_name_input.call_deferred("select_all")

	if _service:
		_service.score_submitted_global.connect(_on_global_submit_result)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(spacer)

	# Bottom Actions
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 10)
	actions.alignment = BoxContainer.ALIGNMENT_END
	body.add_child(actions)

	var lb_btn := Button.new()
	lb_btn.text = "Leaderboard"
	lb_btn.pressed.connect(func() -> void: leaderboard_requested.emit())
	actions.add_child(lb_btn)

	var title_btn := Button.new()
	title_btn.text = "Title Screen"
	title_btn.pressed.connect(func() -> void: title_requested.emit())
	actions.add_child(title_btn)

	var retry_btn := Button.new()
	retry_btn.text = "Begin New Shift"
	retry_btn.pressed.connect(func() -> void: restart_requested.emit())
	actions.add_child(retry_btn)


func _exit_tree() -> void:
	if _service and _service.score_submitted_global.is_connected(_on_global_submit_result):
		_service.score_submitted_global.disconnect(_on_global_submit_result)


func _on_submit_pressed() -> void:
	if _submitted or not _is_ranked or _resets < GameConfig.MIN_RESETS_FOR_LEADERBOARD or _service == null:
		return
	_submitted = true
	_submit_btn.disabled = true
	_name_input.editable = false
	var entry := _service.record_score(_name_input.text, _resets, _elapsed_seconds)
	if _service.has_remote_backend():
		_feedback_lbl.text = "Saved locally as %s. Uploading to global leaderboard..." % entry["name"]
	else:
		_feedback_lbl.text = "Recorded locally as %s (%d resets)." % [entry["name"], entry["resets"]]


func _on_global_submit_result(_ok: bool, message: String) -> void:
	_feedback_lbl.text = message
