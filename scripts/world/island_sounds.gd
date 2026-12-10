class_name IslandSounds
extends Node
## The island's own beds under the engine's Ambience (plans/19-island-map.md): wind that rises with
## height (loud on the Spire's summit), surf near the coast, cicadas on the dry Red Flats by day. Each is
## a flat loop whose level follows where the camera is, a few times a second, faded smoothly.

const WIND := &"island_wind"
const SURF := &"island_surf"
const CICADAS := &"island_cicadas"
## Each bed's level at a gain of 1.
const BED_DB := {WIND: -10.0, SURF: -9.0, CICADAS: -17.0}
const FADE := 0.4
const CHECK_S := 0.25
## Wind from this height (m above the sea) to full at the top.
const WIND_FROM := Vector2(45.0, 150.0)
## Surf full within the first of these metres from the coast, gone by the second.
const SURF_REACH := Vector2(25.0, 160.0)

var main: Main
var _beds := {}
var _gains := {}
var _want := {}
var _s := 0.0


## Before SoundBank.warm, so they render while the city builds.
static func register() -> void:
	SoundBank.register(WIND, _wind, 1, true)
	SoundBank.register(SURF, _surf, 1, true)
	SoundBank.register(CICADAS, _cicadas, 1, true)


func setup(game: Main) -> void:
	main = game
	name = "IslandSounds"
	for bed: StringName in BED_DB:
		var p := AudioStreamPlayer.new()
		p.stream = SoundBank.stream(bed)
		p.bus = AudioBuses.AMBIENCE
		add_child(p)
		_beds[bed] = p
		_gains[bed] = 0.0
		_want[bed] = 0.0


## What each bed wants at `at` (world position), `night` 0 day to 1 night.
static func levels(at: Vector3, night: float) -> Dictionary:
	var xz := Vector2(at.x, at.z)
	var t := WorldMap.terrain()
	if t == null or District.RECT.has_point(xz):
		return {WIND: 0.0, SURF: 0.0, CICADAS: 0.0}
	var coast := t.coast_distance(xz)
	return {
		WIND: smoothstep(WIND_FROM.x, WIND_FROM.y, at.y - WorldMap.SEA_LEVEL),
		SURF: 1.0 - smoothstep(SURF_REACH.x, SURF_REACH.y, coast),
		CICADAS: WorldMap.dryness(xz) * (1.0 - night),
	}


func _process(delta: float) -> void:
	_s -= delta
	if _s <= 0.0:
		_s = CHECK_S
		var cam := get_viewport().get_camera_3d()
		if cam != null:
			_want = levels(cam.global_position, main.day_cycle.clock.night_factor() if main.day_cycle != null else 0.0)
	for bed: StringName in _beds:
		_gains[bed] = move_toward(_gains[bed], _want[bed], FADE * delta)
		var p: AudioStreamPlayer = _beds[bed]
		var audible: bool = _gains[bed] > 0.01
		if audible != p.playing:
			if audible:
				p.play()
			else:
				p.stop()
		p.volume_db = BED_DB[bed] + linear_to_db(maxf(_gains[bed], 0.0001))


## Wind: low rumbling noise with slow gusts, six seconds to the loop.
static func _wind(seed: int) -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var out := Synth.lowpass(Synth.noise(6.0, rng), 500.0)
	for i in out.size():
		var t := float(i) / out.size()
		out[i] *= 0.55 + 0.45 * sin(TAU * t) * sin(TAU * 3.0 * t + 1.0)
	return Synth.normalize(Synth.loop_seam(out, 0.4), 0.7)


## Surf: waves breaking every few seconds, a hiss swelling and falling, eight seconds to the loop.
static func _surf(seed: int) -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var hiss := Synth.lowpass(Synth.noise(8.0, rng), 1800.0)
	for i in hiss.size():
		var t := float(i) / hiss.size()
		var wave := fposmod(t * 3.0, 1.0)
		hiss[i] *= 0.15 + 0.85 * pow(sin(PI * wave), 3.0)
	return Synth.normalize(Synth.loop_seam(hiss, 0.4), 0.7)


## Cicadas: a buzzing trill in pulses, four seconds to the loop.
static func _cicadas(seed: int) -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var buzz := Synth.bandpass(Synth.noise(4.0, rng), 3500.0, 5200.0, 7000.0, 2.0)
	var rate := 0.0
	for i in buzz.size():
		var t := float(i) / Synth.frames(1.0)
		rate = 0.5 + 0.5 * sin(TAU * 38.0 * t)
		buzz[i] *= rate * (0.6 + 0.4 * sin(TAU * 0.5 * t))
	return Synth.normalize(Synth.loop_seam(buzz, 0.2), 0.5)
