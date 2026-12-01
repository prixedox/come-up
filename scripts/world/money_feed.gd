class_name MoneyFeed
extends Control
## The HUD's money in motion: the dirty cash counter rolls to a new amount over COUNT_S instead of
## jumping, each change floats "+$X" (green) or "-$X" (red) beside the money label for POPUP_S, a change
## in clean money floats "+$X clean", and a big take gets a banner across the middle for BANNER_S.
## Hud feeds it the view's cash and clean money every refresh (set_money).

const COUNT_S := 0.6
const POPUP_S := 1.5
const POPUP_RISE := 34.0
const BANNER_S := 3.0
const GAIN := Color("7ee08a")
const LOSS := Color("ff5a4e")
const CLEAN := Color("8ae0d6")

## What the counter shows now (it rolls toward the cash).
var shown_cash := 0
var _label: Label
var _cash := -1
var _clean := -1
var _from := 0
var _count_t := COUNT_S
## {label, t}
var _popups: Array[Dictionary] = []
var _banner: Label
var _banner_t := 0.0


## `label` is the HUD's money label the popups float beside.
func _init(label: Label) -> void:
	name = "MoneyFeed"
	_label = label
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner = Label.new()
	_banner.add_theme_font_size_override("font_size", 40)
	_banner.add_theme_color_override("font_color", GAIN)
	_banner.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	_banner.add_theme_constant_override("outline_size", 8)
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_banner.position.y = 150
	_banner.visible = false
	add_child(_banner)


## The view's dirty cash and clean money now. The first call only sets them; later changes roll the
## counter and float a popup.
func set_money(cash: int, clean: int) -> void:
	if _cash < 0:
		_cash = cash
		_clean = clean
		shown_cash = cash
		return
	if cash != _cash:
		_from = shown_cash
		_count_t = 0.0
		_popup(cash - _cash, "")
		_cash = cash
	if clean != _clean:
		_popup(clean - _clean, " clean")
		_clean = clean


## A banner across the middle of the screen (a big take), for BANNER_S.
func banner(text: String) -> void:
	_banner.text = text
	_banner.visible = true
	_banner.modulate.a = 1.0
	_banner.scale = Vector2.ONE
	_banner_t = BANNER_S


func _process(delta: float) -> void:
	if _count_t < COUNT_S:
		_count_t = minf(_count_t + delta, COUNT_S)
		var k := _count_t / COUNT_S
		# Eases out: fast at first, settling on the amount.
		shown_cash = roundi(lerpf(_from, _cash, 1.0 - pow(1.0 - k, 3.0)))
	for p in _popups.duplicate():
		p.t += delta
		var label: Label = p.label
		label.position.y = p.y - POPUP_RISE * (p.t / POPUP_S)
		label.modulate.a = clampf(1.5 - p.t / POPUP_S * 1.5, 0.0, 1.0)
		if p.t >= POPUP_S:
			_popups.erase(p)
			label.queue_free()
	if _banner_t > 0.0:
		_banner_t -= delta
		_banner.modulate.a = clampf(_banner_t / 0.5, 0.0, 1.0)
		_banner.visible = _banner_t > 0.0


func _popup(amount: int, suffix: String) -> void:
	if amount == 0:
		return
	var label := Label.new()
	label.text = "%s%s%s" % ["+" if amount > 0 else "", Ledger.money(amount), suffix]
	label.add_theme_font_size_override("font_size", 24)
	label.add_theme_color_override("font_color", (CLEAN if suffix != "" else GAIN) if amount > 0 else LOSS)
	label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
	label.add_theme_constant_override("shadow_offset_x", 1)
	label.add_theme_constant_override("shadow_offset_y", 1)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(label)
	# Beside the money label; a second popup at once sits under the first.
	# The label is as wide as the status lines under it: measure the amount's own text.
	var at := _label.get_global_rect() if _label.is_inside_tree() else Rect2(20, 18, 120, 40)
	var width := _label.get_theme_font("font").get_string_size(_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1,
		_label.get_theme_font_size("font_size")).x
	var y := at.position.y + 4.0 + 26.0 * _popups.size()
	label.position = Vector2(at.position.x + width + 18.0, y)
	_popups.append({label = label, t = 0.0, y = y})
