class_name DownScreen
extends Control
## Going down: killed (HOSPITALISED) or caught (BUSTED). Main has already put the player where they
## come to (the motel, or let go by the garage); the screen drains of colour behind a vignette over
## FADE_S with the word across it, then a card lists what it cost: the cash, the car impounded, the
## heat, from the numbers the host sends back with the request's result (result(), the "down_result"
## event). Every key and button is held, and the player can't move, shoot or take a car, until they go
## on (F, E, Esc, Enter or the pad's A/B, from CARD_MIN_S after the card, or by itself after AUTO_S);
## then the colour comes back.

const HOSPITAL := "hospital"
const BUSTED := "busted"
const FADE_S := 1.2
const CARD_MIN_S := 0.8
const AUTO_S := 10.0
const CLEAR_S := 0.5
const TITLES := {hospital = "HOSPITALISED", busted = "BUSTED"}
const TINTS := {hospital = Color(0.55, 0.04, 0.04), busted = Color(0.05, 0.12, 0.5)}
const SHADER := """
shader_type canvas_item;
uniform sampler2D screen : hint_screen_texture, filter_linear;
uniform float amount : hint_range(0.0, 1.0) = 0.0;
uniform vec3 tint : source_color = vec3(0.55, 0.04, 0.04);

void fragment() {
	vec3 c = texture(screen, SCREEN_UV).rgb;
	float grey = dot(c, vec3(0.299, 0.587, 0.114));
	vec3 col = mix(c, vec3(grey) * 0.8, amount);
	float edge = smoothstep(0.25, 0.75, distance(UV, vec2(0.5)) * 1.2);
	col = mix(col, tint * 0.35, edge * amount);
	COLOR = vec4(col, 1.0);
}
"""

var main: Main
## HOSPITAL or BUSTED while down, else "".
var kind := ""
var _t := 0.0
var _result := {}
## When the last result arrived (Time.get_ticks_msec): offline the host answers before start().
var _result_ms := -100000
## Seconds left bringing the colour back after getting up, or 0.
var _clear_s := 0.0
var _veil: ColorRect
var _material: ShaderMaterial
var _title: Label
var _card: PanelContainer
var _card_text: Label


## The result a host sends the player who went down: `what` (HOSPITAL or BUSTED), the cash it cost,
## the car impounded ("" for none), the heat it added and where.
static func result(what: String, cash: int, car: String, heat: int, district: String) -> Dictionary:
	return {ev = "down_result", kind = what, cash = cash, car = car, heat = heat, district = district}


## The card's lines for going down as `what` with result `r` ({} while it is still on its way).
static func card_lines(what: String, r: Dictionary) -> Array[String]:
	var lines: Array[String] = []
	if r.is_empty():
		lines.append("Counting the damage...")
		return lines
	var cash := int(r.get("cash", 0))
	if what == HOSPITAL:
		lines.append("The doctor who doesn't ask questions:  %s" % Ledger.money(-cash) if cash > 0 else "The doctor patched you up for nothing.")
		lines.append("The police lost you while you were out.")
		lines.append("You wake up outside the hospital." if District.slice else "You wake up at the motel.")
	else:
		lines.append("Fine:  %s" % Ledger.money(-cash) if cash > 0 else "No fine: you had nothing on you.")
		var car := String(r.get("car", ""))
		if car != "":
			lines.append("Impounded: the %s you were in." % car.to_lower())
		var heat := int(r.get("heat", 0))
		var district := String(r.get("district", ""))
		var where: String = " in %s" % Districts.name_of(district) if district in Districts.LIST else ""
		if heat > 0:
			lines.append("Heat +%d%s: they know your face now." % [heat, where])
		lines.append("A night in the cells, then they let you go outside the station." if District.slice else "A night in the cells, then they let you go by the garage.")
	return lines


func _init() -> void:
	name = "DownScreen"
	visible = false
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_veil = ColorRect.new()
	_veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader := Shader.new()
	shader.code = SHADER
	_material = ShaderMaterial.new()
	_material.shader = shader
	_veil.material = _material
	add_child(_veil)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 72)
	_title.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_title.add_theme_constant_override("outline_size", 12)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_title.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_title.position.y = 170
	add_child(_title)
	_card = PanelContainer.new()
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.04, 0.05, 0.07, 0.88)
	box.set_corner_radius_all(10)
	box.set_content_margin_all(18)
	_card.add_theme_stylebox_override("panel", box)
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.custom_minimum_size = Vector2(560, 0)
	_card.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_card.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(_card)
	_card_text = Label.new()
	_card_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_card_text.add_theme_font_size_override("font_size", 20)
	_card.add_child(_card_text)


func setup(game: Main) -> void:
	main = game


## Down as `what` (HOSPITAL or BUSTED). Ignored while already down.
func start(what: String) -> void:
	if kind != "":
		return
	kind = what
	# A result for this fall may have come first (offline the request is answered at once).
	if String(_result.get("kind", "")) != what or Time.get_ticks_msec() - _result_ms > 3000:
		_result = {}
	_t = 0.0
	_clear_s = 0.0
	visible = true
	_title.text = TITLES.get(what, what.to_upper())
	_title.add_theme_color_override("font_color", Color("ff5a4e") if what == HOSPITAL else Color("8ab4ff"))
	_title.modulate.a = 0.0
	_card.visible = false
	_material.set_shader_parameter("amount", 0.0)
	_material.set_shader_parameter("tint", TINTS.get(what, Color.BLACK))
	if main.phone.visible:
		main.phone.close()
	if main.city_map != null and main.city_map.visible:
		main.city_map.close()
	main._hold_still(true)
	main.arsenal.set_enabled(false)
	main.camera.sensitivity = 0.0


## The host's numbers for this fall ("down_result"); they fill the card.
func take_result(event: Dictionary) -> void:
	_result = event
	_result_ms = Time.get_ticks_msec()
	if kind != "" and String(event.get("kind", "")) == kind:
		_card_text.text = "\n".join(card_lines(kind, _result)) + "\n\n(F to go on)"


## Down and not yet back on their feet.
func active() -> bool:
	return kind != ""


func _process(delta: float) -> void:
	if kind == "":
		if _clear_s > 0.0:
			_clear_s -= delta
			_material.set_shader_parameter("amount", clampf(_clear_s / CLEAR_S, 0.0, 1.0))
			_title.modulate.a = clampf(_clear_s / CLEAR_S, 0.0, 1.0)
			if _clear_s <= 0.0:
				visible = false
		return
	_t += delta
	var k := clampf(_t / FADE_S, 0.0, 1.0)
	_material.set_shader_parameter("amount", k)
	_title.modulate.a = k
	if _t >= FADE_S and not _card.visible:
		_card.visible = true
		_card_text.text = "\n".join(card_lines(kind, _result)) + ("\n\n(F to go on)" if not _result.is_empty() else "")
	if _t >= FADE_S + AUTO_S:
		_finish()


func _input(event: InputEvent) -> void:
	if kind == "":
		return
	if not (event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton or event is InputEventMouseMotion):
		return
	get_viewport().set_input_as_handled()
	if _t < FADE_S + CARD_MIN_S or not event.is_pressed() or event.is_echo():
		return
	var go := event.is_action_pressed("act") or event.is_action_pressed("use") or event.is_action_pressed("ui_accept") \
		or event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause")
	if event is InputEventJoypadButton:
		go = go or (event as InputEventJoypadButton).button_index in [JOY_BUTTON_A, JOY_BUTTON_B]
	if go:
		_finish()


## Back on their feet: the keys given back, the colour fading in.
func _finish() -> void:
	kind = ""
	_card.visible = false
	_clear_s = CLEAR_S
	_result = {}
	main._hold_still(false)
	if not main.phone.visible:
		main.arsenal.set_enabled(true)
	main.camera.sensitivity = main.settings.mouse_sensitivity
