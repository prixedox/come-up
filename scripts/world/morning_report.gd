class_name MorningReport
extends Node
## Shows each player last night's books (the Ledger's day_report, read from the view) as a card,
## once a day: on the first moment after the wake hour (07:00, so waking at the motel shows it) when
## the player isn't driving, in trouble, down, or reading something else.

const CHECK_S := 0.5

var main: Main
## The report day this player has seen, so it shows once.
var _shown_day := -1
var _check_s := 0.0


func setup(game: Main) -> void:
	main = game


func _process(delta: float) -> void:
	_check_s -= delta
	if _check_s > 0.0 or main == null or main.view.is_empty():
		return
	_check_s = CHECK_S
	var report := Ledger.last(main.view)
	if report.is_empty():
		return
	var day := int(report.get("day", -1))
	var minute := int(main.view.get("minute", 0))
	# Only today's report (the one written at the midnight just gone), from the wake hour on.
	if day == _shown_day or minute / HustlerConfig.MINUTES_PER_DAY != day:
		return
	if minute % HustlerConfig.MINUTES_PER_DAY < main.config.wake_hour * 60:
		return
	if _busy():
		return
	_shown_day = day
	SummaryPanel.open(main.overlay, SummaryPanel.day_report(report))


## Not now: at the wheel, wanted or mid-job, down, in the phone or the map, or reading another card.
func _busy() -> bool:
	if main.seat.car != null or main._tense() or main.phone.visible or main.pause_menu.visible:
		return true
	if main.down_screen != null and main.down_screen.active():
		return true
	if main.city_map != null and main.city_map.visible:
		return true
	return main.overlay.get_children().any(func(c: Node) -> bool: return c is SummaryPanel)
