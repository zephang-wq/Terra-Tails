extends GutTest

## BattleLayer trainer-battle coverage (the M-2 trainer mode: multi-creature
## enemy team, no Catch/Run, XP + send-next + victory per faint).
##
## Conventions pinned here (see battle_layer.gd):
##   - start()/start_trainer() are called BEFORE add_child (the documented
##     order); _ready then builds the per-battle top menu and intro line.
##   - `def_up` raises the TARGET's def_buff (clamped at ±2) and names the
##     user in its message ("...guard rose!").
##   - A fainted trainer sends out the next team member (buffs reset,
##     _enemy_changed set, "Go, <name>!"); the replacement must not act or
##     drain in the same round.
##   - Wild and trainer battles both start with flat stat stages and a
##     re-rolled RNG (start() calls _rng.randomize()).

## A fresh two-creature trainer team (minted, so moves/PP/status are filled).
func _team() -> Array:
	return [
		GameState.make_creature("tidepinch", 10),
		GameState.make_creature("anvil_golem", 10),
	]


func _layer_script() -> GDScript:
	return load("res://scripts/battle/battle_layer.gd")


func test_start_trainer_sets_state() -> void:
	var bl = _layer_script().new()
	var p := GameState.make_creature("puffpelt", 10)
	p["atk_buff"] = 2
	p["def_buff"] = -1
	var team := _team()
	team[0]["atk_buff"] = 1
	team[0]["def_buff"] = -2
	bl.start_trainer(p, team, "Rival")
	add_child_autofree(bl)
	assert_true(bl.is_trainer, "is_trainer must be true after start_trainer")
	assert_eq(bl.trainer_name, "Rival", "trainer name must be stored")
	assert_eq(bl.enemy_idx, 0, "battle starts on the first team member")
	assert_eq(bl.enemy_team.size(), 2, "the full enemy team must be kept")
	assert_eq(bl.enemy, bl.enemy_team[0], "enemy must be the first team member")
	assert_eq(int(bl.player.get("atk_buff", 99)), 0, "player atk stage must start flat")
	assert_eq(int(bl.player.get("def_buff", 99)), 0, "player def stage must start flat")
	assert_eq(int(bl.enemy.get("atk_buff", 99)), 0, "enemy atk stage must start flat")
	assert_eq(int(bl.enemy.get("def_buff", 99)), 0, "enemy def stage must start flat")


func test_start_trainer_rejects_empty_team() -> void:
	var bl = _layer_script().new()
	bl.start_trainer(GameState.make_creature("puffpelt", 10), [], "Rival")
	assert_push_error("enemy team is empty", "an empty enemy team must be rejected with an error")
	assert_false(bl.is_trainer, "is_trainer must stay false when the team is empty")
	assert_eq(bl.enemy, {}, "enemy must stay empty when the team is empty")
	assert_true(bl.enemy_team.is_empty(), "enemy_team must stay empty when the team is empty")
	bl.free()


func test_start_wild_defaults() -> void:
	var bl = _layer_script().new()
	bl.start(GameState.make_creature("puffpelt", 10), "tidepinch", 10)
	add_child_autofree(bl)
	assert_false(bl.is_trainer, "wild battles must not be flagged as trainer battles")
	assert_eq(bl.trainer_name, "", "wild battles must not carry a trainer name")
	assert_eq(bl.enemy_team.size(), 1, "a wild battle is a one-member team")
	assert_eq(bl.enemy_idx, 0)
	assert_eq(bl.enemy, bl.enemy_team[0], "enemy must be the first team member")
	assert_eq(int(bl.enemy.get("level", 0)), 10, "the wild enemy must be minted at the requested level")


func test_trainer_top_menu_shape() -> void:
	var bl = _layer_script().new()
	bl.start_trainer(GameState.make_creature("puffpelt", 10), _team(), "Rival")
	add_child_autofree(bl)
	var labels: Array = []
	for b in bl._top_buttons:
		labels.append(b.text)
	assert_eq(labels, ["Fight", "Switch", "Bag"],
			"the trainer top menu must drop Catch and Run")


func test_wild_top_menu_shape() -> void:
	var bl = _layer_script().new()
	bl.start(GameState.make_creature("puffpelt", 10), "tidepinch", 10)
	add_child_autofree(bl)
	var labels: Array = []
	for b in bl._top_buttons:
		labels.append(b.text)
	assert_eq(labels, ["Fight", "Catch", "Switch", "Bag", "Run"],
			"the wild top menu must keep Catch and Run")


func test_guard_up_raises_target_def_and_costs_pp() -> void:
	var bl = _layer_script().new()
	var p := GameState.make_creature("puffpelt", 10)
	bl.start_trainer(p, _team(), "Rival")
	add_child_autofree(bl)
	# Pre-set so the +1 must clamp at the max, not just increment.
	bl.enemy["def_buff"] = 1
	var move := GameData.get_move("guard_up")
	assert_not_null(move, "guard_up must exist in the move pool")
	var pp_before: int = int(p.get("pp", {}).get("guard_up", 0))
	assert_eq(pp_before, 15, "puffpelt must know guard_up at its full PP of 15")
	await bl._do_action(true, move)
	assert_eq(int(bl.enemy.get("def_buff", 0)), 2,
			"def_up must raise the TARGET's guard, clamped at the max of 2")
	assert_eq(int(p.get("pp", {}).get("guard_up", 0)), pp_before - 1,
			"using guard_up must spend exactly 1 PP")
	assert_true(str(bl._message.text).contains("guard rose"),
			"the message must announce the guard raise")


func test_faint_awards_xp_and_sends_next_enemy() -> void:
	var bl = _layer_script().new()
	var p := GameState.make_creature("puffpelt", 10)
	bl.start_trainer(p, _team(), "Rival")
	add_child_autofree(bl)
	# Deterministic first KO: reef_slam (normal/physical p50, acc 100, STAB)
	# does 7-8 damage to a level-10 tidepinch (atk 15 vs def 16), so 7 HP
	# guarantees a faint before any random roll can save it.
	bl.enemy["hp"] = 7
	var xp_before: int = int(p.get("xp", 0))
	var move := GameData.get_move("reef_slam")
	await bl._fight_round(move)
	assert_eq(bl.enemy_idx, 1, "the faint must advance the active slot")
	assert_eq(bl.enemy, bl.enemy_team[1], "enemy must now be the second team member")
	var expected_gain: int = XpCalc.gain(10, 62)  # tidepinch: level 10, base_xp 62
	assert_eq(int(p.get("xp", 0)), xp_before + expected_gain,
			"the fainted enemy's full XP yield must be applied")
	assert_eq(int(p.get("level", 0)), 10, "134 XP at level 10 must not be enough to level up")
	assert_true(bl._enemy_changed, "the replacement flag must be set for the round it is sent")
	assert_true(str(bl._message.text).begins_with("Go, "),
			"the send-out message must lead with 'Go,'")
	assert_false(bl._over, "the battle must still be in progress with one enemy left")
