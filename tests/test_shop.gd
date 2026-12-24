extends GutTest

## Smoke-tests the Shop panel (M2 economy): the catalog comes from
## GameData, buying debits gold and credits the bag via GameState, and
## the `closed` signal lets main.gd ungate player input.

var _shop: Shop
var _saved_bag: Dictionary = {}
var _saved_gold := 0
var _closed_count := 0  # member: GDScript 4 lambdas capture locals by value


func before_each() -> void:
	# GameState is a shared autoload: snapshot it so tests cannot leak state.
	_saved_bag = GameState.bag.duplicate(true)
	_saved_gold = GameState.gold
	GameState.bag.clear()
	GameState.gold = 300

	_shop = Shop.new()
	add_child(_shop)


func after_each() -> void:
	GameState.bag = _saved_bag
	GameState.gold = _saved_gold
	_shop.free()


## Build a pressed key event the way _unhandled_input() expects one.
func _key(keycode: Key) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.keycode = keycode
	ev.physical_keycode = keycode
	ev.pressed = true
	ev.echo = false
	return ev


func test_begin_opens_and_lists_every_item() -> void:
	_shop.begin("Pell")
	assert_true(_shop.is_open(), "shop must be open after begin()")
	assert_eq((_shop._ids as Array).size(), 5, "all 5 catalog items listed")


func test_buy_debits_gold_and_credits_bag() -> void:
	_shop.begin("Pell")
	var id := str((_shop._ids as Array)[0])
	var price := int(GameData.get_item(id).get("price", 0))
	var gold_before := GameState.gold

	_shop._unhandled_input(_key(KEY_E))

	assert_eq(GameState.gold, gold_before - price, "gold debited by the price")
	assert_eq(int(GameState.bag.get(id, 0)), 1, "item credited to the bag")


func test_buy_without_gold_fails_gracefully() -> void:
	_shop.begin("Pell")
	GameState.gold = 10
	var id := str((_shop._ids as Array)[0])

	_shop._unhandled_input(_key(KEY_E))

	assert_eq(GameState.gold, 10, "gold unchanged on a failed buy")
	assert_false(GameState.bag.has(id), "no item granted on a failed buy")
	assert_true((_shop._msg as Label).text.begins_with("Not enough gold"),
			"feedback message explains the failure")


func test_close_emits_closed_once() -> void:
	_closed_count = 0
	_shop.closed.connect(func() -> void: _closed_count += 1)
	_shop.begin("Pell")
	_shop.close()
	assert_false(_shop.is_open(), "shop is closed after close()")
	assert_eq(_closed_count, 1, "closed emitted exactly once")
	_shop.close()
	assert_eq(_closed_count, 1, "close() after close() is a no-op")
