extends GutTest

## Validates XpCalc under the documented convention:
## xp_to_reach(L) = cumulative XP to REACH level L, xp_to_reach(1) == 0.
## Thresholds: L1->2 = 48, L2->3 = 60, L3->4 = 84, L4->5 = 108.


func test_xp_to_reach_values() -> void:
	assert_eq(XpCalc.xp_to_reach(1), 0, "xp_to_reach(1) == 0 by convention")
	assert_eq(XpCalc.xp_to_reach(2), 48, "12 * 2 * 2")
	assert_eq(XpCalc.xp_to_reach(3), 108, "12 * 3 * 3")
	assert_eq(XpCalc.xp_to_reach(10), 1200, "12 * 10 * 10")


func test_xp_to_reach_monotonic() -> void:
	# Level 1 is the 0 baseline by convention (already covered by
	# test_xp_to_reach_values), so strict monotonicity starts at level 2.
	var prev := 0
	for l in range(2, 31):
		var v := XpCalc.xp_to_reach(l)
		assert_gt(v, prev, "xp_to_reach must strictly increase at level %d" % l)
		prev = v


func test_gain_monotonic_in_enemy_level() -> void:
	var prev := XpCalc.gain(1, 62)
	for l in range(2, 31):
		var v := XpCalc.gain(l, 62)
		assert_gte(v, prev, "gain must not decrease with enemy level %d" % l)
		prev = v


func test_gain_concrete() -> void:
	assert_eq(XpCalc.gain(5, 62), 72, "5*62/5 + 10")
	assert_eq(XpCalc.gain(1, 62), 22, "1*62/5 + 10")


func test_next_level_concrete() -> void:
	# Level 1 needs 48 XP to reach level 2.
	assert_eq(XpCalc.next_level(1, 0, 48), 2, "exactly 48 XP levels 1 -> 2")
	assert_eq(XpCalc.next_level(1, 47, 1), 2, "47 + 1 XP levels 1 -> 2")
	assert_eq(XpCalc.next_level(1, 0, 47), 1, "47 XP is not enough for level 2")
	# 108 total from level 1 reaches level 3 (48 + 60).
	assert_eq(XpCalc.next_level(1, 48, 60), 3, "carry-over XP levels 1 -> 3")
	# Big single gain can skip multiple levels: 300 total -> level 5.
	assert_eq(XpCalc.next_level(1, 0, 300), 5, "300 XP from level 1 reaches level 5")
	# No gain, no level change.
	assert_eq(XpCalc.next_level(10, 0, 0), 10, "no XP, no level change")
