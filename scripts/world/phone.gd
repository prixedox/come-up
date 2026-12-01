class_name Phone
extends PanelContainer
## The player's phone (Tab, or the pad's Back): an app bar on top and the open app below it. While it
## is open the mouse is free, the pad moves focus over its buttons (the shoulders switch apps), the
## camera doesn't turn and guns don't fire; the game never pauses for it. Tab, Esc or the pad's B
## closes it.
##
## Apps are built from the view every player has: build(view) -> Array of rows. A row is a String or
## {text, colour?, op?: Dictionary, button?: String, track?: Vector3}. A row with op has a button that
## sends op through Net.request_op, so the host checks it as it checks every request; a row with track
## has one that pins that place (Main.custom_pin) and tracks it, Vector3.ZERO clearing the pin.
## Built in: Messages (the saved inbox by sender), Jobs, Crew, Bank and City. Later tasks add theirs
## with Phone.add_app.

const WIDTH := 480.0
const BODY_HEIGHT := 440.0
const FONT_SIZE := 15
## Seconds between rebuilding the open app from the view (only when its rows changed).
const REFRESH_S := 0.25
const COLOUR_TEXT := Color(0.92, 0.92, 0.92)
const COLOUR_HEAD := Color("7ee08a")
const COLOUR_DIM := Color(0.62, 0.64, 0.68)
const COLOUR_WARN := Color("f0b44c")
const COLOUR_BAD := Color("ef6b5b")
## Dirty cash one Launder press hands to the fronts.
const LAUNDER_STEP := 500

## Apps by registration order: {id, title, build: Callable(view) -> Array}. Static so a later task's
## add_app works before or after the phone is built; built-ins come first.
static var _apps: Array[Dictionary] = []

var main: Main
## The open app's id.
var current := "messages"
var _bar: HBoxContainer
var _scroll: ScrollContainer
var _body: VBoxContainer
var _refresh_s := 0.0
var _shown_hash := 0
var _shown_app := ""
## The newest inbox minute the Messages app has shown, for the unread count on its tab.
var _read_minute := -1


## Adds (or replaces, by id) an app: `build` turns the view into rows (see the class doc).
static func add_app(id: String, title: String, build: Callable) -> void:
	for app in _apps:
		if app.id == id:
			app.title = title
			app.build = build
			return
	_apps.append({id = id, title = title, build = build})


## The registered apps' ids, in tab order.
static func app_ids() -> Array[String]:
	var ids: Array[String] = []
	for app in _apps:
		ids.append(app.id)
	return ids


## Rows as the phone draws them: each a dictionary with text (String), colour (Color), op
## (Dictionary, {} for none), button (String, "" for none) and track (Vector3, or null for none).
## Strings become plain rows; anything else is dropped. Pure, for tests.
static func format_rows(rows: Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for row: Variant in rows:
		if row is String:
			row = {text = row}
		if not row is Dictionary:
			continue
		var op: Dictionary = row.op if row.get("op") is Dictionary and row.op.get("op") is String else {}
		var track: Variant = row.track if row.get("track") is Vector3 else null
		var button := String(row.get("button", "")) if row.get("button") is String else ""
		if button == "" and not op.is_empty():
			button = "Do it"
		elif button == "" and track != null:
			button = "Clear pin" if track == Vector3.ZERO else "Track"
		if op.is_empty() and track == null:
			button = ""
		out.append({text = str(row.get("text", "")), colour = row.colour if row.get("colour") is Color else COLOUR_TEXT,
			op = op, button = button, track = track})
	return out


## The inbox (oldest first, as saved) as Messages rows: one block per sender, the sender with the
## newest message first, each block newest first. Pure, for tests.
static func message_rows(inbox: Array) -> Array:
	var order: Array[String] = []
	var by := {}
	for i in range(inbox.size() - 1, -1, -1):
		var m: Variant = inbox[i]
		if not (m is Dictionary and m.get("text") is String):
			continue
		var sender := String(m.get("sender", "Street"))
		if not by.has(sender):
			by[sender] = []
			order.append(sender)
		by[sender].append(m)
	if order.is_empty():
		return [{text = "No messages.", colour = COLOUR_DIM}]
	var rows := []
	for sender in order:
		rows.append({text = "%s (%d)" % [sender.to_upper(), by[sender].size()], colour = COLOUR_HEAD})
		for m: Dictionary in by[sender]:
			rows.append("%s  %s" % [stamp(int(m.get("minute", 0))), m.text])
	return rows


## "Day 3 14:05" for an in-game minute.
static func stamp(minute: int) -> String:
	return "Day %d %02d:%02d" % [minute / HustlerConfig.MINUTES_PER_DAY + 1, minute / 60 % 24, minute % 60]


func _init() -> void:
	name = "Phone"
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.05, 0.06, 0.08, 0.92)
	box.set_corner_radius_all(14)
	box.set_content_margin_all(14)
	add_theme_stylebox_override("panel", box)
	set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT, Control.PRESET_MODE_MINSIZE)
	grow_horizontal = Control.GROW_DIRECTION_BEGIN
	grow_vertical = Control.GROW_DIRECTION_BOTH
	position.x -= 24
	custom_minimum_size.x = WIDTH
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	add_child(column)
	_bar = HBoxContainer.new()
	_bar.add_theme_constant_override("separation", 4)
	column.add_child(_bar)
	_scroll = ScrollContainer.new()
	_scroll.custom_minimum_size = Vector2(WIDTH - 28.0, BODY_HEIGHT)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(_scroll)
	_body = VBoxContainer.new()
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.add_theme_constant_override("separation", 6)
	_scroll.add_child(_body)


## Registers the built-in apps against `game`. Call once, after adding the phone to the overlay.
func setup(game: Main) -> void:
	main = game
	add_app("messages", "Messages", _messages)
	add_app("jobs", "Jobs", _jobs)
	add_app("crew", "Crew", _crew)
	add_app("bank", "Bank", func(view: Dictionary) -> Array: return _bank(view) + Ledger.bank_rows(view))
	add_app("city", "City", _city)


func toggle() -> void:
	if visible:
		close()
	else:
		open()


func open() -> void:
	if main == null:
		return
	visible = true
	_free_mouse()
	main.arsenal.set_enabled(false)
	# Both the mouse and the right stick turn the camera through its sensitivity.
	main.camera.sensitivity = 0.0
	_shown_hash = 0
	_refresh_s = 0.0
	_rebuild()
	_focus_tab()


func close() -> void:
	if not visible:
		return
	visible = false
	main.arsenal.set_enabled(true)
	main.camera.sensitivity = main.settings.mouse_sensitivity
	if DisplayServer.get_name() != "headless" and not main.pause_menu.visible:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## Opens app `id` (no change when there is no such app).
func show_app(id: String) -> void:
	if not id in app_ids():
		return
	current = id
	_shown_hash = 0
	_rebuild()
	_focus_tab()


func _input(event: InputEvent) -> void:
	if not visible:
		return
	# The pad's Select is the map's too: with the phone up it is left for CityMap, which swaps the phone for the map.
	if event is InputEventJoypadButton and event.is_action_pressed("map"):
		return
	if event.is_action_pressed("phone") or event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()
	elif event is InputEventJoypadButton and (event.is_action_pressed("next_weapon") or event.is_action_pressed("prev_weapon")):
		var ids := app_ids()
		var step := 1 if event.is_action_pressed("next_weapon") else -1
		show_app(ids[(ids.find(current) + step + ids.size()) % ids.size()])
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if not visible:
		return
	# The pause menu captures the mouse again when it closes over the phone.
	_free_mouse()
	_refresh_s -= delta
	if _refresh_s <= 0.0:
		_refresh_s = REFRESH_S
		_rebuild()


func _free_mouse() -> void:
	if DisplayServer.get_name() != "headless" and Input.mouse_mode != Input.MOUSE_MODE_VISIBLE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## Builds the tabs and the open app's rows, when they differ from what is shown.
func _rebuild() -> void:
	if main == null:
		return
	var live: Array[Dictionary] = []
	for app in _apps:
		if (app.build as Callable).is_valid():
			live.append(app)
	if live.is_empty():
		return
	if not current in live.map(func(a: Dictionary) -> String: return a.id):
		current = live[0].id
	var app: Dictionary = live.filter(func(a: Dictionary) -> bool: return a.id == current)[0]
	var built: Variant = (app.build as Callable).call(main.view)
	var rows := format_rows(built if built is Array else [])
	if current == "messages":
		_read_minute = _newest_minute()
	var titles := live.map(func(a: Dictionary) -> String: return _tab_title(a))
	var shape := [titles, current, rows].hash()
	if shape == _shown_hash:
		return
	var at := _scroll.scroll_vertical
	var same_app := _shown_app == current
	_shown_hash = shape
	_shown_app = current
	var focused := get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	var refocus := focused != null and is_ancestor_of(focused)
	var focused_text := (focused as Button).text if focused is Button else ""
	_fill_bar(live)
	_fill_body(rows)
	if same_app:
		_scroll.set_deferred("scroll_vertical", at)
	else:
		_scroll.scroll_vertical = 0
	if refocus:
		_refocus(focused_text)


func _tab_title(app: Dictionary) -> String:
	if app.id != "messages" or main == null:
		return app.title
	var unread := (main.view.get("inbox", []) as Array).filter(func(m: Variant) -> bool:
		return m is Dictionary and int(m.get("minute", -1)) > _read_minute).size()
	return "%s (%d)" % [app.title, unread] if unread > 0 else app.title


func _newest_minute() -> int:
	var inbox: Array = main.view.get("inbox", [])
	return int(inbox.back().get("minute", -1)) if not inbox.is_empty() and inbox.back() is Dictionary else _read_minute


func _fill_bar(live: Array[Dictionary]) -> void:
	for child in _bar.get_children():
		_bar.remove_child(child)
		child.queue_free()
	for app in live:
		var tab := Button.new()
		tab.text = _tab_title(app)
		tab.toggle_mode = true
		tab.button_pressed = app.id == current
		tab.focus_mode = Control.FOCUS_ALL
		tab.add_theme_font_size_override("font_size", 13)
		tab.set_meta("app", app.id)
		var id: String = app.id
		tab.pressed.connect(func() -> void: show_app(id))
		_bar.add_child(tab)


func _fill_body(rows: Array[Dictionary]) -> void:
	for child in _body.get_children():
		_body.remove_child(child)
		child.queue_free()
	for row in rows:
		var label := Label.new()
		label.text = row.text
		label.add_theme_font_size_override("font_size", FONT_SIZE)
		label.add_theme_color_override("font_color", row.colour)
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if row.button == "":
			_body.add_child(label)
			continue
		var line := HBoxContainer.new()
		line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(label)
		var button := Button.new()
		button.text = row.button
		button.focus_mode = Control.FOCUS_ALL
		button.add_theme_font_size_override("font_size", 13)
		button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		if not (row.op as Dictionary).is_empty():
			var op: Dictionary = (row.op as Dictionary).duplicate(true)
			button.pressed.connect(func() -> void: Net.request_op(op.duplicate(true)))
		else:
			var pos: Vector3 = row.track
			button.pressed.connect(func() -> void: _track(pos))
		line.add_child(button)
		_body.add_child(line)


## Gives the pad something to move from: the open app's tab.
func _focus_tab() -> void:
	if not is_inside_tree():
		return
	for tab in _bar.get_children():
		if tab.get_meta("app", "") == current:
			(tab as Control).grab_focus()
			return


## After a rebuild, focus the button with the same text as before, else the open app's tab.
func _refocus(text: String) -> void:
	for button in _body.find_children("*", "Button", true, false):
		if (button as Button).text == text:
			(button as Control).grab_focus()
			return
	_focus_tab()


## Pins `pos` on the map and tracks it; Vector3.ZERO clears the pin.
func _track(pos: Vector3) -> void:
	main.custom_pin = pos
	if pos == Vector3.ZERO:
		main._say("Pin cleared.")
		return
	main.waypoint.track_label(Objective.PIN_LABEL)
	main._say("Pinned: tracking it (T for the others).")


# --- built-in apps --------------------------------------------------------------------

func _messages(view: Dictionary) -> Array:
	return message_rows(view.get("inbox", []))


func _jobs(view: Dictionary) -> Array:
	var rows: Array = []
	for line in main.phone_jobs():
		rows.append(line)
	var where := Objective.candidates(main, view).filter(func(c: Dictionary) -> bool: return c.kind != "pin")
	if not where.is_empty():
		rows.append({text = "WHERE TO", colour = COLOUR_HEAD})
		for c: Dictionary in where:
			rows.append({text = c.label, track = c.pos})
	if main.custom_pin != Vector3.ZERO:
		rows.append({text = "Your pin is on the map.", track = Vector3.ZERO})
	return rows if not rows.is_empty() else [{text = "Nothing on.", colour = COLOUR_DIM}]


func _crew(view: Dictionary) -> Array:
	var rows: Array = []
	var crew: Array = view.get("crew", [])
	var district := District.district_at(main.player.global_position) if main.city != null else "old_town"
	if crew.is_empty():
		rows.append({text = "No crew yet. The fixer finds people once you've made it.", colour = COLOUR_DIM})
	for worker: Dictionary in crew:
		var task: String = Main.TASK_NAMES.get(worker.task, worker.task)
		var corner: String = " in %s" % Districts.name_of(worker.corner) if worker.task == "deal" and worker.get("corner", "") in Districts.LIST else ""
		var state := ""
		if worker.jailed:
			state = "  IN THE CELLS"
		elif worker.get("benched", false):
			state = "  laid up"
		rows.append({text = "%s: %s%s, $%d a day%s" % [worker.name, task, corner, worker.wage, state],
			colour = COLOUR_BAD if worker.jailed else COLOUR_TEXT})
		if worker.jailed:
			rows.append({text = "  Pay their bail before they talk.", button = "Bail", colour = COLOUR_WARN,
				op = {op = "bail", crew = worker.id}})
		if worker.raise_asked:
			rows.append({text = "  Wants more a day, or they'll sulk.", button = "Raise", colour = COLOUR_WARN,
				op = {op = "give_raise", crew = worker.id}})
		var next: String = Crew.TASKS[(Crew.TASKS.find(worker.task) + 1) % Crew.TASKS.size()]
		var where: String = " in %s" % Districts.name_of(district) if next == "deal" else ""
		rows.append({text = "  Next: %s%s" % [Main.TASK_NAMES.get(next, next), where], button = "Assign next task",
			op = {op = "assign", crew = worker.id, task = next, district = district}})
	var people: Array = view.get("candidates", [])
	if view.get("layer_won", false) and not people.is_empty():
		rows.append({text = "LOOKING FOR WORK (the fixer vouches)", colour = COLOUR_HEAD})
		for i in people.size():
			rows.append({text = Main._describe(people[i]), button = "Sign $%d" % int(view.get("signing_fee", 0)),
				op = {op = "hire", index = i}})
	return rows


func _bank(view: Dictionary) -> Array:
	var rows: Array = [
		{text = "Dirty cash  $%d" % int(view.get("cash", 0))},
		{text = "Clean cash  $%d" % int(view.get("clean", 0))},
	]
	var debt := int(view.get("debt", 0))
	if debt > 0:
		rows.append({text = "Owed to the shark  $%d: $%d due by day %d" % [debt, int(view.get("due", 0)), int(view.get("due_day", 0))],
			colour = COLOUR_WARN})
	else:
		rows.append({text = "The shark is paid off.", colour = COLOUR_DIM})
	var wash := int(view.get("wash", 0))
	if wash <= 0:
		rows.append({text = "No front to wash money through yet (the car wash by the garage is for sale).", colour = COLOUR_DIM})
		return rows
	rows.append({text = "Fronts wash up to $%d a night." % wash})
	rows.append({text = "Washing tonight  $%d" % int(view.get("laundering", 0))})
	var amount := mini(LAUNDER_STEP, int(view.get("cash", 0)))
	rows.append({text = "Hand dirty cash to the fronts.", button = "Launder $%d" % maxi(amount, 0),
		op = {op = "launder", amount = amount}})
	return rows


func _city(view: Dictionary) -> Array:
	var lines := Array(main.boss_desk.city_lines()) + EvidenceJob.city_rows(view)
	return lines if not lines.is_empty() else [{text = "Nothing on the city yet.", colour = COLOUR_DIM}]
