class_name SplitFlapDigit
extends Control

enum CardPalette {
	MINUTES_DARK,      # White digit on matte black flap (flaps 0, 1, 2)
	SECONDS_LIGHT,     # Black digit on aged off-white flap (flaps 3, 4)
	GLYPH_BLACK_RED,   # Red hieroglyph on black flap (failure flaps 0, 1, 2)
	GLYPH_RED_BLACK,   # Black hieroglyph on crimson red flap (failure flaps 3, 4)
}


class HalfFace extends Control:
	var is_top: bool = true
	var glyph_char: String = "0"
	var glyph_tex: Texture2D = null
	var palette: int = CardPalette.MINUTES_DARK
	var shade: float = 1.0
	var font_ref: Font = null
	var full_card_size: Vector2 = Vector2(64, 96)

	func _ready() -> void:
		clip_contents = true
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var s := size
		if s.x < 2.0 or s.y < 1.0:
			return
		var c := SplitFlapDigit.palette_colors(palette)
		var bg: Color = (c["top"] if is_top else c["bottom"]) * Color(shade, shade, shade, 1.0)
		var ink: Color = c["ink"] * Color(shade, shade, shade, 1.0)
		var border: Color = c["border"] * Color(shade, shade, shade, 0.65)

		draw_rect(Rect2(Vector2.ZERO, s), bg, true)
		if is_top:
			draw_line(Vector2(0, 0.5), Vector2(s.x, 0.5), Color(1, 1, 1, 0.12), 1.0)
		else:
			draw_line(Vector2(0, s.y - 0.5), Vector2(s.x, s.y - 0.5), Color(0, 0, 0, 0.28), 1.0)
		draw_rect(Rect2(Vector2.ZERO, s), border, false, 1.0)

		var full_h := maxf(4.0, full_card_size.y)
		var y_offset := 0.0 if is_top else -full_h * 0.5

		if glyph_tex != null:
			var pad_x := full_card_size.x * 0.11
			var pad_y := full_h * 0.07
			var full_rect := Rect2(pad_x, y_offset + pad_y, full_card_size.x - pad_x * 2.0, full_h - pad_y * 2.0)
			draw_texture_rect(glyph_tex, full_rect, false, Color(shade, shade, shade, 1.0))
			return

		if glyph_char.is_empty() or font_ref == null:
			return

		var font_size := int(full_h * 0.84)
		var text_size := font_ref.get_string_size(glyph_char, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
		var ascent := font_ref.get_ascent(font_size)
		var descent := font_ref.get_descent(font_size)
		var text_x := (full_card_size.x - text_size.x) * 0.5
		var baseline_y := y_offset + full_h * 0.5 + (ascent - descent) * 0.48
		draw_string(font_ref, Vector2(text_x, baseline_y), glyph_char, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, ink)


var card_palette: int = CardPalette.MINUTES_DARK

var _current_char: String = "0"
var _prev_char: String = "0"
var _current_tex: Texture2D = null
var _prev_tex: Texture2D = null
var _current_palette: int = CardPalette.MINUTES_DARK
var _prev_palette: int = CardPalette.MINUTES_DARK

var _flip_progress: float = 1.0
var _flip_duration: float = 0.115
var _digit_font: SystemFont

var _top_static: HalfFace
var _bot_static: HalfFace
var _flap_moving: HalfFace
var _hinge_overlay: Control


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_digit_font = SystemFont.new()
	_digit_font.font_names = PackedStringArray([
		"DIN Condensed",
		"Helvetica Neue",
		"Arial Narrow",
		"Impact",
		"Liberation Sans Narrow",
		"DejaVu Sans",
		"sans-serif",
	])
	_digit_font.font_weight = 700
	_digit_font.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO

	_top_static = HalfFace.new()
	_top_static.is_top = true
	_top_static.font_ref = _digit_font
	add_child(_top_static)

	_bot_static = HalfFace.new()
	_bot_static.is_top = false
	_bot_static.font_ref = _digit_font
	add_child(_bot_static)

	_flap_moving = HalfFace.new()
	_flap_moving.font_ref = _digit_font
	_flap_moving.visible = false
	add_child(_flap_moving)

	_hinge_overlay = Control.new()
	_hinge_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hinge_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hinge_overlay.draw.connect(_draw_hinge_overlay)
	add_child(_hinge_overlay)

	resized.connect(_layout_halves)
	_layout_halves()
	_sync_faces()


static func palette_colors(pal: int) -> Dictionary:
	match pal:
		CardPalette.SECONDS_LIGHT:
			return {
				"top": Color(0.89, 0.87, 0.82),
				"bottom": Color(0.81, 0.79, 0.74),
				"ink": Color(0.07, 0.07, 0.08),
				"border": Color(0.62, 0.60, 0.56),
			}
		CardPalette.GLYPH_RED_BLACK:
			return {
				"top": Color(0.76, 0.12, 0.10),
				"bottom": Color(0.63, 0.09, 0.08),
				"ink": Color(0.06, 0.06, 0.07),
				"border": Color(0.42, 0.06, 0.05),
			}
		CardPalette.GLYPH_BLACK_RED:
			return {
				"top": Color(0.09, 0.09, 0.10),
				"bottom": Color(0.06, 0.06, 0.07),
				"ink": Color(0.85, 0.12, 0.10),
				"border": Color(0.20, 0.20, 0.22),
			}
		_:
			return {
				"top": Color(0.115, 0.12, 0.13),
				"bottom": Color(0.08, 0.085, 0.095),
				"ink": Color(0.92, 0.91, 0.87),
				"border": Color(0.21, 0.22, 0.24),
			}


func configure(palette: int, initial_char: String) -> void:
	card_palette = palette
	_current_palette = palette
	_prev_palette = palette
	_current_char = initial_char
	_prev_char = initial_char
	_current_tex = null
	_prev_tex = null
	_flip_progress = 1.0
	_sync_faces()


func set_digit_immediate(ch: String, palette_override: int = -1) -> void:
	var pal := card_palette if palette_override < 0 else palette_override
	_current_char = ch
	_prev_char = ch
	_current_tex = null
	_prev_tex = null
	_current_palette = pal
	_prev_palette = pal
	_flip_progress = 1.0
	_sync_faces()


func flip_to_digit(ch: String, duration: float = 0.115, palette_override: int = -1) -> bool:
	var pal := card_palette if palette_override < 0 else palette_override
	if ch == _current_char and _current_tex == null and pal == _current_palette:
		return false
	_prev_char = _current_char
	_prev_tex = _current_tex
	_prev_palette = _current_palette
	_current_char = ch
	_current_tex = null
	_current_palette = pal
	_flip_duration = maxf(0.04, duration)
	_flip_progress = 0.0
	_sync_faces()
	return true


func flip_to_texture(tex: Texture2D, palette: int, duration: float = 0.13) -> void:
	_prev_char = _current_char
	_prev_tex = _current_tex
	_prev_palette = _current_palette
	_current_char = ""
	_current_tex = tex
	_current_palette = palette
	_flip_duration = maxf(0.04, duration)
	_flip_progress = 0.0
	_sync_faces()


func _process(delta: float) -> void:
	if _flip_progress < 1.0:
		_flip_progress = minf(1.0, _flip_progress + delta / _flip_duration)
		_sync_faces()


func _layout_halves() -> void:
	if _top_static == null:
		return
	var pad := 2.0
	var card_w := maxf(4.0, size.x - pad * 2.0)
	var card_h := maxf(8.0, size.y - pad * 2.0)
	var half_h := card_h * 0.5 - 1.0
	var full_sz := Vector2(card_w, card_h)

	_top_static.position = Vector2(pad, pad)
	_top_static.size = Vector2(card_w, half_h)
	_top_static.full_card_size = full_sz

	_bot_static.position = Vector2(pad, pad + half_h + 2.0)
	_bot_static.size = Vector2(card_w, half_h)
	_bot_static.full_card_size = full_sz

	_flap_moving.size = Vector2(card_w, half_h)
	_flap_moving.full_card_size = full_sz
	_sync_faces()
	queue_redraw()
	if _hinge_overlay:
		_hinge_overlay.queue_redraw()


func _sync_faces() -> void:
	if _top_static == null:
		return
	var pad := 2.0
	var card_h := maxf(8.0, size.y - pad * 2.0)
	var half_h := card_h * 0.5 - 1.0

	if _flip_progress >= 1.0:
		_top_static.glyph_char = _current_char
		_top_static.glyph_tex = _current_tex
		_top_static.palette = _current_palette
		_top_static.shade = 1.0

		_bot_static.glyph_char = _current_char
		_bot_static.glyph_tex = _current_tex
		_bot_static.palette = _current_palette
		_bot_static.shade = 1.0

		_flap_moving.visible = false
	elif _flip_progress < 0.5:
		var k := _flip_progress * 2.0
		var sy := maxf(0.02, cos(k * PI * 0.5))

		_top_static.glyph_char = _current_char
		_top_static.glyph_tex = _current_tex
		_top_static.palette = _current_palette
		_top_static.shade = 1.0

		_bot_static.glyph_char = _prev_char
		_bot_static.glyph_tex = _prev_tex
		_bot_static.palette = _prev_palette
		_bot_static.shade = 1.0

		_flap_moving.visible = true
		_flap_moving.is_top = true
		_flap_moving.glyph_char = _prev_char
		_flap_moving.glyph_tex = _prev_tex
		_flap_moving.palette = _prev_palette
		_flap_moving.shade = 1.0 - 0.45 * k
		_flap_moving.pivot_offset = Vector2(0.0, half_h)
		_flap_moving.position = Vector2(pad, pad)
		_flap_moving.scale = Vector2(1.0, sy)
	else:
		var k := (_flip_progress - 0.5) * 2.0
		var sy := maxf(0.02, sin(k * PI * 0.5))

		_top_static.glyph_char = _current_char
		_top_static.glyph_tex = _current_tex
		_top_static.palette = _current_palette
		_top_static.shade = 1.0

		_bot_static.glyph_char = _prev_char
		_bot_static.glyph_tex = _prev_tex
		_bot_static.palette = _prev_palette
		_bot_static.shade = 0.72 + 0.28 * k

		_flap_moving.visible = true
		_flap_moving.is_top = false
		_flap_moving.glyph_char = _current_char
		_flap_moving.glyph_tex = _current_tex
		_flap_moving.palette = _current_palette
		_flap_moving.shade = 0.65 + 0.35 * k
		_flap_moving.pivot_offset = Vector2(0.0, 0.0)
		_flap_moving.position = Vector2(pad, pad + half_h + 2.0)
		_flap_moving.scale = Vector2(1.0, sy)

	_top_static.queue_redraw()
	_bot_static.queue_redraw()
	if _flap_moving.visible:
		_flap_moving.queue_redraw()


func _draw() -> void:
	# Deep mechanical recess behind card
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.025, 0.028, 0.032), true)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.16, 0.17, 0.19), false, 1.0)


func _draw_hinge_overlay() -> void:
	var s := _hinge_overlay.size
	var mid_y := s.y * 0.5
	var pad := 2.0
	# Central mechanical split seam + subtle cast hinge shadow
	_hinge_overlay.draw_rect(Rect2(pad, mid_y - 1.5, s.x - pad * 2.0, 3.0), Color(0.02, 0.02, 0.024), true)
	_hinge_overlay.draw_rect(Rect2(pad, mid_y + 1.5, s.x - pad * 2.0, 3.5), Color(0.0, 0.0, 0.0, 0.30), true)

	# Brushed steel side pivot pins
	var pin_w := 4.0
	var pin_h := 9.0
	_hinge_overlay.draw_rect(Rect2(pad - 1.0, mid_y - pin_h * 0.5, pin_w, pin_h), Color(0.28, 0.30, 0.33), true)
	_hinge_overlay.draw_rect(Rect2(s.x - pad - pin_w + 1.0, mid_y - pin_h * 0.5, pin_w, pin_h), Color(0.28, 0.30, 0.33), true)
