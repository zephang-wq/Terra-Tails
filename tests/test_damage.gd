extends GutTest

## Validates DamageCalc formula behaviour (seeded RNG for determinism).


func _calc(power: int, atk: int, defender_def: int, stab: bool, type_mult: float, seed: int, crit: bool = false) -> int:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	return DamageCalc.calculate(10, power, atk, defender_def, stab, type_mult, rng, crit)["damage"]


func test_super_effective_beats_neutral() -> void:
	var x2 := _calc(40, 60, 50, false, 2.0, 1234)
	var neutral := _calc(40, 60, 50, false, 1.0, 1234)
	assert_gt(x2, neutral, "x2 multiplier must exceed neutral")


func test_immunity_deals_zero() -> void:
	var dmg := _calc(40, 60, 50, false, 0.0, 1234)
	assert_eq(dmg, 0, "immune (x0) must deal exactly 0")
	var result: Dictionary = {}
	var rng := RandomNumberGenerator.new()
	rng.seed = 1234
	result = DamageCalc.calculate(10, 40, 60, 50, false, 0.0, rng)
	assert_eq(result["damage"], 0)
	assert_eq(result["effective"], 0.0)


func test_stab_boosts_damage() -> void:
	var with_stab := _calc(40, 60, 50, true, 1.0, 1234)
	var without_stab := _calc(40, 60, 50, false, 1.0, 1234)
	assert_gt(with_stab, without_stab, "STAB (x1.2) must exceed non-STAB with identical RNG stream")


func test_higher_atk_deals_at_least_as_much() -> void:
	var low := _calc(40, 40, 50, false, 1.0, 1234)
	var high := _calc(40, 70, 50, false, 1.0, 1234)
	assert_gte(high, low, "higher attacker atk must deal at least as much")


func test_zero_power_deals_zero() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1234
	var result := DamageCalc.calculate(10, 0, 60, 50, false, 1.0, rng)
	assert_eq(result["damage"], 0, "status move (power 0) must deal 0")


func test_never_negative() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var result := DamageCalc.calculate(1, 1, 1, 75, false, 0.5, rng)
	assert_gte(result["damage"], 0, "damage must never be negative")


func test_crit_beats_non_crit_same_seed() -> void:
	var crit := _calc(40, 60, 50, false, 1.0, 1234, true)
	var normal := _calc(40, 60, 50, false, 1.0, 1234, false)
	assert_gt(crit, normal, "crit (x1.5) must exceed non-crit with identical RNG stream")


func test_crit_ratio_about_1_5() -> void:
	var crit := _calc(40, 60, 50, false, 1.0, 1234, true)
	var normal := _calc(40, 60, 50, false, 1.0, 1234, false)
	assert_true(normal > 0, "baseline non-crit damage must be positive")
	var ratio := float(crit) / float(normal)
	# x1.5 is applied to the same random factor, so the pre-floor ratio is exactly 1.5;
	# after floor() it can drift a little either way (e.g. seed 1234 gives 10/6 == 1.667).
	# Bounds absorb that floor noise yet still rule out a wrong multiplier:
	# x1.2 would land below 1.4 and x2.0 above 1.75 for these inputs.
	assert_gte(ratio, 1.4, "crit/normal ratio should be ~1.5, got %f" % ratio)
	assert_lte(ratio, 1.75, "crit/normal ratio should be ~1.5, got %f" % ratio)


func test_crit_flag_returned() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var result := DamageCalc.calculate(10, 40, 60, 50, false, 1.0, rng, true)
	assert_true(result["crit"] == true, "result must report crit=true when requested")
	var rng2 := RandomNumberGenerator.new()
	rng2.seed = 1
	var result2 := DamageCalc.calculate(10, 40, 60, 50, false, 1.0, rng2, false)
	assert_true(result2["crit"] == false, "result must report crit=false by default")


func test_roll_hit_always_hits_at_100() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in range(20):
		# %% escapes a literal percent sign — a bare % would break the "% i" formatting.
		assert_true(DamageCalc.roll_hit(100, rng), "100%% accuracy must always hit (draw %d)" % i)


func test_roll_hit_never_hits_at_0() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in range(20):
		# %% escapes a literal percent sign — a bare % would break the "% i" formatting.
		assert_false(DamageCalc.roll_hit(0, rng), "0%% accuracy must always miss (draw %d)" % i)


func test_roll_hit_mid_value_deterministic_per_seed() -> void:
	var a := RandomNumberGenerator.new()
	a.seed = 42
	var b := RandomNumberGenerator.new()
	b.seed = 42
	var ra := DamageCalc.roll_hit(55, a)
	var rb := DamageCalc.roll_hit(55, b)
	assert_eq(ra, rb, "same seed + same accuracy must give the same hit result")
