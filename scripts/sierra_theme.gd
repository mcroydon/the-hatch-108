class_name SierraTheme
extends RefCounted

# Classic mid-1990s Sierra On-Line SVGA (SCI32 / Phantasmagoria / Rama) beveled chrome colors
const BAR_BG := Color(0.73, 0.74, 0.72)
const PANEL_BG := Color(0.76, 0.77, 0.74)
const PANEL_DARK := Color(0.16, 0.17, 0.16)
const TITLEBAR_BG := Color(0.14, 0.22, 0.34)
const TITLEBAR_DANGER := Color(0.50, 0.10, 0.09)
const BEVEL_LIGHT := Color(0.95, 0.95, 0.93)
const BEVEL_SHADOW := Color(0.32, 0.33, 0.31)
const BEVEL_DEEP := Color(0.10, 0.10, 0.10)
const INK_DARK := Color(0.08, 0.09, 0.08)
const INK_MUTED := Color(0.28, 0.29, 0.27)
const INK_LIGHT := Color(0.94, 0.94, 0.90)
const ACCENT_GREEN := Color(0.12, 0.44, 0.18)


static func create_ui_font(weight: int = 500) -> SystemFont:
	var f := SystemFont.new()
	f.font_names = PackedStringArray([
		"Chicago",
		"Geneva",
		"Tahoma",
		"Verdana",
		"Liberation Sans",
		"DejaVu Sans",
		"Helvetica Neue",
		"sans-serif",
	])
	f.font_weight = weight
	return f


static func create_serif_font(weight: int = 700) -> SystemFont:
	var f := SystemFont.new()
	f.font_names = PackedStringArray([
		"Georgia",
		"Times New Roman",
		"Liberation Serif",
		"DejaVu Serif",
		"serif",
	])
	f.font_weight = weight
	return f


static func create_mono_font(weight: int = 600) -> SystemFont:
	var f := SystemFont.new()
	f.font_names = PackedStringArray([
		"Menlo",
		"Consolas",
		"Liberation Mono",
		"DejaVu Sans Mono",
		"Courier New",
		"monospace",
	])
	f.font_weight = weight
	return f


static func make_bevel_box(
	bg: Color = PANEL_BG,
	raised: bool = true,
	border_px: int = 2,
	pad_h: int = 10,
	pad_v: int = 6
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_width_left = border_px
	sb.border_width_top = border_px
	sb.border_width_right = border_px
	sb.border_width_bottom = border_px
	sb.border_color = BEVEL_LIGHT if raised else BEVEL_SHADOW
	sb.shadow_size = 0
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	return sb


static func build_theme() -> Theme:
	var theme := Theme.new()
	var ui_font := create_ui_font(500)
	theme.default_font = ui_font
	theme.default_font_size = 14

	# Classic beveled Sierra push button
	var btn_normal := make_bevel_box(Color(0.78, 0.79, 0.76), true, 2, 14, 6)
	var btn_hover := make_bevel_box(Color(0.84, 0.85, 0.82), true, 2, 14, 6)
	var btn_pressed := make_bevel_box(Color(0.66, 0.67, 0.64), false, 2, 14, 6)
	var btn_disabled := make_bevel_box(Color(0.70, 0.70, 0.68), true, 2, 14, 6)

	theme.set_stylebox("normal", "Button", btn_normal)
	theme.set_stylebox("hover", "Button", btn_hover)
	theme.set_stylebox("pressed", "Button", btn_pressed)
	theme.set_stylebox("disabled", "Button", btn_disabled)
	theme.set_stylebox("focus", "Button", btn_hover)
	theme.set_color("font_color", "Button", INK_DARK)
	theme.set_color("font_hover_color", "Button", INK_DARK)
	theme.set_color("font_pressed_color", "Button", INK_DARK)
	theme.set_color("font_focus_color", "Button", INK_DARK)
	theme.set_color("font_hover_pressed_color", "Button", INK_DARK)
	theme.set_color("font_disabled_color", "Button", Color(0.42, 0.43, 0.41))

	# MenuButton (flat in top menu bar until hovered)
	var mb_normal := StyleBoxEmpty.new()
	mb_normal.content_margin_left = 10
	mb_normal.content_margin_right = 10
	mb_normal.content_margin_top = 3
	mb_normal.content_margin_bottom = 3
	var mb_hover := StyleBoxFlat.new()
	mb_hover.bg_color = TITLEBAR_BG
	mb_hover.content_margin_left = 10
	mb_hover.content_margin_right = 10
	mb_hover.content_margin_top = 3
	mb_hover.content_margin_bottom = 3

	theme.set_stylebox("normal", "MenuButton", mb_normal)
	theme.set_stylebox("hover", "MenuButton", mb_hover)
	theme.set_stylebox("pressed", "MenuButton", mb_hover)
	theme.set_stylebox("focus", "MenuButton", mb_normal)
	theme.set_color("font_color", "MenuButton", INK_DARK)
	theme.set_color("font_hover_color", "MenuButton", INK_LIGHT)
	theme.set_color("font_pressed_color", "MenuButton", INK_LIGHT)

	# PopupMenu
	var pm_panel := make_bevel_box(Color(0.80, 0.81, 0.78), true, 2, 4, 4)
	var pm_hover := StyleBoxFlat.new()
	pm_hover.bg_color = TITLEBAR_BG
	theme.set_stylebox("panel", "PopupMenu", pm_panel)
	theme.set_stylebox("hover", "PopupMenu", pm_hover)
	theme.set_color("font_color", "PopupMenu", INK_DARK)
	theme.set_color("font_hover_color", "PopupMenu", INK_LIGHT)
	theme.set_color("font_disabled_color", "PopupMenu", Color(0.45, 0.45, 0.44))

	# LineEdit (recessed white/cream field)
	var le_normal := make_bevel_box(Color(0.95, 0.95, 0.92), false, 2, 8, 5)
	var le_readonly := make_bevel_box(Color(0.84, 0.85, 0.82), false, 2, 8, 5)
	theme.set_stylebox("normal", "LineEdit", le_normal)
	theme.set_stylebox("focus", "LineEdit", le_normal)
	theme.set_stylebox("read_only", "LineEdit", le_readonly)
	theme.set_color("font_color", "LineEdit", INK_DARK)
	theme.set_color("font_uneditable_color", "LineEdit", Color(0.36, 0.37, 0.35))
	theme.set_color("font_placeholder_color", "LineEdit", Color(0.48, 0.48, 0.46))
	theme.set_color("font_selected_color", "LineEdit", INK_LIGHT)
	theme.set_color("selection_color", "LineEdit", TITLEBAR_BG)
	theme.set_color("caret_color", "LineEdit", INK_DARK)

	# Labels
	theme.set_color("font_color", "Label", INK_DARK)
	return theme


static func apply_full_rect(ctrl: Control) -> void:
	ctrl.anchor_left = 0.0
	ctrl.anchor_top = 0.0
	ctrl.anchor_right = 1.0
	ctrl.anchor_bottom = 1.0
	ctrl.offset_left = 0.0
	ctrl.offset_top = 0.0
	ctrl.offset_right = 0.0
	ctrl.offset_bottom = 0.0


static func create_sierra_window(title_text: String, width: int, height: int, danger: bool = false) -> Dictionary:
	var backdrop := ColorRect.new()
	apply_full_rect(backdrop)
	backdrop.color = Color(0.0, 0.0, 0.0, 0.56)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP

	var center := CenterContainer.new()
	apply_full_rect(center)
	backdrop.add_child(center)

	# Outer dark frame for crisp 1995 Sierra window drop border
	var outer := PanelContainer.new()
	outer.custom_minimum_size = Vector2(width, height)
	var outer_sb := StyleBoxFlat.new()
	outer_sb.bg_color = PANEL_BG
	outer_sb.border_width_left = 2
	outer_sb.border_width_top = 2
	outer_sb.border_width_right = 3
	outer_sb.border_width_bottom = 3
	outer_sb.border_color = BEVEL_DEEP
	outer_sb.shadow_color = Color(0, 0, 0, 0.55)
	outer_sb.shadow_size = 10
	outer_sb.shadow_offset = Vector2(6, 6)
	outer.add_theme_stylebox_override("panel", outer_sb)
	center.add_child(outer)

	var inner_margin := MarginContainer.new()
	inner_margin.add_theme_constant_override("margin_left", 3)
	inner_margin.add_theme_constant_override("margin_right", 3)
	inner_margin.add_theme_constant_override("margin_top", 3)
	inner_margin.add_theme_constant_override("margin_bottom", 3)
	outer.add_child(inner_margin)

	var root_vbox := VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 0)
	inner_margin.add_child(root_vbox)

	# Classic Sierra window titlebar
	var title_panel := PanelContainer.new()
	var tb_sb := StyleBoxFlat.new()
	tb_sb.bg_color = TITLEBAR_DANGER if danger else TITLEBAR_BG
	tb_sb.content_margin_left = 10
	tb_sb.content_margin_right = 10
	tb_sb.content_margin_top = 5
	tb_sb.content_margin_bottom = 5
	title_panel.add_theme_stylebox_override("panel", tb_sb)
	root_vbox.add_child(title_panel)

	var title_lbl := Label.new()
	title_lbl.text = title_text
	title_lbl.add_theme_font_override("font", create_ui_font(700))
	title_lbl.add_theme_font_size_override("font_size", 14)
	title_lbl.add_theme_color_override("font_color", INK_LIGHT)
	title_panel.add_child(title_lbl)

	# Body content margin
	var body_margin := MarginContainer.new()
	body_margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_margin.add_theme_constant_override("margin_left", 16)
	body_margin.add_theme_constant_override("margin_right", 16)
	body_margin.add_theme_constant_override("margin_top", 14)
	body_margin.add_theme_constant_override("margin_bottom", 14)
	root_vbox.add_child(body_margin)

	var body_vbox := VBoxContainer.new()
	body_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_vbox.add_theme_constant_override("separation", 10)
	body_margin.add_child(body_vbox)

	return {
		"root": backdrop,
		"body": body_vbox,
		"title_label": title_lbl,
	}
