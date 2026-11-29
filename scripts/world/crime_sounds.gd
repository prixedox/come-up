class_name CrimeSounds
extends RefCounted
## Come Up's cues for the crimes themselves: the bell a heist's alarm rings where it trips, and the
## sting under news that a rival is coming for you.

const ALARM := &"alarm_bell"
const THREAT := &"sting_threat"


## Before SoundBank.warm, so both render while the city builds.
static func register() -> void:
	SoundBank.register(ALARM, _alarm)
	SoundBank.register(THREAT, _threat)
	# Heard across the block, as a real one is.
	Sfx.register(ALARM, {range = 120.0, unit = 10.0, db = 0.0, limit = 2})


## An electric bell: a hammer striking a metal dome twenty times a second, three seconds long.
static func _alarm(_seed: int) -> PackedFloat32Array:
	var dome := Synth.partials(3.0, [1240.0, 2690.0, 4310.0], [1.0, 0.5, 0.25])
	var out := Synth.silence(3.0)
	var n := out.size()
	for i in n:
		var t := float(i) / Synth.RATE
		var strike := fmod(t * 20.0, 1.0)
		# Each strike rings out fast; the whole bell fades in and out so it doesn't click.
		out[i] = dome[i] * exp(-strike * 4.0) * minf(1.0, minf(t, 3.0 - t) * 20.0)
	return Synth.normalize(Synth.drive(out, 1.5), 0.6)


## A rival's threat: two low, close, dissonant stabs and a dark tail.
static func _threat(seed: int) -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var out := Synth.silence(2.0)
	for k in 2:
		var stab := Synth.envelope(Synth.lowpass(Synth.saw(Synth.glide(0.9, 98.0, 92.5, 0.6)), 900.0), 0.005, 0.25)
		stab = Synth.mix(stab, Synth.envelope(Synth.lowpass(Synth.saw(Synth.steady(0.9, 103.8)), 700.0), 0.005, 0.25), 0.7)
		out = Synth.mix(out, stab, 1.0, k * 0.32)
	out = Synth.mix(out, Synth.envelope(Synth.lowpass(Synth.noise(1.2, rng), 160.0), 0.01, 0.5), 0.6, 0.3)
	return Synth.normalize(Synth.echo(out, 0.22, 0.3, 0.25), 0.7)
