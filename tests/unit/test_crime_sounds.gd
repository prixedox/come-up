extends GutTest


func test_alarm_and_threat_render_as_audible_clips() -> void:
	for make: Callable in [CrimeSounds._alarm, CrimeSounds._threat]:
		var samples: PackedFloat32Array = make.call(1)
		assert_gt(samples.size(), Synth.frames(1.5), "longer than a click")
		var peak := 0.0
		for s in samples:
			assert_false(is_nan(s))
			peak = maxf(peak, absf(s))
		assert_between(peak, 0.3, 1.0, "loud enough, not clipping")
