class_name AboutDialog
extends Control

signal closed()


func _ready() -> void:
	SierraTheme.apply_full_rect(self)
	theme = SierraTheme.build_theme()

	var win := SierraTheme.create_sierra_window("About " + GameConfig.GAME_TITLE, 580, 410, false)
	add_child(win["root"])
	var body: VBoxContainer = win["body"]

	var header_box := HBoxContainer.new()
	header_box.add_theme_constant_override("separation", 14)
	body.add_child(header_box)

	var icon_rect := TextureRect.new()
	icon_rect.texture = load("res://assets/textures/icon.png")
	icon_rect.custom_minimum_size = Vector2(64, 64)
	icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	header_box.add_child(icon_rect)

	var title_col := VBoxContainer.new()
	title_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_box.add_child(title_col)

	var title_lbl := Label.new()
	title_lbl.text = "%s  (v%s)" % [GameConfig.GAME_TITLE, GameConfig.GAME_VERSION]
	title_lbl.add_theme_font_override("font", SierraTheme.create_serif_font(700))
	title_lbl.add_theme_font_size_override("font_size", 22)
	title_col.add_child(title_lbl)

	var sub_lbl := Label.new()
	sub_lbl.text = "A Desert Bus-inspired 108-minute subterranean countdown endurance game."
	sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub_lbl.add_theme_color_override("font_color", SierraTheme.INK_MUTED)
	title_col.add_child(sub_lbl)

	var sep := HSeparator.new()
	body.add_child(sep)

	var lore_lbl := Label.new()
	lore_lbl.text = (
		"PROTOCOL SUMMARY:\n"
		+ "Every 108 minutes, the terminal unlocks at 004:00. Type 4 8 15 16 23 42 and press "
		+ "Return (Execute) before 000:00 or System Failure occurs. There is no pause. "
		+ "Your total completed resets are kept hidden until the shift ends."
	)
	lore_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lore_lbl.add_theme_font_size_override("font_size", 13)
	body.add_child(lore_lbl)

	# Mandatory legal & non-affiliation disclaimer in recessed classic Sierra box
	var disc_panel := PanelContainer.new()
	disc_panel.add_theme_stylebox_override("panel", SierraTheme.make_bevel_box(Color(0.88, 0.88, 0.84), false, 2, 12, 10))
	disc_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(disc_panel)

	var disc_lbl := Label.new()
	disc_lbl.text = (
		"DISCLAIMER / NON-AFFILIATION NOTICE:\n\n"
		+ "THE HATCH: 108 is an independent, unofficial fan tribute and parody game. "
		+ "We are NOT associated with, affiliated with, endorsed by, sponsored by, or "
		+ "connected in any way to LOST, ABC Studios, Touchstone Television, "
		+ "Bad Robot Productions, Grass Skirt Productions, or The Walt Disney Company. "
		+ "All related names, concepts, and trademarks remain the property of their respective owners."
	)
	disc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	disc_lbl.add_theme_font_size_override("font_size", 12)
	disc_panel.add_child(disc_lbl)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_END
	body.add_child(btn_row)

	var ok_btn := Button.new()
	ok_btn.text = "  OK  "
	ok_btn.pressed.connect(func() -> void:
		closed.emit()
		queue_free()
	)
	btn_row.add_child(ok_btn)
	ok_btn.grab_focus()
