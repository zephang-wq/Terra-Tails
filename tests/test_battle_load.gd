extends GutTest

## battle_layer.gd is UI-bound and not exercised by the other suites, so this
## test pins two things:
##   1. the script COMPILES in the live project context (its references to the
##      GameData/GameState autoloads and preloaded battle scripts all resolve).
##      A reintroduced bad identifier (e.g. a dangling buff constant) fails here.
##   2. the stat-stage helper _buffed_stat behaves per spec
##      (BUFF_MULT^|stacks|, raised for positive, lowered for negative, floor 1).


func test_battle_layer_compiles() -> void:
	var s: GDScript = load("res://scripts/battle/battle_layer.gd")
	assert_not_null(s, "battle_layer.gd must compile in the live project")
	if s == null:
		return
	assert_true(s.can_instantiate(), "BattleLayer must be instantiable")


func test_battle_layer_instantiates() -> void:
	var s: GDScript = load("res://scripts/battle/battle_layer.gd")
	if s == null:
		return
	var bl = s.new()
	assert_not_null(bl, "BattleLayer.new() must succeed")
	bl.free()


func test_buffed_stat_neutral_is_identity() -> void:
	var s: GDScript = load("res://scripts/battle/battle_layer.gd")
	if s == null:
		return
	assert_eq(int(s._buffed_stat(42, 0)), 42, "stage 0 must leave the stat unchanged")


func test_buffed_stat_positive_stages_raise() -> void:
	var s: GDScript = load("res://scripts/battle/battle_layer.gd")
	if s == null:
		return
	# 10 * 1.3^2 = 16.9 -> 17
	assert_eq(int(s._buffed_stat(10, 2)), 17, "+2 stages must be 1.3^2 x, rounded")
	# 2 * 1.3 = 2.6 -> 3
	assert_eq(int(s._buffed_stat(2, 1)), 3, "+1 stage must be 1.3 x, rounded")


func test_buffed_stat_negative_stages_lower() -> void:
	var s: GDScript = load("res://scripts/battle/battle_layer.gd")
	if s == null:
		return
	# 10 / 1.3^2 = 5.917 -> 6
	assert_eq(int(s._buffed_stat(10, -2)), 6, "-2 stages must be /1.3^2, rounded")


func test_buffed_stat_never_drops_below_one() -> void:
	var s: GDScript = load("res://scripts/battle/battle_layer.gd")
	if s == null:
		return
	assert_eq(int(s._buffed_stat(1, 1)), 1, "rounding must never push a 1-stat below 1")
	assert_gte(int(s._buffed_stat(1, -2)), 1, "floored result must stay >= 1")
