class_name SplitFlapClock
extends Control

const GLYPH_PATHS: Array[String] = [
	"res://assets/textures/glyphs/glyph_0_s29.svg",
	"res://assets/textures/glyphs/glyph_1_z7.svg",
	"res://assets/textures/glyphs/glyph_2_u28.svg",
	"res://assets/textures/glyphs/glyph_3_g1.svg",
	"res://assets/textures/glyphs/glyph_4_z6.svg",
]

var _digits: Array[SplitFlapDigit] = []
var _glyph_textures: Array[Texture2D] = []
var _is_cascading: bool = false
var _is_failed: bool = false
var _cascade_timer: float = 0.0
var _cascade_step: int = 0
var _cascade_target_chars: Array[String] = ["1", "0", "8", "0", "0"]
var _cascade_to_glyphs: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for path in GLYPH_PATHS:
		var tex := load(path) as Texture2D
		_glyph_textures.append(tex)
	_build_flaps()


func _build_flaps() -> void:
	for child in get_children():
		child.queue_free()
	_digits.clear()

	# Inner margin inside the physical gunmetal wall clock box
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 8)
	margin.add_theme_constant_override("margin_right", 8)
	margin.add_theme_constant_override("margin_top", 6)
	margin.add_theme_constant_override("margin_bottom", 6)
	add_child(margin)

	var hbox := HBoxContainer.new()
	hbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	hbox.add_theme_constant_override("separation", 6)
	margin.add_child(hbox)

	var initial := ["1", "0", "8", "0", "0"]
	for i in range(5):
		if i == 3:
			# Mechanical divider bar separating 3-digit minutes (white on black) from 2-digit seconds (black on white)
			var divider := ColorRect.new()
			divider.custom_minimum_size = Vector2(10, 0)
			divider.color = Color(0.05, 0.055, 0.06)
			hbox.add_child(divider)

		var flap := SplitFlapDigit.new()
		flap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		flap.size_flags_vertical = Control.SIZE_EXPAND_FILL
		hbox.add_child(flap)

		var pal := SplitFlapDigit.CardPalette.MINUTES_DARK if i < 3 else SplitFlapDigit.CardPalette.SECONDS_LIGHT
		flap.configure(pal, initial[i])
		_digits.append(flap)


func set_time_immediate(minutes: int, seconds: int) -> void:
	_is_cascading = false
	_is_failed = false
	var chars := _format_chars(minutes, seconds)
	for i in range(5):
		var pal := SplitFlapDigit.CardPalette.MINUTES_DARK if i < 3 else SplitFlapDigit.CardPalette.SECONDS_LIGHT
		_digits[i].set_digit_immediate(chars[i], pal)


func update_time(minutes: int, seconds: int) -> int:
	if _is_cascading or _is_failed:
		return 0
	var chars := _format_chars(minutes, seconds)
	var flipped_count := 0
	for i in range(5):
		if _digits[i].flip_to_digit(chars[i], 0.115):
			flipped_count += 1
	return flipped_count


func play_reset_cascade() -> void:
	_is_failed = false
	_is_cascading = true
	_cascade_to_glyphs = false
	_cascade_timer = 0.0
	_cascade_step = 0
	_cascade_target_chars = ["1", "0", "8", "0", "0"]


func trigger_hieroglyph_failure() -> void:
	_is_failed = true
	_is_cascading = true
	_cascade_to_glyphs = true
	_cascade_timer = 0.0
	_cascade_step = 0


func _process(delta: float) -> void:
	if not _is_cascading:
		return

	_cascade_timer += delta
	var step_interval := 0.068
	if _cascade_timer < step_interval:
		return
	_cascade_timer -= step_interval
	_cascade_step += 1

	var total_steps := 11 if _cascade_to_glyphs else 9
	for i in range(5):
		var settle_step := (total_steps - 4) + i
		if _cascade_step < settle_step:
			var rand_digit := str((_cascade_step * 3 + i * 7) % 10)
			if _cascade_to_glyphs and _cascade_step >= settle_step - 2 and i < _glyph_textures.size():
				# Flicker into glyph palette just before settling
				var gpal := SplitFlapDigit.CardPalette.GLYPH_BLACK_RED if i < 3 else SplitFlapDigit.CardPalette.GLYPH_RED_BLACK
				_digits[i].flip_to_digit(rand_digit, 0.055, gpal)
			else:
				_digits[i].flip_to_digit(rand_digit, 0.055)
		elif _cascade_step == settle_step:
			if _cascade_to_glyphs and i < _glyph_textures.size():
				var gpal := SplitFlapDigit.CardPalette.GLYPH_BLACK_RED if i < 3 else SplitFlapDigit.CardPalette.GLYPH_RED_BLACK
				_digits[i].flip_to_texture(_glyph_textures[i], gpal, 0.11)
			else:
				var npal := SplitFlapDigit.CardPalette.MINUTES_DARK if i < 3 else SplitFlapDigit.CardPalette.SECONDS_LIGHT
				_digits[i].flip_to_digit(_cascade_target_chars[i], 0.10, npal)

	if _cascade_step >= total_steps + 1:
		_is_cascading = false


func _format_chars(minutes: int, seconds: int) -> Array[String]:
	var m_str := "%03d" % clampi(minutes, 0, 999)
	var s_str := "%02d" % clampi(seconds, 0, 59)
	return [
		m_str.substr(0, 1),
		m_str.substr(1, 1),
		m_str.substr(2, 1),
		s_str.substr(0, 1),
		s_str.substr(1, 1),
	]
