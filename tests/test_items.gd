extends GutTest

## Validates items.json (via the GameData bundle) and the GameState
## bag/gold operations the M2 economy builds on.

var bundle: Dictionary = {}
var _saved_bag: Dictionary = {}
var _saved_gold := 0


func before_all() -> void:
	bundle = GameData.load_all()
	assert_true(bundle["ok"], "GameData.load_all() must succeed")


func before_each() -> void:
	# GameState is a shared autoload: snapshot it so tests cannot leak state.
	_saved_bag = GameState.bag.duplicate(true)
	_saved_gold = GameState.gold
	GameState.bag.clear()
	GameState.gold = 300


func after_each() -> void:
	GameState.bag = _saved_bag
	GameState.gold = _saved_gold


func test_five_items_with_expected_ids() -> void:
	var items: Dictionary = bundle["items"]
	assert_eq(items.size(), 5, "exactly 5 items")
	for id in ["drift_ball", "crest_ball", "storm_ball", "silt_balm", "shore_balm"]:
		assert_true(items.has(id), "item '%s' must exist" % id)


func test_balls_reference_real_tiers() -> void:
	var items: Dictionary = bundle["items"]
	for id in ["drift_ball", "crest_ball", "storm_ball"]:
		var it: Dictionary = items[id]
		assert_eq(str(it.get("kind", "")), "ball", "%s must be a ball" % id)
		assert_true(CatchCalc.BALLS.has(str(it.get("ball", ""))), "%s must map to a real ball tier" % id)


func test_heal_items_are_sane() -> void:
	var items: Dictionary = bundle["items"]
	var silt: Dictionary = items["silt_balm"]
	assert_eq(str(silt.get("kind", "")), "heal", "silt_balm must be a heal")
	assert_eq(str(silt.get("heal_mode", "")), "amount", "silt_balm heals a fixed amount")
	assert_true(int(silt.get("heal_amount", 0)) > 0, "silt_balm heal_amount must be > 0")
	var shore: Dictionary = items["shore_balm"]
	assert_eq(str(shore.get("kind", "")), "heal", "shore_balm must be a heal")
	assert_eq(str(shore.get("heal_mode", "")), "full", "shore_balm heals fully")


func test_prices_match_economy() -> void:
	var items: Dictionary = bundle["items"]
	assert_eq(int(items["drift_ball"].get("price", -1)), 80, "drift_ball costs 80")
	assert_eq(int(items["crest_ball"].get("price", -1)), 200, "crest_ball costs 200")
	assert_eq(int(items["storm_ball"].get("price", -1)), 400, "storm_ball costs 400")
	assert_eq(int(items["silt_balm"].get("price", -1)), 60, "silt_balm costs 60")
	assert_eq(int(items["shore_balm"].get("price", -1)), 150, "shore_balm costs 150")


func test_add_item_stacks() -> void:
	GameState.add_item("drift_ball", 2)
	GameState.add_item("drift_ball", 3)
	assert_eq(int(GameState.bag.get("drift_ball", 0)), 5, "adds must stack")


func test_consume_insufficient_fails_and_keeps_bag() -> void:
	GameState.add_item("drift_ball", 1)
	assert_false(GameState.consume_item("drift_ball", 2), "insufficient bag must fail")
	assert_eq(int(GameState.bag.get("drift_ball", 0)), 1, "bag must be untouched on failure")
	assert_false(GameState.consume_item("crest_ball", 1), "missing item must fail")


func test_consume_drops_empty_stack() -> void:
	GameState.add_item("silt_balm", 1)
	assert_true(GameState.consume_item("silt_balm", 1), "exact-consume must succeed")
	assert_false(GameState.bag.has("silt_balm"), "zero-count stack must be removed")


func test_gold_spend() -> void:
	assert_true(GameState.has_enough_gold(300), "300 covers 300")
	assert_false(GameState.has_enough_gold(301), "300 does not cover 301")
	assert_true(GameState.spend(120), "spend within balance must succeed")
	assert_eq(GameState.gold, 180, "spend deducts")
	assert_false(GameState.spend(181), "spend above balance must fail")
	assert_eq(GameState.gold, 180, "balance must be untouched on failure")
	GameState.add_gold(50)
	assert_eq(GameState.gold, 230, "add_gold increases balance")
