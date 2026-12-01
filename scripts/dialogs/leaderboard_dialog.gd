class_name LeaderboardDialog
extends Control

signal closed()

var _service: LeaderboardService
var _tab_local_btn: Button
var _tab_global_btn: Button
var _status_lbl: Label
var _table_text: RichTextLabel
var _url_input: LineEdit
var _showing_global: bool = false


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

	_tab_local_btn = Button.new()
	_tab_local_btn.text = "Local High Scores"
	_tab_local_btn.pressed.connect(_show_local)
	tab_row.add_child(_tab_local_btn)

	_tab_global_btn = Button.new()
	_tab_global_btn.text = "Global (Cloudflare D1)"
	_tab_global_btn.pressed.connect(_show_global)
	tab_row.add_child(_tab_global_btn)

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

	# Cloudflare Worker URL configuration row
	var cfg_box := HBoxContainer.new()
	cfg_box.add_theme_constant_override("separation", 8)
	body.add_child(cfg_box)

	var url_lbl := Label.new()
	url_lbl.text = "Worker URL:"
	url_lbl.add_theme_font_size_override("font_size", 12)
	cfg_box.add_child(url_lbl)

	_url_input = LineEdit.new()
	_url_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_url_input.placeholder_text = "https://your-hatch-leaderboard.workers.dev"
	if _service:
		_url_input.text = _service.worker_url
	cfg_box.add_child(_url_input)

	var save_url_btn := Button.new()
	save_url_btn.text = "Save URL"
	save_url_btn.pressed.connect(_on_save_url)
	cfg_box.add_child(save_url_btn)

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

	_show_local()


func _exit_tree() -> void:
	if _service and _service.global_scores_loaded.is_connected(_on_global_loaded):
		_service.global_scores_loaded.disconnect(_on_global_loaded)


func _on_save_url() -> void:
	if _service == null:
		return
	_service.set_worker_url(_url_input.text)
	_status_lbl.text = "Saved Cloudflare Worker endpoint." if _service.has_remote_backend() else "Cleared remote endpoint (Local-only mode)."
	if _showing_global:
		_show_global()


func _show_local() -> void:
	_showing_global = false
	var scores := _service.get_local_scores() if _service else []
	_status_lbl.text = "Showing local records stored on this machine (%d entries)." % scores.size()
	_render_table(scores)


func _show_global() -> void:
	_showing_global = true
	if _service == null or not _service.has_remote_backend():
		_status_lbl.text = "Configure your Cloudflare Workers + D1 URL below to enable global rankings."
		_table_text.text = (
			"GLOBAL LEADERBOARD NOT CONFIGURED\n\n"
			+ "Deploy the included 'leaderboard-worker/' project with:\n"
			+ "  cd leaderboard-worker\n"
			+ "  npm install\n"
			+ "  npx wrangler d1 create hatch-leaderboard\n"
			+ "  npx wrangler d1 migrations apply hatch-leaderboard --remote\n"
			+ "  npx wrangler deploy\n\n"
			+ "Then paste your *.workers.dev URL in the Worker URL field below."
		)
		return
	_status_lbl.text = "Connecting to Cloudflare Workers D1 leaderboard..."
	_table_text.text = "LOADING GLOBAL RECORDS..."
	_service.fetch_global_scores(25)


func _on_global_loaded(scores: Array, error_msg: String) -> void:
	if not _showing_global:
		return
	if not error_msg.is_empty():
		_status_lbl.text = "Offline / Error: " + error_msg
		_table_text.text = "UNABLE TO REACH GLOBAL SERVER\n\n" + error_msg
		return
	_status_lbl.text = "Global Cloudflare D1 Leaderboard (%d top shifts)." % scores.size()
	_render_table(scores)


func _render_table(scores: Array) -> void:
	if scores.is_empty():
		_table_text.text = "NO COMPLETED SHIFTS RECORDED YET.\n\nComplete a shift until System Failure to log your resets."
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
