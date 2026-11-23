extends GutTest


func _played(paper: int, stop_at: float, wear_to: float) -> PrintMinigame:
	var game := PrintMinigame.new(5)
	game.pick_paper(game.paper_order.find(paper))
	game.marker = stop_at
	game.stop_drying()
	while game.wear < wear_to:
		game.rub()
	game.finish_aging()
	return game


func test_a_perfect_run_prints_at_full_quality() -> void:
	var game := PrintMinigame.new(5)
	var mid := game.zone_start + PrintMinigame.ZONE / 2.0
	game = _played(1, mid, PrintMinigame.WEAR_BAND.x)
	assert_eq(game.step, PrintMinigame.Step.DONE)
	if game.wear <= PrintMinigame.WEAR_BAND.y:
		assert_almost_eq(game.quality(), 1.0, 0.001)
	assert_gt(game.quality(), 0.85)


func test_the_worst_run_prints_just_above_the_floor_never_below() -> void:
	var game := PrintMinigame.new(5)
	var far := 0.0 if game.zone_start > 0.5 else 1.0
	game = _played(2, far, 1.0)
	assert_between(game.quality(), PrintMinigame.FLOOR, PrintMinigame.FLOOR + 0.05)


func test_steps_go_in_order_and_ignore_other_keys() -> void:
	var game := PrintMinigame.new(1)
	game.stop_drying()
	game.rub()
	assert_eq(game.step, PrintMinigame.Step.PAPER)
	assert_eq(game.wear, 0.0)
	game.pick_paper(7)
	assert_eq(game.step, PrintMinigame.Step.PAPER, "no such paper")
	game.pick_paper(0)
	game.tick(0.3)
	assert_gt(game.marker, 0.0, "the marker sweeps")
	assert_eq(game.step, PrintMinigame.Step.DRYING)


func test_a_band_scores_one_inside_and_fades_to_zero_outside() -> void:
	var band := Vector2(0.4, 0.6)
	assert_eq(PrintMinigame._score(0.5, band), 1.0)
	assert_almost_eq(PrintMinigame._score(0.75, band), 0.5, 0.001)
	assert_eq(PrintMinigame._score(1.0, band), 0.0)
