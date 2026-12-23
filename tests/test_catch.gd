extends GutTest

## Validates CatchCalc chance curve and ball tiers.


func test_low_hp_fraction_high_chance() -> void:
	# hp_fraction 0.05 = nearly fainted target; with a generous species +
	# ball the raw value (1-hp)*base*bonus = 1.9 clamps to the 0.95 ceiling,
	# which must still be >= 0.9.
	var c := CatchCalc.chance(0.05, 0.8, 2.5)
	assert_gte(c, 0.9, "nearly-fainted target (hp_fraction 0.05) must be >= 0.9")


func test_monotonic_in_hp_fraction() -> void:
	var prev := CatchCalc.chance(0.0, 0.5, 1.6)
	for i in range(1, 11):
		var f := i / 10.0
		var c := CatchCalc.chance(f, 0.5, 1.6)
		assert_lte(c, prev, "chance must not rise as hp_fraction rises at %f" % f)
		prev = c


func test_clamped_to_band() -> void:
	# Full-HP weak target: raw 0 -> floor clamp exactly 0.02.
	var low := CatchCalc.chance(1.0, 0.05, 1.0)
	# Fainted-HP strong target: raw 2.0 -> ceiling clamp exactly 0.95.
	var high := CatchCalc.chance(0.0, 0.8, 2.5)
	assert_eq(low, 0.02, "raw 0 clamps up to the 0.02 floor")
	assert_eq(high, 0.95, "raw 2.0 clamps down to the 0.95 ceiling")


func test_ball_tier_ordering() -> void:
	var order := ["basic", "good", "great", "elite", "mythic"]
	var prev := 0.0
	for tier in order:
		# hp_fraction 0.1, base 0.5: raw = 0.45, 0.585, 0.72, 0.9, 1.125 ->
		# all distinct after the 0.95 ceiling, so strict ordering holds.
		var c := CatchCalc.chance(0.1, 0.5, CatchCalc.BALLS[tier])
		assert_gt(c, prev, "tier %s must beat the tier below" % tier)
		prev = c


func test_ball_constants() -> void:
	assert_eq(CatchCalc.BALLS.size(), 5, "five ball tiers")
	assert_eq(CatchCalc.BALLS["basic"], 1.0)
	assert_eq(CatchCalc.BALLS["mythic"], 2.5)
