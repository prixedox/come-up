class_name HustlerState
extends RefCounted
## Everything a save must hold for the Hustler layer. Plain data: no nodes.

const VERSION := 24

var version := VERSION
var minute := 0
## RandomNumberGenerator.state, so a loaded save keeps rolling the same numbers.
var rng_state := 0

var dirty_cash := 0
## Laundered money: buys what dirty cash can't (milestone 5.4).
var clean_cash := 0
## The car wash bought as a front, and the dirty cash handed to it, washed at midnight up to its
## daily capacity.
var has_front := false
var laundering := 0
## Weapons bought from the gun dealer (WeaponSpecs ids), every player's to carry.
var weapons: Array[String] = []
## Businesses.LIST ids bought at the property office.
var businesses: Array[String] = []
## A hit taken at the payphone: {district, due, pay, seed} (seed picks the target's corner), or {}.
var contract := {}
## The day the export order was last filled (one a day), or -1.
var export_done_day := -1
## Street rep (Rep): ranks and what they unlock. Saves from before it start at 0.
var rep := 0
## The drug racket: the rented flat, its plants ({planted: minute, dry_at: minute, quality}), the
## cook on the bench ({product, ready_at, quality}, or empty), product in hand by Drugs id
## ({units, quality}), and cooks done (Neon unlocks after a few).
var has_flat := false
var plants: Array[Dictionary] = []
var cook := {}
var stock := {}
var cooks_done := 0
## Heists by Heists id: {preps: [prep ids done], ready_day: day it can be hit again}. Missing = never
## planned.
var heists := {}
## Story contacts met so far, by Story id: {index: current mission, progress: count toward it}.
var story := {}
## The Boss layer (Empire): control by district, rivals' anger and truces, officials paid up to a day,
## market shifts by product.
var territory := Empire.fresh_territory()
var rivals := {varga = {anger = 0, truce_until = -1}, kings = {anger = 0, truce_until = -1}}
var officials := {}
var market := {}
## Dorn's crate on its way: {to: drop index, due: minute, value: $, truck?: true, tailed?: true (the
## police follow it: TailJob)}, or {}.
var contraband := {}
## A rival's men on their way: {rival, target: "flat"|"garage", due: minute}, or {}.
var raid := {}

var debt_balance := 0
var debt_paid_this_week := 0
var missed_payments := 0

var has_motel_room := true
var has_garage := false

var lockpick_level := 1
## Cars stolen so far; practice raises lockpick_level (HustlerConfig.thefts_for_lockpick).
var thefts := 0
var has_hacking_tool := false
## Stolen cars not yet stripped to the shell, oldest first: {id: int, tier: HustlerConfig.CarTier,
## value: int (all its parts, rolled at the theft), parts_off: int, working_until: int (in-game
## minute the part being taken off comes free, -1 when nobody works on it), place:
## HustlerSim.Place (where the current or last part was worked), work: "strip" or "revin" (what
## working_until finishes), revinned: bool (has a new VIN, a dealer will buy it whole), and where
## the world last saw it: kind (a HustlerOps.CAR_TIERS key, "" if never seen), seed (its look),
## at: [x, z, yaw] where it was left, or [] to park it by the garage}.
var stolen_cars: Array[Dictionary] = []
## The id the next stolen car gets.
var next_car_id := 1
var parts_value := 0
## Pushes made on the fence's open offer for the parts, or -1 with no offer open.
var haggle_pushes := -1
## In-game minute the fence deals again after walking off a haggle.
var fence_closed_until := 0
## The other fences (HustlerSim.FENCES ids bar Old Town's): id -> in-game minute he deals again.
var fences := {}

var has_printer := false
## {ready_at_minute: int, quality: float} while a batch prints, else empty.
var batch := {}
## {face_value: int, quality: float}, quality 0..1.
var fake_cash: Array[Dictionary] = []

## Index into Jobs.LIST of the fixer's next job (past the end: the last one, repeated).
var jobs_done := 0
var job_active := false
## In-game minute a package must be delivered by, or -1 with no package.
var package_due := -1
## In-game day the last job was taken, for jobs offered once a day.
var job_taken_day := -1

## Hired crew (Crew dictionaries), the people the fixer offers this week, and the next crew id.
var crew: Array[Dictionary] = []
var candidates: Array[Dictionary] = []
var next_crew_id := 1
## How many workers the player can run: one, more bought with clean money.
var crew_slots := 1

## Cash earned by racket ("cars", "fake_cash", "jobs"), for the summary when the layer is won.
var earned := {}
var layer_won := false

## The hottest district's heat, 0..100, and whether a crime was done today (no crime: it decays faster).
var heat := 0
var crime_today := false
## Heat by part of town (DistrictHeat): heat above is the hottest of them. Districts a crime was
## done in today (id -> true).
var heat_by := DistrictHeat.filled(0)
var crime_in := {}
## Investigation step: 0 none, 1 rumour, 2 surveillance, 3 informant (4, the raid, resets it).
var investigation := 0
## In-game minute the police seal on the garage lifts.
var garage_sealed_until := 0
## In-game day of the last bribe.
var bribed_day := -1
## SimModules' blocks by module key (SimModules.read_ext checks them on load).
var ext := {}
## Every player who has played this game, by profile id (Profile): {name, joined_day}.
var profiles := {}
## The phone's saved inbox (Inbox): {minute, sender, text}, oldest first. Saves from before it start empty.
var inbox: Array = []


func day() -> int:
	return minute / HustlerConfig.MINUTES_PER_DAY


## Plain JSON-safe data for a save file.
func to_dict() -> Dictionary:
	return {
		version = version, minute = minute, rng_state = str(rng_state), dirty_cash = dirty_cash,
		debt_balance = debt_balance, debt_paid_this_week = debt_paid_this_week, missed_payments = missed_payments,
		has_motel_room = has_motel_room, has_garage = has_garage, lockpick_level = lockpick_level, thefts = thefts,
		has_hacking_tool = has_hacking_tool, stolen_cars = stolen_cars.duplicate(true), next_car_id = next_car_id,
		parts_value = parts_value, haggle_pushes = haggle_pushes, fence_closed_until = fence_closed_until,
		has_printer = has_printer, batch = batch.duplicate(), fake_cash = fake_cash.duplicate(true),
		jobs_done = jobs_done, job_active = job_active, package_due = package_due, job_taken_day = job_taken_day,
		earned = earned.duplicate(), layer_won = layer_won, heat = heat, crime_today = crime_today,
		investigation = investigation, garage_sealed_until = garage_sealed_until, bribed_day = bribed_day,
		crew = crew.duplicate(true), candidates = candidates.duplicate(true), next_crew_id = next_crew_id,
		clean_cash = clean_cash, has_front = has_front, laundering = laundering, crew_slots = crew_slots,
		weapons = weapons.duplicate(), has_flat = has_flat, plants = plants.duplicate(true), cook = cook.duplicate(),
		stock = stock.duplicate(true), cooks_done = cooks_done, heists = heists.duplicate(true),
		story = story.duplicate(true), territory = territory.duplicate(true), rivals = rivals.duplicate(true),
		officials = officials.duplicate(), market = market.duplicate(true), contraband = contraband.duplicate(),
		raid = raid.duplicate(), businesses = businesses.duplicate(),
		contract = contract.duplicate(), export_done_day = export_done_day, ext = ext.duplicate(true), rep = rep,
		heat_by = heat_by.duplicate(), crime_in = crime_in.duplicate(),
		profiles = profiles.duplicate(true), fences = fences.duplicate(),
		inbox = inbox.duplicate(true),
	}


## The state a save file holds, or null (with the reason pushed as an error) when `d` is not a
## save this version can read. A save file is outside data: every field is checked.
static func from_dict(d: Dictionary) -> HustlerState:
	var version: Variant = d.get("version")
	if not ((version is float or version is int) and int(version) in range(1, VERSION + 1)):
		push_error("HustlerState: save version %s, this build reads 1 to %d" % [str(version), VERSION])
		return null
	d = d.duplicate(true)
	if int(version) == 1:
		# Version 1 had no fixer: start his jobs from the first.
		d.merge({jobs_done = 0, job_active = false, package_due = -1, job_taken_day = -1})
	if int(version) <= 3:
		# Versions 1-3 had no haggling.
		d.merge({haggle_pushes = -1, fence_closed_until = 0})
	if int(version) <= 5:
		# Versions 1-5 didn't count earnings or the layer won.
		d.merge({earned = {}, layer_won = false})
	if int(version) <= 6:
		# Versions 1-6 had no heat.
		d.merge({heat = 0, crime_today = false, investigation = 0, garage_sealed_until = 0, bribed_day = -1})
	if int(version) <= 8:
		# Versions 1-8 had no crew.
		d.merge({crew = [], candidates = [], next_crew_id = 1})
	if int(version) <= 9:
		# Versions 1-9 had no clean money or front.
		d.merge({clean_cash = 0, has_front = false, laundering = 0, crew_slots = 1})
	if int(version) <= 10:
		# Versions 1-10 had no weapons.
		d.merge({weapons = []})
	if int(version) <= 11:
		# Versions 1-11 had no drug racket.
		d.merge({has_flat = false, plants = [], cook = {}, stock = {}, cooks_done = 0})
	if int(version) <= 13:
		# Versions 1-13 had no heists.
		d.merge({heists = {}})
	if int(version) <= 14:
		# Versions 1-14 had no story contacts: whoever the save qualifies for calls from the start.
		d.merge({story = {}})
	if int(version) <= 15:
		# Versions 1-15 had no Boss layer: the city starts as the rivals hold it.
		var fresh := HustlerState.new()
		d.merge({territory = fresh.territory, rivals = fresh.rivals, officials = {}, market = {}})
	if int(version) <= 16:
		# Versions 1-16 had no smuggling.
		d.merge({contraband = {}})
	if int(version) <= 17:
		# Versions 1-17 had no raids.
		d.merge({raid = {}})
	if int(version) <= 19:
		# Versions 1-19 had no businesses.
		d.merge({businesses = []})
	if int(version) <= 20:
		# Versions 1-20 had no contracts.
		d.merge({contract = {}})
	if int(version) <= 21:
		# Versions 1-21 had no exports.
		d.merge({export_done_day = -1})
	if int(version) <= 18:
		# Versions 1-18 dealt only in Old Town.
		for key: String in ["crew", "candidates"]:
			for person: Variant in d.get(key, []):
				if person is Dictionary:
					person.merge({corner = "old_town"})
	if int(version) <= 12:
		# Versions 1-12 had no dealing skill: everyone starts average at it.
		for key: String in ["crew", "candidates"]:
			for person: Variant in d.get(key, []):
				if person is Dictionary:
					person.merge({deal = 0.5})
	if int(version) <= 4 and d.get("stolen_cars") is Array:
		# Versions 1-4 had no re-VIN.
		for car: Variant in d.stolen_cars:
			if car is Dictionary:
				car.merge({work = "strip", revinned = false})
	if int(version) <= 7 and d.get("stolen_cars") is Array:
		# Versions 1-7 didn't know where stolen cars were left: they are parked by the garage.
		for car: Variant in d.stolen_cars:
			if car is Dictionary:
				car.merge({kind = "", seed = 0, at = []})
	if int(version) <= 23 and d.get("stolen_cars") is Array:
		# Versions 1-22 were played on the 3 km island, 23 on the 5 km one before its places were built: where a
		# stolen car was left may now be sea, a town or a yard (plans/20-island-v5 decision 7), so it is parked
		# by the garage.
		for car: Variant in d.stolen_cars:
			if car is Dictionary:
				car.at = []
	if int(version) <= 2 and d.get("stolen_cars") is Array:
		# Versions 1-2 kept only each stolen car's tier: give each an id and the middle of its tier's value.
		var tiers: Dictionary = HustlerConfig.new().car_tiers
		var cars := []
		for tier: Variant in d.stolen_cars:
			if not ((tier is float or tier is int) and tiers.has(int(tier))):
				push_error("HustlerState: save has a stolen car of unknown tier %s" % str(tier))
				return null
			var car: Dictionary = tiers[int(tier)]
			cars.append({id = float(cars.size() + 1), tier = float(tier), value = float((car.min_part_value + car.max_part_value) / 2),
				parts_off = 0.0, working_until = -1.0, place = 0.0, work = "strip", revinned = false, kind = "", seed = 0.0, at = []})
		d.stolen_cars = cars
		d.next_car_id = float(cars.size() + 1)
	if not d.has("ext"):
		d.ext = {}
	var s := HustlerState.new()
	if d.ext is Dictionary:
		s.ext = SimModules.read_ext(d.ext)
	s.profiles = Profile.read_saved(d.get("profiles", {}))
	# Saves from before the docks fence have none closed.
	var fences: Variant = d.get("fences", {})
	if fences is Dictionary:
		for id: Variant in fences:
			if id in HustlerSim.FENCES and (fences[id] is float or fences[id] is int):
				s.fences[String(id)] = int(fences[id])
	for key in ["minute", "dirty_cash", "debt_balance", "debt_paid_this_week", "missed_payments",
			"lockpick_level", "thefts", "parts_value", "jobs_done", "package_due", "job_taken_day", "next_car_id", "haggle_pushes",
			"fence_closed_until", "heat", "investigation", "garage_sealed_until", "bribed_day", "next_crew_id", "clean_cash", "laundering", "crew_slots", "cooks_done"]:
		if not (d.get(key) is float or d.get(key) is int):
			push_error("HustlerState: save field %s is %s, expected a number" % [key, str(d.get(key))])
			return null
		s.set(key, int(d[key]))
	for key in ["has_motel_room", "has_garage", "has_hacking_tool", "has_printer", "job_active", "layer_won", "crime_today", "has_front", "has_flat"]:
		if not d.get(key) is bool:
			push_error("HustlerState: save field %s is %s, expected true/false" % [key, str(d.get(key))])
			return null
		s.set(key, d[key])
	if not (d.get("rng_state") is String and (d.rng_state as String).is_valid_int()):
		push_error("HustlerState: save field rng_state is %s, expected an integer string" % str(d.get("rng_state")))
		return null
	s.rng_state = (d.rng_state as String).to_int()
	if not (d.get("stolen_cars") is Array and d.get("batch") is Dictionary and d.get("fake_cash") is Array):
		push_error("HustlerState: save is missing stolen_cars, batch or fake_cash")
		return null
	for car: Variant in d.stolen_cars:
		if not (car is Dictionary and _numbers(car, ["id", "tier", "value", "parts_off", "working_until", "place"])
				and HustlerConfig.CarTier.values().has(int(car.tier)) and HustlerSim.Place.values().has(int(car.place))
				and int(car.parts_off) >= 0 and int(car.parts_off) < HustlerConfig.new().strip_parts.size()
				and car.get("work") in ["strip", "revin"] and car.get("revinned") is bool
				and car.get("kind") is String and (car.kind == "" or HustlerOps.CAR_TIERS.has(StringName(car.kind)))
				and _numbers(car, ["seed"]) and car.get("at") is Array and car.at.size() in [0, 3] and _numbers_in(car.at)):
			push_error("HustlerState: save has a malformed stolen car %s" % str(car))
			return null
		s.stolen_cars.append({id = int(car.id), tier = int(car.tier), value = int(car.value),
			parts_off = int(car.parts_off), working_until = int(car.working_until), place = int(car.place),
			work = String(car.work), revinned = car.revinned, kind = String(car.kind), seed = int(car.seed),
			at = (car.at as Array).map(func(v: Variant) -> float: return float(v))})
	if not d.batch.is_empty():
		if not (d.batch.get("ready_at_minute") is float and d.batch.get("quality") is float):
			push_error("HustlerState: save has a malformed print batch %s" % str(d.batch))
			return null
		s.batch = {ready_at_minute = int(d.batch.ready_at_minute), quality = float(d.batch.quality)}
	if s.heat < 0 or s.heat > 100 or s.investigation < 0 or s.investigation >= HustlerConfig.new().investigation_at.size():
		push_error("HustlerState: save has heat %d / investigation %d out of range" % [s.heat, s.investigation])
		return null
	DistrictHeat.read(d, s)
	if s.crew_slots < 1 or s.clean_cash < 0 or s.laundering < 0:
		push_error("HustlerState: save has crew_slots %d, clean_cash %d, laundering %d; expected 1+, 0+, 0+" % [s.crew_slots, s.clean_cash, s.laundering])
		return null
	if not d.get("earned") is Dictionary:
		push_error("HustlerState: save field earned is %s, expected a dictionary" % str(d.get("earned")))
		return null
	for racket: Variant in d.earned:
		if not (racket in ["cars", "fake_cash", "jobs", "drugs", "heists", "territory", "smuggling", "racing", "burglary", "contracts"] and (d.earned[racket] is float or d.earned[racket] is int)):
			push_error("HustlerState: save has earnings %s for %s, expected a number for cars, fake_cash or jobs" % [str(d.earned[racket]), str(racket)])
			return null
		s.earned[racket] = int(d.earned[racket])
	if not (d.get("weapons") is Array and (d.weapons as Array).all(func(w: Variant) -> bool:
			return w is String and HustlerConfig.new().weapon_prices.has(w))):
		push_error("HustlerState: save field weapons is %s, expected names from the gun dealer's list" % str(d.get("weapons")))
		return null
	for w: String in d.weapons:
		s.weapons.append(w)
	if not (d.get("businesses") is Array and (d.businesses as Array).all(func(b: Variant) -> bool: return b is String and b in Businesses.LIST)):
		push_error("HustlerState: save field businesses is %s, expected ids from Businesses.LIST" % str(d.get("businesses")))
		return null
	for b: String in d.businesses:
		s.businesses.append(b)
	if not (d.get("export_done_day") is float or d.get("export_done_day") is int):
		push_error("HustlerState: save field export_done_day is %s, expected a day number" % str(d.get("export_done_day")))
		return null
	s.export_done_day = int(d.export_done_day)
	if not (d.get("rep", 0) is float or d.get("rep", 0) is int):
		push_error("HustlerState: save field rep is %s, expected a number" % str(d.get("rep")))
		return null
	s.rep = maxi(0, int(d.get("rep", 0)))
	s.inbox = Inbox.read(d.get("inbox", []))
	var hit: Variant = d.get("contract")
	if not (hit is Dictionary and (hit.is_empty() or (_numbers(hit, ["due", "pay", "seed"]) and hit.get("district") in Districts.LIST))):
		push_error("HustlerState: save field contract is %s, expected {} or {district, due, pay, seed}" % str(hit))
		return null
	if not hit.is_empty():
		s.contract = {district = hit.district, due = int(hit.due), pay = int(hit.pay), seed = int(hit.seed)}
	if not (d.get("plants") is Array and d.get("cook") is Dictionary and d.get("stock") is Dictionary):
		push_error("HustlerState: save is missing plants, cook or stock")
		return null
	for plant: Variant in d.plants:
		if not (plant is Dictionary and _numbers(plant, ["planted", "dry_at", "quality"])):
			push_error("HustlerState: save has a malformed plant %s" % str(plant))
			return null
		s.plants.append({planted = int(plant.planted), dry_at = int(plant.dry_at), quality = clampf(plant.quality, 0.0, 1.0)})
	if not d.cook.is_empty():
		if not (d.cook.get("product") in Drugs.PRODUCTS and _numbers(d.cook, ["ready_at", "quality"])):
			push_error("HustlerState: save has a malformed cook %s" % str(d.cook))
			return null
		s.cook = {product = String(d.cook.product), ready_at = int(d.cook.ready_at), quality = clampf(d.cook.quality, 0.0, 1.0)}
	for product: Variant in d.stock:
		var lot: Variant = d.stock[product]
		if not (product in Drugs.PRODUCTS and lot is Dictionary and _numbers(lot, ["units", "quality"]) and lot.units >= 0):
			push_error("HustlerState: save has malformed stock %s: %s" % [str(product), str(lot)])
			return null
		s.stock[String(product)] = {units = int(lot.units), quality = clampf(lot.quality, 0.0, 1.0)}
		# Saves from before mixes hold plain lots, older ones a single mix; unknown mixes are dropped.
		Drugs.read_lot(lot, s.stock[String(product)], String(product))
	if not d.get("heists") is Dictionary:
		push_error("HustlerState: save field heists is %s, expected a dictionary" % str(d.get("heists")))
		return null
	for id: Variant in d.heists:
		var h: Variant = d.heists[id]
		if not (id in Heists.LIST and h is Dictionary and h.get("preps") is Array and _numbers(h, ["ready_day"])
				and (h.preps as Array).all(func(p: Variant) -> bool: return p in Heists.LIST[id].preps)):
			push_error("HustlerState: save has a malformed heist %s: %s" % [str(id), str(h)])
			return null
		s.heists[String(id)] = {preps = (h.preps as Array).map(func(p: Variant) -> String: return String(p)), ready_day = int(h.ready_day)}
	if not _read_empire(d, s):
		return null
	var crate: Variant = d.get("contraband")
	if not (crate is Dictionary and (crate.is_empty() or (_numbers(crate, ["to", "due", "value"]) and crate.to >= 0))):
		push_error("HustlerState: save field contraband is %s, expected {} or {to, due, value}" % str(crate))
		return null
	if not crate.is_empty():
		s.contraband = {to = int(crate.to), due = int(crate.due), value = int(crate.value)}
		# Saves from before truckloads hold crates only.
		if crate.get("truck", false) == true:
			s.contraband.truck = true
		if crate.get("tailed", false) == true:
			s.contraband.tailed = true
	var raid: Variant = d.get("raid")
	if not (raid is Dictionary and (raid.is_empty() or (raid.get("rival") in Empire.RIVALS
			and (raid.get("target") in ["flat", "garage"] or Properties.is_target(str(raid.get("target")))) and _numbers(raid, ["due"])))):
		push_error("HustlerState: save field raid is %s, expected {} or {rival, target, due}" % str(raid))
		return null
	if not raid.is_empty():
		s.raid = {rival = String(raid.rival), target = String(raid.target), due = int(raid.due)}
	if not d.get("story") is Dictionary:
		push_error("HustlerState: save field story is %s, expected a dictionary" % str(d.get("story")))
		return null
	for id: Variant in d.story:
		var at: Variant = d.story[id]
		if not (id in Story.CONTACTS and at is Dictionary and _numbers(at, ["index", "progress"]) and at.index >= 0 and at.progress >= 0):
			push_error("HustlerState: save has a malformed story contact %s: %s" % [str(id), str(at)])
			return null
		s.story[String(id)] = {index = int(at.index), progress = int(at.progress)}
	for key: String in ["crew", "candidates"]:
		if not d.get(key) is Array:
			push_error("HustlerState: save field %s is %s, expected a list" % [key, str(d.get(key))])
			return null
		for person: Variant in d[key]:
			var member := Crew.from_save(person)
			if member.is_empty():
				push_error("HustlerState: save has a malformed crew member %s in %s" % [str(person), key])
				return null
			(s.get(key) as Array).append(member)
	for lot: Variant in d.fake_cash:
		if not (lot is Dictionary and lot.get("face_value") is float and lot.get("quality") is float):
			push_error("HustlerState: save has a malformed fake cash lot %s" % str(lot))
			return null
		s.fake_cash.append({face_value = int(lot.face_value), quality = float(lot.quality)})
	return s


## The Boss layer's fields of `d` into `s`; false after a push_error naming what's wrong.
static func _read_empire(d: Dictionary, s: HustlerState) -> bool:
	for key: String in ["territory", "rivals", "officials", "market"]:
		if not d.get(key) is Dictionary:
			push_error("HustlerState: save field %s is %s, expected a dictionary" % [key, str(d.get(key))])
			return false
	if d.territory.keys().size() != Empire.DISTRICTS.size():
		push_error("HustlerState: save's territory has %s, expected %s" % [d.territory.keys(), Empire.DISTRICTS.keys()])
		return false
	for id: Variant in d.territory:
		var t: Variant = d.territory[id]
		if not (id in Empire.DISTRICTS and t is Dictionary and _numbers(t, ["crew", "rival", "lieutenant"])
				and t.crew >= 0 and t.rival >= 0 and t.crew + t.rival <= 100):
			push_error("HustlerState: save has a malformed district %s: %s" % [str(id), str(t)])
			return false
		s.territory[String(id)] = {crew = int(t.crew), rival = int(t.rival), lieutenant = int(t.lieutenant)}
	for id: Variant in d.rivals:
		var r: Variant = d.rivals[id]
		if not (id in Empire.RIVALS and r is Dictionary and _numbers(r, ["anger", "truce_until"])):
			push_error("HustlerState: save has a malformed rival %s: %s" % [str(id), str(r)])
			return false
		s.rivals[String(id)] = {anger = clampi(int(r.anger), 0, 100), truce_until = int(r.truce_until)}
	for id: Variant in d.officials:
		if not (id in Empire.OFFICIALS and (d.officials[id] is float or d.officials[id] is int)):
			push_error("HustlerState: save has a malformed official %s: %s" % [str(id), str(d.officials[id])])
			return false
		s.officials[String(id)] = int(d.officials[id])
	for id: Variant in d.market:
		var m: Variant = d.market[id]
		if not (id in Drugs.PRODUCTS and m is Dictionary and _numbers(m, ["mult", "until"])):
			push_error("HustlerState: save has a malformed market shift %s: %s" % [str(id), str(m)])
			return false
		s.market[String(id)] = {mult = float(m.mult), until = int(m.until)}
	return true


static func _numbers_in(values: Array) -> bool:
	return values.all(func(v: Variant) -> bool: return v is float or v is int)


static func _numbers(d: Dictionary, keys: Array[String]) -> bool:
	for key in keys:
		if not (d.get(key) is float or d.get(key) is int):
			return false
	return true
