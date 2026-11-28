class_name WorkSounds
extends Node
## Come Up's own loops (milestone 7 / 17.4): the printer clacking while a batch prints and the bench
## bubbling while a cook runs, heard where they are, for every player (they follow the host's view).

const PRINTER := &"printer_loop"
const COOK := &"cook_loop"
## Heard this far, full volume within the first few metres.
const RANGE := 30.0
const UNIT := 4.0
const VOLUME_DB := -6.0

var main: Main
var _players := {}


## Before SoundBank.warm, so both render while the city builds.
static func register() -> void:
	SoundBank.register(PRINTER, _printer, 1, true)
	SoundBank.register(COOK, _cook, 1, true)


func setup(game: Main) -> void:
	main = game
	name = "WorkSounds"
	_players[PRINTER] = _player(PRINTER, main.places.printer.origin)
	_players[COOK] = _player(COOK, main.places.flat)


func _process(_delta: float) -> void:
	if main.view.is_empty():
		return
	_switch(PRINTER, main.view.get("printing_until", -1) >= 0)
	_switch(COOK, main.view.get("flat", {}).get("cooking", "") != "")


func playing(sound: StringName) -> bool:
	return _players[sound].playing


func _switch(sound: StringName, on: bool) -> void:
	var p: AudioStreamPlayer3D = _players[sound]
	if on and not p.playing:
		p.play()
	elif not on and p.playing:
		p.stop()


func _player(sound: StringName, at: Vector3) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.stream = SoundBank.stream(sound)
	p.bus = AudioBuses.SFX
	p.max_distance = RANGE
	p.unit_size = UNIT
	p.volume_db = VOLUME_DB
	add_child(p)
	p.global_position = at + Vector3(0, 1, 0)
	return p


## A motor's hum under a platen clacking three times a second, two seconds to the loop.
static func _printer(seed: int) -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var out := Synth.normalize(Synth.lowpass(Synth.partials(2.0, [100.0, 200.0, 300.0], [1.0, 0.4, 0.15]), 600.0), 0.25)
	for i in 6:
		var clack := Synth.envelope(Synth.bandpass(Synth.noise(0.06, rng), 900.0, 2200.0, 5000.0, 1.2), 0.001, 0.015)
		out = Synth.mix(out, Synth.normalize(clack, 1.0), 0.8, i / 3.0)
	return Synth.normalize(Synth.loop_seam(out, 0.05), 0.6)


## A pot on the boil: a low hiss and bubbles popping at random, three seconds to the loop.
static func _cook(seed: int) -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var out := Synth.normalize(Synth.lowpass(Synth.noise(3.0, rng), 2500.0), 0.15)
	for i in 70:
		var hz := rng.randf_range(250.0, 700.0)
		var bubble := Synth.envelope(Synth.sine(Synth.glide(0.05, hz, hz * 1.8, 0.04)), 0.002, 0.012)
		out = Synth.mix(out, Synth.normalize(bubble, 1.0), rng.randf_range(0.2, 0.6), rng.randf_range(0.0, 2.9))
	return Synth.normalize(Synth.loop_seam(out, 0.2), 0.5)
