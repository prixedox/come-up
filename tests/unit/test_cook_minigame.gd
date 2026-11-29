extends GutTest


func test_stopping_on_the_mark_cooks_it_perfectly_and_far_off_ruins_it() -> void:
	var good := CookMinigame.new(1)
	while not good.done():
		good.marker = good.target
		good.press()
	assert_almost_eq(good.quality(), 1.0, 0.001)
	var bad := CookMinigame.new(1)
	while not bad.done():
		bad.marker = 1.0 if bad.target < 0.5 else 0.0
		bad.press()
	assert_lt(bad.quality(), 0.5)
	bad.press()
	assert_eq(bad.scores.size(), CookMinigame.STEPS.size(), "no more steps once done")
