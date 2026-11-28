extends SceneTree
## Turns a playtest session log (user://sessions/*.jsonl, milestone 6.3) into a short report: how long
## was played, money per real hour, what the player did and how often, when they reached the garage,
## the printer and the paid-off debt, and the stretches with nothing done for IDLE_S or more.
##   godot --headless -s tools/log_report.gd -- <session.jsonl>

const IDLE_S := 300.0
const MILESTONES := {"rent_garage": "Garage rented", "buy_printer": "Printer bought", "layer_won": "Hustler layer won",
	"buy_front": "Car wash bought", "hire": "First worker", "rent_flat": "Flat rented"}


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1:
		printerr("usage: godot --headless -s tools/log_report.gd -- <session.jsonl>")
		quit(1)
		return
	var text := FileAccess.get_file_as_string(args[0])
	if text == "":
		printerr("log_report: %s is empty or unreadable: %s" % [args[0], error_string(FileAccess.get_open_error())])
		quit(1)
		return
	var entries: Array[Dictionary] = []
	for line in text.strip_edges().split("\n"):
		var e: Variant = JSON.parse_string(line)
		if not e is Dictionary:
			printerr("log_report: a line that isn't a JSON object: %s" % line.left(80))
			quit(1)
			return
		entries.append(e)
	print(report(entries))
	quit(0)


static func report(entries: Array[Dictionary]) -> String:
	var out: Array[String] = []
	var real_s: float = entries[-1].real_s
	var cash_start: float = entries[0].get("cash", 0.0)
	var cash_end := cash_start
	var ops := {}
	var reached := {}
	var idle: Array[String] = []
	var last_op_s := 0.0
	for e in entries:
		if e.has("cash"):
			cash_end = e.cash
		var what: String = e.op if e.ev == "op" else e.ev
		if e.ev == "op":
			ops[what] = ops.get(what, 0) + 1
			if e.real_s - last_op_s >= IDLE_S:
				idle.append("%d-%d min" % [roundi(last_op_s / 60.0), roundi(e.real_s / 60.0)])
			last_op_s = e.real_s
		if MILESTONES.has(what) and not reached.has(what):
			reached[what] = e.real_s
	var hours := maxf(real_s / 3600.0, 1.0 / 60.0)
	out.append("Played %d real minutes. Dirty cash $%d -> $%d: $%d per real hour." % [roundi(real_s / 60.0), cash_start, cash_end,
		roundi((cash_end - cash_start) / hours)])
	out.append("Done: " + ", ".join(ops.keys().map(func(k: String) -> String: return "%s x%d" % [k, ops[k]])))
	for key: String in MILESTONES:
		out.append("  %-20s %s" % [MILESTONES[key], "at %d min" % roundi(reached[key] / 60.0) if reached.has(key) else "not reached"])
	out.append("Idle (no request for %d+ min): %s" % [roundi(IDLE_S / 60.0), ", ".join(idle) if not idle.is_empty() else "none"])
	return "\n".join(out)
