extends GutTest

## Validates StatCalc level scaling.


func test_stat_at_level_concrete() -> void:
	assert_eq(StatCalc.stat_at_level(60, 10), 17, "stat_at_level(60,10) == 17")


func test_hp_at_level_concrete() -> void:
	assert_eq(StatCalc.hp_at_level(60, 10), 32, "hp_at_level(60,10) == 32")


func test_stat_monotonic() -> void:
	var prev := StatCalc.stat_at_level(60, 1)
	for l in range(2, 51):
		var v := StatCalc.stat_at_level(60, l)
		assert_gte(v, prev, "stat_at_level must not decrease at level %d" % l)
		prev = v


func test_hp_monotonic() -> void:
	var prev := StatCalc.hp_at_level(60, 1)
	for l in range(2, 51):
		var v := StatCalc.hp_at_level(60, l)
		assert_gte(v, prev, "hp_at_level must not decrease at level %d" % l)
		prev = v
