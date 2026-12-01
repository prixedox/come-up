class_name BossDesk
extends Node
## The Boss layer in the world (milestone 15): the rivals' fronts, City Hall, putting a lieutenant in
## charge of the district the player stands in, the phone's city page and the night's news. The rules are
## Empire's; this only turns keys into requests and events into words.

var main: Main
var _shown_official := 0


func setup(game: Main) -> void:
	main = game
	name = "BossDesk"


## "front:<rival>", "city_hall" or "" for where the player stands.
func spot() -> String:
	var at := main.player.global_position
	for rival: String in main.places.fronts:
		if Main._flat(at, main.places.fronts[rival]) <= Places.REACH:
			return "front:" + rival
	if Main._flat(at, main.places.city_hall) <= Places.REACH:
		return "city_hall"
	return ""


## F: shake a front down (gun out), or buy the official on show.
func act(where: String) -> void:
	if where == "city_hall":
		Net.request_op({op = "bribe_official", official = Empire.OFFICIALS.keys()[_shown_official]})
		return
	var rival := where.trim_prefix("front:")
	if not (main.arsenal.aiming and WeaponSpecs.get_spec(main.arsenal.current).kind == &"hitscan"):
		main._say("Nobody here pays a man with empty hands. Aim a gun (right mouse), then F.")
		return
	if main.front_guards != null and not main.front_guards.clear(rival):
		main.front_guards.provoke(rival)
		main._say("%s's men are in the way. Put them down first." % Empire.RIVALS[rival].front.capitalize())
		return
	Net.request_op({op = "shakedown", rival = rival})


## G: take the peace a front's crew offered, else offer them a paid truce; or hear who else City Hall has.
func second(where: String) -> void:
	if where == "city_hall":
		_shown_official = (_shown_official + 1) % Empire.OFFICIALS.size()
		var o: Dictionary = Empire.OFFICIALS.values()[_shown_official]
		main._say("City Hall: %s, $%d clean a week: %s. F: pay. G: next." % [o.name, o.price, o.brief])
		return
	var rival := where.trim_prefix("front:")
	Net.request_op({op = "truce_accept" if not _offer(rival).is_empty() else "truce", rival = rival})


## The peace `rival` offered and that still stands ({tribute, until}), or {}.
func _offer(rival: String) -> Dictionary:
	return main.view.get("ext", {}).get("rival_moves", {}).get("offers", {}).get(rival, {})


func prompt(where: String) -> String:
	if where == "city_hall":
		var o: Dictionary = Empire.OFFICIALS.values()[_shown_official]
		return "F  Pay %s ($%d clean a week)   G  Someone else" % [o.name, o.price]
	var rival: Dictionary = Empire.RIVALS[where.trim_prefix("front:")]
	var offer := _offer(where.trim_prefix("front:"))
	if not offer.is_empty():
		return "F  Shake down %s (gun out)   G  Take their peace (they pay you $%d clean)" % [rival.front, offer.tribute]
	return "F  Shake down %s (gun out)   G  A week's peace ($%d)" % [rival.front, Empire.TRUCE_PRICE]


## G anywhere else with a worker picked (H): they run the district the player stands in.
func appoint_here(worker: Dictionary) -> void:
	if main.city == null:
		main._say("There's only one street here: nothing to run.")
		return
	Net.request_op({op = "appoint", crew = worker.id, district = District.district_at(main.player.global_position)})


## The phone's city page: each district's control, who holds it and who runs it.
func city_lines() -> Array[String]:
	var lines: Array[String] = BossJob.city_lines(main.view)
	var territory: Dictionary = main.view.get("territory", {})
	for district: String in territory:
		var t: Dictionary = territory[district]
		var rival: String = Empire.RIVALS[Empire.DISTRICTS[district].rival].name
		var held: String = "  HELD" if t.crew >= Empire.HOLD else "  their dealers undercut you" if t.rival >= Empire.HOLD else ""
		var led: String = "  run by %s" % t.lieutenant_name if t.lieutenant_name != "" else ""
		var wants: Array = Districts.LIST[district].demand.keys().filter(func(p: String) -> bool: return Districts.LIST[district].demand[p] > 1.0)
		var buys: String = "  wants %s" % ", ".join(wants.map(Drugs.name_of)) if not wants.is_empty() else ""
		lines.append("%s: you %d, %s %d%s%s%s" % [Districts.name_of(district), t.crew, rival, t.rival, held, led, buys])
	var offers: Dictionary = main.view.get("ext", {}).get("rival_moves", {}).get("offers", {})
	for rival: String in offers:
		lines.append("%s offer peace: $%d clean to you and a week's quiet, till day %d (G at %s)" % [
			Empire.RIVALS[rival].name.capitalize(), offers[rival].tribute, offers[rival].until + 1, Empire.RIVALS[rival].front])
	for official: String in main.view.get("officials", {}):
		lines.append("%s paid till day %d" % [Empire.OFFICIALS[official].name.capitalize(), main.view.officials[official] + 1])
	return lines


## The night's Boss-layer news, as the host tells every player.
func news(e: Dictionary) -> String:
	match e.ev:
		"protection":
			return "%s paid its protection: $%d." % [Districts.name_of(e.district), e.amount]
		"district_taken":
			return "%s is yours now: it pays protection every night (Tab: city)." % Districts.name_of(e.district)
		"shaken_down":
			return "%s paid up: $%d. They'll remember it." % [Empire.RIVALS[e.rival].front.capitalize(), e.take]
		"betrayed":
			return "%s sold %s to %s and walked." % [e.crew, Districts.name_of(e.district), Empire.RIVALS[e.rival].name]
		"rival_hit":
			return "%s hit back: they %s." % [Empire.RIVALS[e.rival].name.capitalize(), e.what]
		"market":
			return "Word on the street: %s is %s for a few days." % [Drugs.name_of(e.product), "wanted, prices up" if e.up else "everywhere, prices down"]
		"police_operation":
			var where: String = " in %s" % Districts.name_of(e.district) if e.get("district", "") in Districts.LIST else ""
			return "The police are running an operation%s: heat up. Lie low." % where
		"truce_offer":
			return "%s want peace: $%d and a week's quiet. Answer at their front, G." % [Empire.RIVALS[e.rival].name.capitalize(), e.tribute]
		"truce_accepted":
			return "%s paid $%d clean for the peace. Quiet from them till day %d." % [Empire.RIVALS[e.rival].name.capitalize(), e.tribute, e.until + 1]
		"truce_lapsed":
			return "%s took your silence for an answer: the offer of peace is off." % Empire.RIVALS[e.rival].name.capitalize()
		"worker_beaten":
			return "Men from %s caught %s alone and beat them: laid up till day %d, and a little less sure of you." % [
				Empire.RIVALS[e.rival].name, e.name, e.until / HustlerConfig.MINUTES_PER_DAY + 1]
		"rival_push":
			if e.lost:
				return "%s took %s back from under you: nobody of yours was running it." % [Empire.RIVALS[e.rival].name.capitalize(), Districts.name_of(e.district)]
			return "%s are pushing into %s with nobody of yours running it: you're down to %d. Put a lieutenant there (H a worker, G in the district)." % [
				Empire.RIVALS[e.rival].name.capitalize(), Districts.name_of(e.district), e.crew]
		"dealer_robbed":
			var lost: Array[String] = []
			if e.get("units", 0) > 0:
				lost.append("%d %s" % [e.units, Drugs.name_of(e.product)])
			if e.get("cash", 0) > 0:
				lost.append("$%d" % e.cash)
			var what: String = " and ".join(lost) + " gone" if not lost.is_empty() else "nothing on them to take"
			if e.get("rival", "") in Empire.RIVALS:
				return "Boys from %s jumped %s on the corner in %s: %s." % [Empire.RIVALS[e.rival].name, e.get("name", "your dealer"),
					Districts.name_of(e.district), what]
			return "%s got jumped on the corner: %s." % [e.get("name", "Your dealer"), what]
	return ""
