class_name DirectorJob
extends WorldJob
## The director's cards as the players meet them: the open opportunities on the phone, the lines its
## events read as, and the money wire (an ExtraPlaces mark in Old Town) where a crew family debt is paid
## (F sends director_pay).

const WIRE := "wire"


func setup(game: Main) -> void:
	super(game)
	name = "DirectorJob"


func spot(at: Vector3) -> String:
	return WIRE if near(at, main.places.extra_at(WIRE)) else ""


func act(_spot_id := "") -> void:
	var debt := _debt()
	if debt.is_empty():
		main._say("Money wire: nobody you know is waiting on money.")
		return
	Net.request_op({op = "director_pay", card = debt.card})


func prompt(_spot_id := "") -> String:
	var debt := _debt()
	if debt.is_empty():
		return "Money wire: nobody's waiting on money from you"
	return "F  Wire $%d (%s, by %s)" % [debt.price, debt.name, Main._clock(debt.due)]


func phone_lines(view: Dictionary) -> Array[String]:
	var lines: Array[String] = []
	for o: Dictionary in view.get("opportunities", []):
		var count: String = " (%d/%d)" % [o.progress, o.count] if int(o.count) > 1 else ""
		var reward: String = " Pays %s." % o.reward if o.reward != "" else ""
		lines.append("Tip: %s%s. %s%s By %s." % [o.name, count, o.brief, reward, Main._clock(o.due)])
	for flag: String in view.get("ext", {}).get(Director.KEY, {}).get("mods", {}):
		var card: Dictionary = Director.CARDS.get(_card_of_flag(flag), {})
		if not card.is_empty():
			lines.append("City: %s, till the end of day %d." % [card.name, int(view.ext[Director.KEY].mods[flag].until) + 1])
	return lines


func event_text(e: Dictionary) -> String:
	match e.get("ev", ""):
		"opportunity_new":
			var reward: String = " Pays %s." % e.reward if e.get("reward", "") != "" else ""
			return "Tip: %s. %s%s By %s (Tab)." % [e.name, e.brief, reward, Main._clock(e.due)]
		"opportunity_done":
			if e.get("paid", 0) > 0:
				return "Wired $%d. %s's family is square, and %s knows who to thank." % [e.paid, e.crew, e.crew] if e.get("crew", "") != "" \
					else "Wired $%d." % e.paid
			if e.get("heat_off", 0) > 0:
				return "%s: a quiet day, as promised. Some files went missing: heat -%d." % [e.name, e.heat_off]
			if e.get("pay", 0) > 0:
				return "%s done: $%d on top." % [e.name, e.pay]
			return "%s: that's dealt with. The car's gone before anyone traced it." % e.name if e.card == "flagged_car" \
				else "%s: done." % e.name
		"opportunity_expired":
			if e.get("why", "") == "crime":
				return "%s: you couldn't keep your head down. The files stay where they are." % e.name
			if e.get("why", "") == "gone":
				return "%s: they're not your crew any more. Not your problem." % e.name
			if e.has("crew"):
				return "Nobody paid %s's family. %s won't forget it." % [e.crew, e.crew]
			if e.has("lost"):
				return "The flagged car's VIN went round every garage in town: it's worth $%d less now." % e.lost
			return "%s: too late, the chance is gone." % e.name
		"festival":
			return "Festival downtown for %d days: the clubs pay %d%% more for neon and halo there." % [e.days, roundi((e.mult - 1.0) * 100)]
		"shortage":
			return "Ingredient shortage: cooking costs %d%% more for %d days." % [roundi((e.mult - 1.0) * 100), e.days]
	return ""


## The open crew family debt from the view, or {}.
func _debt() -> Dictionary:
	for o: Dictionary in main.view.get("opportunities", []):
		if int(o.get("price", 0)) > 0:
			return o
	return {}


static func _card_of_flag(flag: String) -> String:
	for id: String in Director.CARDS:
		if Director.CARDS[id].get("flag", "") == flag:
			return id
	return ""
