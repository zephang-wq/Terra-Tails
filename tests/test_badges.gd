extends GutTest

## Validates the GameState badge API (award, idempotency, membership) and
## that new_game() resets badge state. GameState is a shared autoload, so
## every test snapshots and restores its state to avoid cross-test leaks.

var _saved_badges: Array[String] = []
var _saved_party: Array = []
var _saved_box: Array = []
var _saved_bag: Dictionary = {}
var _saved_gold := 0
var _saved_flags: Dictionary = {}
var _saved_seen: Array[String] = []
var _saved_caught: Array[String] = []
var _saved_zone := ""
var _saved_tile := Vector2i.ZERO


func before_each() -> void:
	# Snapshot the shared autoload so tests cannot leak state.
	_saved_badges = GameState.badges.duplicate()
	_saved_party = GameState.party.duplicate(true)
	_saved_box = GameState.box.duplicate(true)
	_saved_bag = GameState.bag.duplicate(true)
	_saved_gold = GameState.gold
	_saved_flags = GameState.flags.duplicate(true)
	_saved_seen = GameState.dex_seen.duplicate()
	_saved_caught = GameState.dex_caught.duplicate()
	_saved_zone = GameState.player_zone
	_saved_tile = GameState.player_tile
	GameState.badges.clear()


func after_each() -> void:
	GameState.badges = _saved_badges
	GameState.party = _saved_party
	GameState.box = _saved_box
	GameState.bag = _saved_bag
	GameState.gold = _saved_gold
	GameState.flags = _saved_flags
	GameState.dex_seen = _saved_seen
	GameState.dex_caught = _saved_caught
	GameState.player_zone = _saved_zone
	GameState.player_tile = _saved_tile


func test_add_badge_appends_and_reports_new_award() -> void:
	assert_false(GameState.has_badge("crestgate_quarry"), "starts clean")
	var first := GameState.add_badge("crestgate_quarry")
	assert_true(first, "first award must return true")
	assert_eq(GameState.badges.size(), 1, "badge recorded exactly once")
	assert_eq(str(GameState.badges[0]), "crestgate_quarry", "badge stored in award order")


func test_add_badge_is_idempotent() -> void:
	GameState.add_badge("gridhall")
	var second := GameState.add_badge("gridhall")
	assert_false(second, "re-awarding the same badge must return false")
	assert_eq(GameState.badges.size(), 1, "duplicate award must not append")


func test_add_badge_empty_id_is_ignored() -> void:
	var result := GameState.add_badge("")
	assert_false(result, "empty badge id must be rejected")
	assert_true(GameState.badges.is_empty(), "empty badge id must not be stored")


func test_has_badge_membership() -> void:
	GameState.add_badge("brinemouth_docks")
	GameState.add_badge("saltgrass_hollow")
	assert_true(GameState.has_badge("brinemouth_docks"), "awarded badge is held")
	assert_true(GameState.has_badge("saltgrass_hollow"), "second badge is held")
	assert_false(GameState.has_badge("crestgate_quarry"), "unawarded badge is not held")


func test_new_game_clears_badges_and_awards_remain_possible() -> void:
	GameState.add_badge("crestgate_quarry")
	GameState.add_badge("gridhall")
	GameState.new_game()
	assert_true(GameState.badges.is_empty(), "new_game must clear all badges")
	assert_false(GameState.has_badge("crestgate_quarry"), "old badge must no longer count")
	# The cleared state is usable again, not locked.
	assert_true(GameState.add_badge("gridhall"), "awards work after new_game")
