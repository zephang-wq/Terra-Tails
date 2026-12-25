extends GutTest

## BattleLayer mid-battle switch coverage (M-3: when the active pal faints,
## the next surviving party member is sent in automatically; it neither
## acts nor drains for the rest of that round, and the battle continues to
## a decision instead of ending in defeat).
##
## Conventions pinned here (see battle_layer.gd):
##   - `player` is a reference into GameState.party[0] (main.gd dispatches
##     party[0] to start/start_trainer), so the tests build the party first.
##   - _try_send_next_player() swaps party[0] <-> party[i] (the manual
##     switch pattern), zeroes the OUTGOING pal's stat stages (stages never
##     survive a switch), sets _player_changed, and announces "Go, <name>!".
##   - _player_changed gates the rest of the round: the replacement must not
##     use its move (slow branch) and must not take end-of-turn drain.
##   - battle_ended emits "win" / "lose" via _end().

func _layer_script() -> GDScript:
	return load("res://scripts/battle/battle_layer.gd")


## A single tidepinch enemy pinned to one 100%-accuracy damaging move, so
## every round is deterministic: it always hits, always deals at least its
## minimum damage, and always uses reef_slam.
func _pinned_enemy() -> Dictionary:
	var e := GameState.make_creature("tidepinch", 10)
	e["moves"] = ["reef_slam"]
	e["pp"] = {"reef_slam": 20}
	return e


func test_player_faint_auto_sends_next_and_battle_continues() -> void:
	var saved_party := GameState.party.duplicate()
	var bl = _layer_script().new()
	var p := GameState.make_creature("puffpelt", 10)
	var q := GameState.make_creature("puffpelt", 10)
	p["marker"] = "first"
	q["marker"] = "second"
	GameState.party = [p, q]
	bl.start_trainer(p, [_pinned_enemy()], "Rival")
	add_child_autofree(bl)
	# The active pal faints this round no matter the speed order: it is
	# asleep (deterministic action skip) at 1 HP against a 100%-accuracy hit.
	p["status"] = "sleep"
	p["status_turns"] = 3
	p["hp"] = 1
	p["atk_buff"] = 1  # set AFTER start_trainer, which flattens stages
	# The replacement cannot lose the battle before the KO: huge HP, and the
	# enemy (7-9 damage/round per the pinned stats) outlasts none of it.
	q["hp"] = 999
	bl.enemy["hp"] = 40  # survives round 1; q's reef_slam (7-9) ends it by 6
	var move := GameData.get_move("reef_slam")

	await bl._fight_round(move)

	# --- The faint was answered by a switch, not a defeat ---
	assert_false(bl._over, "one surviving pal must keep the battle going")
	assert_true(str(bl._message.text).begins_with("Go, "),
			"the send-out message must lead with 'Go,'")
	assert_eq(str(bl.player.get("marker", "")), "second",
			"the second party member must become the active pal")
	assert_eq(str(GameState.party[0].get("marker", "")), "second",
			"party[0] must hold the replacement")
	assert_eq(str(GameState.party[1].get("marker", "")), "first",
			"the fainted pal must be swapped to its old slot")
	assert_eq(int(p.get("hp", 999)), 0, "the fainted pal must be at 0 HP")

	# --- The replacement is a fresh start ---
	assert_eq(int(p.get("atk_buff", 99)), 0,
			"the outgoing pal's stat stages must be lost on the switch")
	assert_true(bl._player_changed,
			"the replacement flag must be set for the round it is sent")
	assert_eq(int(bl.enemy.get("hp", 0)), 40,
			"the replacement must not have acted in the round it was sent")

	# --- The battle continues and is won by the replacement ---
	watch_signals(bl)
	var rounds := 0
	while not bl._over and rounds < 12:
		await bl._fight_round(move)
		rounds += 1
	assert_true(bl._over, "the replacement must eventually KO the enemy")
	# The continued battle must end as a win, not a loss.
	assert_signal_emitted(bl, "battle_ended")
	assert_signal_emitted_with_parameters(bl, "battle_ended", ["win"])
	GameState.party = saved_party


func test_last_player_faint_is_a_defeat() -> void:
	var saved_party := GameState.party.duplicate()
	var bl = _layer_script().new()
	var p := GameState.make_creature("puffpelt", 10)
	p["marker"] = "only"
	GameState.party = [p]
	bl.start_trainer(p, [_pinned_enemy()], "Rival")
	add_child_autofree(bl)
	p["status"] = "sleep"
	p["status_turns"] = 3
	p["hp"] = 1
	var move := GameData.get_move("reef_slam")
	watch_signals(bl)

	await bl._fight_round(move)

	assert_true(bl._over, "with no survivors the battle must end")
	# A wiped-out party must end the battle as a defeat.
	assert_signal_emitted(bl, "battle_ended")
	assert_signal_emitted_with_parameters(bl, "battle_ended", ["lose"])
	assert_true(str(bl._message.text).contains("fainted"),
			"the defeat line must announce the party being down")
	GameState.party = saved_party
