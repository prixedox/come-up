class_name ToastFeed
extends VBoxContainer
## The message feed down the right of the screen (Hud): up to MAX toasts, newest at the bottom, each
## {sender, kind, text}. A toast stays BASE_S plus PER_CHAR_S a character, then fades; a threat (a raid
## on its way, the police closing in, a district under attack) stays pinned until the phone is opened,
## where the inbox keeps it. The same text again only refreshes the toast already showing it.
##
## Kinds: "contact" (a named contact talking), "threat", "money" (cash coming in) and "info". Main
## stamps the kind and sender on a host message from the simulation event behind it (stamp()).

const MAX := 3
const BASE_S := 3.0
const PER_CHAR_S := 0.05
const FADE_S := 0.35
const WIDTH := 380.0
const KIND_COLOURS := {
	contact = Color("8ac4ff"),
	threat = Color("ff5a4e"),
	money = Color("7ee08a"),
	info = Color(1, 1, 1, 0.55),
}
const PANEL := Color(0.04, 0.05, 0.07, 0.72)
## Simulation events that are a threat: their toast is pinned until the phone is opened. Later
## systems' threats (case steps, turf fights, an indictment) are listed by name before they exist,
## and any message played with the threat sting counts too.
const THREATS: Array[String] = [
	"raid_coming", "investigation", "raid", "case_step", "case_opened", "case_file", "audit", "indictment",
	"turf_contested", "turf_attack", "shark_collected", "contraband_seized", "crew_arrested", "crew_talked",
]
## Simulation events that bring money in: their toast is a money toast, and a big one gets a banner.
const MONEY_EVENTS: Array[String] = [
	"job_paid", "contract_paid", "contraband_paid", "heist_done", "story_done", "laundered", "business_takings",
	"raid_beaten", "opportunity_done", "gig_done", "truce_accepted",
]
## A take at least this big gets a banner across the middle of the screen.
const BANNER_AT := 5000
## The banner's name for a money event that names nothing itself.
const EVENT_NAMES := {
	job_paid = "The fixer's job", contract_paid = "Contract", contraband_paid = "Dorn's load", laundered = "Laundering",
	business_takings = "The businesses", raid_beaten = "Raid beaten", truce_accepted = "Truce",
}

## The phone (Hud.watch_phone): opening it clears the pins.
var phone: Control
## {panel, text, left (seconds, ignored while pinned), pinned}
var _toasts: Array[Dictionary] = []


func _init() -> void:
	name = "ToastFeed"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size.x = WIDTH
	add_theme_constant_override("separation", 6)
	set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE)
	grow_horizontal = Control.GROW_DIRECTION_BEGIN
	position += Vector2(-20, 220)


## How long a toast of `text` stays up.
static func seconds_for(text: String) -> float:
	return BASE_S + PER_CHAR_S * text.length()


## The kind of toast simulation event `source` makes, from `sender` ("Street" or "" for nobody):
## a threat, money, a contact's message or plain news.
static func kind_of(source: Dictionary, sender: String, cue := "") -> String:
	var ev := String(source.get("ev", ""))
	if ev in THREATS or cue == String(CrimeSounds.THREAT):
		return "threat"
	if ev in MONEY_EVENTS:
		return "money"
	if sender != "" and sender != "Street":
		return "contact"
	return "info"


## Host: writes onto `shown` (a "done" event put into words from simulation event `source`) who it
## is from, its kind and, for a take of BANNER_AT or more, the banner every player sees.
static func stamp(shown: Dictionary, source: Dictionary) -> void:
	var sender := Inbox.sender_of(source, String(shown.get("text", "")))
	if not shown.has("sender"):
		shown.sender = sender
	if not shown.has("kind"):
		shown.kind = kind_of(source, sender, String(shown.get("cue", "")))
	var banner := banner_of(source)
	if banner != "":
		shown.banner = banner


## The banner for simulation event `e`, or "" when it isn't money or not enough of it.
static func banner_of(e: Dictionary) -> String:
	var ev := String(e.get("ev", ""))
	if not ev in MONEY_EVENTS:
		return ""
	var amount := 0
	for field in ["take", "pay", "value", "amount"]:
		if e.get(field) is int or e.get(field) is float:
			amount = int(e[field])
			break
	if amount < BANNER_AT:
		return ""
	var what: String = EVENT_NAMES.get(ev, "Big score")
	if e.get("heist") is String and Heists.LIST.has(e.heist):
		what = Heists.name_of(e.heist)
	elif e.get("name") is String and e.name != "":
		what = e.name
	elif e.get("title") is String and e.title != "":
		what = e.title
	return "%s   +%s" % [what.to_upper(), Ledger.money(amount)]


## Shows `text` from `sender` ("" for none) as a toast of `kind`.
func push(text: String, sender := "", kind := "info") -> void:
	if text == "":
		return
	if not KIND_COLOURS.has(kind):
		kind = "info"
	for t in _toasts:
		if t.text == text:
			t.left = seconds_for(text)
			var shown: Control = t.panel
			shown.modulate.a = 1.0
			return
	var pinned := kind == "threat"
	if _toasts.size() >= MAX:
		# The oldest that isn't pinned goes first; with every slot pinned, the oldest pin does.
		var drop: Dictionary = _toasts[0]
		for t in _toasts:
			if not t.pinned:
				drop = t
				break
		_drop(drop)
	var panel := _panel(text, sender, kind)
	add_child(panel)
	_toasts.append({panel = panel, text = text, left = seconds_for(text), pinned = pinned})


## The phone was opened: the pinned threats have been seen, and fade like the rest.
func unpin() -> void:
	for t in _toasts:
		if t.pinned:
			t.pinned = false
			t.left = minf(t.left, BASE_S)


## Toasts on screen now, oldest first (for tests and the HUD's text form).
func texts() -> Array[String]:
	var out: Array[String] = []
	for t in _toasts:
		out.append(t.text)
	return out


func _process(delta: float) -> void:
	if phone != null and phone.visible:
		unpin()
	for t in _toasts.duplicate():
		if t.pinned:
			continue
		t.left -= delta
		var panel: Control = t.panel
		panel.modulate.a = clampf(t.left / FADE_S, 0.0, 1.0)
		if t.left <= 0.0:
			_drop(t)


func _drop(t: Dictionary) -> void:
	_toasts.erase(t)
	var panel: Control = t.panel
	remove_child(panel)
	panel.queue_free()


func _panel(text: String, sender: String, kind: String) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := StyleBoxFlat.new()
	box.bg_color = PANEL
	box.set_corner_radius_all(6)
	box.set_content_margin_all(10)
	box.border_width_left = 4
	box.border_color = KIND_COLOURS[kind]
	panel.add_theme_stylebox_override("panel", box)
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 2)
	panel.add_child(column)
	if sender != "" or kind == "threat":
		var head := Label.new()
		head.text = ("%s%s" % [sender.to_upper(), "  !" if kind == "threat" else ""]).strip_edges()
		head.add_theme_font_size_override("font_size", 13)
		head.add_theme_color_override("font_color", KIND_COLOURS[kind] if kind != "info" else Color(1, 1, 1, 0.7))
		column.add_child(head)
	var body := Label.new()
	body.text = text
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.custom_minimum_size.x = WIDTH - 24.0
	body.add_theme_font_size_override("font_size", 17)
	body.add_theme_color_override("font_color", Color("ffe08a") if kind == "info" else Color.WHITE)
	body.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	body.add_theme_constant_override("shadow_offset_x", 1)
	body.add_theme_constant_override("shadow_offset_y", 1)
	column.add_child(body)
	return panel
