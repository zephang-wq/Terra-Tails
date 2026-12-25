extends GutTest

## Validates the full 17x17 type chart in data/types.json.

var chart: Dictionary = {}
var type_ids: Array = []


func before_all() -> void:
	var bundle: Dictionary = GameData.load_all()
	assert_true(bundle["ok"], "GameData.load_all() should succeed")
	chart = bundle["type_chart"]
	type_ids = bundle["type_ids"]


func test_chart_has_289_entries() -> void:
	var count := 0
	for atk in type_ids:
		var row: Variant = chart.get(atk, {})
		if typeof(row) == TYPE_DICTIONARY:
			for dfd in type_ids:
				if (row as Dictionary).has(dfd):
					count += 1
	assert_eq(count, 289, "chart must contain all 289 attacker->defender entries")


func test_all_values_legal() -> void:
	var legal := [0.0, 0.5, 1.0, 2.0]
	var bad: PackedStringArray = []
	for atk in type_ids:
		var row: Variant = chart.get(atk, {})
		if typeof(row) != TYPE_DICTIONARY:
			bad.append(atk + " (missing row)")
			continue
		for dfd in type_ids:
			var v: Variant = (row as Dictionary).get(dfd, null)
			if v == null or not legal.has(float(v)):
				bad.append("%s->%s=%s" % [atk, dfd, str(v)])
	assert_true(bad.is_empty(), "illegal chart values: " + ", ".join(bad))


func test_spot_checks() -> void:
	# Original nine (two corrected for the canonical chart):
	assert_eq(TypeEffectiveness.multiplier("fire", ["grass"], chart), 2.0, "fire vs grass")
	assert_eq(TypeEffectiveness.multiplier("electric", ["steel"], chart), 1.0, "electric vs steel (neutral)")
	assert_eq(TypeEffectiveness.multiplier("normal", ["ghost"], chart), 0.0, "normal vs ghost (immune)")
	assert_eq(TypeEffectiveness.multiplier("grass", ["rock"], chart), 2.0, "grass vs rock")
	assert_eq(TypeEffectiveness.multiplier("rock", ["grass"], chart), 0.5, "rock vs grass (not very effective)")
	assert_eq(TypeEffectiveness.multiplier("ghost", ["ghost"], chart), 2.0, "ghost vs ghost")
	assert_eq(TypeEffectiveness.multiplier("steel", ["rock"], chart), 2.0, "steel vs rock")
	assert_eq(TypeEffectiveness.multiplier("fire", ["steel"], chart), 2.0, "fire vs steel")
	assert_eq(TypeEffectiveness.multiplier("water", ["rock"], chart), 2.0, "water vs rock")
	# Immunities / weaknesses across the full 17-type set:
	assert_eq(TypeEffectiveness.multiplier("fighting", ["ghost"], chart), 0.0, "fighting vs ghost (immune)")
	assert_eq(TypeEffectiveness.multiplier("psychic", ["dark"], chart), 0.0, "psychic vs dark (immune)")
	assert_eq(TypeEffectiveness.multiplier("ground", ["flying"], chart), 0.0, "ground vs flying (immune)")
	assert_eq(TypeEffectiveness.multiplier("poison", ["steel"], chart), 0.0, "poison vs steel (immune)")
	assert_eq(TypeEffectiveness.multiplier("electric", ["ground"], chart), 0.0, "electric vs ground (immune)")
	assert_eq(TypeEffectiveness.multiplier("dark", ["psychic"], chart), 2.0, "dark vs psychic")
	assert_eq(TypeEffectiveness.multiplier("bug", ["dark"], chart), 2.0, "bug vs dark")
	assert_eq(TypeEffectiveness.multiplier("ice", ["dragon"], chart), 2.0, "ice vs dragon")
	assert_eq(TypeEffectiveness.multiplier("dragon", ["dragon"], chart), 2.0, "dragon vs dragon")
	assert_eq(TypeEffectiveness.multiplier("rock", ["ice"], chart), 2.0, "rock vs ice")


func test_dual_defender_multiplies() -> void:
	# steel+rock defender vs fire: fire->steel 2 * fire->rock 0.5 = 1.0
	assert_eq(TypeEffectiveness.multiplier("fire", ["steel", "rock"], chart), 1.0, "fire vs steel/rock doubles then halves")
	# normal vs steel/rock: normal->steel 0.5 * normal->rock 0.5 = 0.25
	assert_eq(TypeEffectiveness.multiplier("normal", ["steel", "rock"], chart), 0.25, "normal vs steel/rock")
