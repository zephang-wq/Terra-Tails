extends GutTest

## Validates DamageCalc formula behaviour (seeded RNG for determinism).


func _calc(power: int, atk: int, defender_def: int, stab: bool, type_mult: float, seed: int) -> int:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	return DamageCalc.calculate(10, power, atk, defender_def, stab, type_mult, rng)["damage"]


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
