## BattleLayer — the M1 minimal battle overlay (CanvasLayer).
##
## Scope (M1): the player picks one of their moves each round; the enemy
## picks a random move. Turn order is by speed (ties go to the player).
## The only status move is `guard_up` (effect "def_up"): stacks a ×1.3
## defense buff on the caster (max 2 stacks). Winning grants XP (with
## level-ups); losing or running ends the battle. Catching/switching/
## items are M2.
##
## Usage (matches the Zone/Npc pattern — configure before `add_child`):
##   var bl := BattleLayer.new()
##   bl.start(player_creature_dict, enemy_species_id, enemy_level)
##   bl.battle_ended.connect(on_ended)   # "win" | "lose" | "run"
##   parent.add_child(bl)
##
## `player_creature` is a reference into GameState.party, so HP/XP/level
## mutations here persist after the battle.
##
## Controls: arrows/WASD move the selection, Z/E/Enter/Space confirm,
## X or Esc selects Run (from the menu). Buttons are also clickable.
class_name BattleLayer
extends CanvasLayer

## The battle math scripts are preloaded (not class_name-resolved) so this
## script parses headlessly, without the editor's global class cache.
const DamageScript := preload("res://scripts/battle/damage.gd")
const XpScript := preload("res://scripts/battle/xp.gd")
const StatsScript := preload("res://scripts/battle/stats.gd")
const TypeScript := preload("res://scripts/battle/type_chart.gd")

signal battle_ended(result: String)

const CREATURE_SPRITE_DIR := "res://assets/sprites/creatures/"
const DEF_BUFF := 1.3
const MAX_BUFF_STACKS := 2
const MAX_LEVEL := 100
const MESSAGE_DELAY := 0.7

const PLAYER_BAR_W := 200.0
const ENEMY_BAR_W := 240.0

var player: Dictionary = {}
var enemy: Dictionary = {}

var _rng := RandomNumberGenerator.new()
var _busy := false
var _over := false
var _player_buff := 0
var _enemy_buff := 0
var _selection := 0
var _menu_buttons: Array[Button] = []  # move buttons, then the Run button
var _menu_open := false
var _run_button: Button

# UI references (built in _ready).
var _message: Label
var _player_name: Label
var _enemy_name: Label
var _player_hp_text: Label
var _player_hp_fill: ColorRect
var _enemy_hp_fill: ColorRect
var _player_bar_max := PLAYER_BAR_W
var _enemy_bar_max := ENEMY_BAR_W


## Configure the battle. Call before `add_child`.
func start(player_c: Dictionary, enemy_species_id: String, enemy_level: int) -> void:
	player = player_c
	_rng.randomize()
	var sp := GameData.get_species(enemy_species_id)
	if sp.is_empty():
		push_error("BattleLayer.start: unknown enemy species '%s'" % enemy_species_id)
		return
	enemy = GameState.make_creature(enemy_species_id, maxi(enemy_level, 1))


func _ready() -> void:
	layer = 20
	_build_ui()
	_refresh_header()
	_update_hp()
	_set_selection(0)
	_show_menu(true)
	_message.text = "A wild %s appeared!" % _name_of(enemy)


# ---------------------------------------------------------------------------
# UI construction
# ---------------------------------------------------------------------------

func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)

	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.05, 0.09, 0.18, 0.98)
	root.add_child(bg)

	# --- Enemy block (top-right) ---
	_enemy_name = Label.new()
	_enemy_name.position = Vector2(760, 70)
	_enemy_name.add_theme_font_size_override("font_size", 22)
	root.add_child(_enemy_name)

	var ebar := _make_bar(Vector2(760, 105), ENEMY_BAR_W, Color(0.85, 0.3, 0.3))
	root.add_child(ebar.bg)
	_enemy_hp_fill = ebar.fill

	_sprite_at(root, _species_id_of(enemy), Vector2(920, 230))

	# --- Player block (bottom-left) ---
	_sprite_at(root, _species_id_of(player), Vector2(300, 470))

	_player_name = Label.new()
	_player_name.position = Vector2(60, 480)
	_player_name.add_theme_font_size_override("font_size", 22)
	root.add_child(_player_name)

	_player_hp_text = Label.new()
	_player_hp_text.position = Vector2(60, 512)
	_player_hp_text.add_theme_font_size_override("font_size", 16)
	root.add_child(_player_hp_text)

	var pbar := _make_bar(Vector2(60, 540), PLAYER_BAR_W, Color(0.3, 0.8, 0.35))
	root.add_child(pbar.bg)
	_player_hp_fill = pbar.fill

	# --- Message box (center) ---
	_message = Label.new()
	_message.position = Vector2(340, 250)
	_message.size = Vector2(600, 130)
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_message.add_theme_font_size_override("font_size", 22)
	_message.add_theme_color_override("font_color", Color(0.97, 0.97, 1.0))
	root.add_child(_message)

	# --- Move menu (bottom-right, 2x2 grid) + Run button ---
	var grid := GridContainer.new()
	grid.columns = 2
	grid.position = Vector2(840, 470)
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	root.add_child(grid)

	var move_ids: Array = player.get("moves", [])
	for mid in move_ids:
		if _menu_buttons.size() >= 4:
			break
		var move: Dictionary = GameData.get_move(str(mid))
		var label := str(move.get("name", "???"))
		var btn := _make_menu_button(label)
		btn.pressed.connect(_on_button_pressed.bind(_menu_buttons.size()))
		grid.add_child(btn)
		_menu_buttons.append(btn)

	_run_button = _make_menu_button("Run")
	_run_button.position = Vector2(1030, 620)
	_run_button.pressed.connect(_on_button_pressed.bind(_menu_buttons.size()))
	root.add_child(_run_button)
	_menu_buttons.append(_run_button)

	var hint := Label.new()
	hint.position = Vector2(60, 660)
	hint.text = "Arrows/WASD: select   Z/E/Enter/Space: confirm   X/Esc: Run"
	hint.add_theme_font_size_override("font_size", 14)
	hint.add_theme_color_override("font_color", Color(0.7, 0.75, 0.85))
	root.add_child(hint)


func _make_menu_button(label_text: String) -> Button:
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(170, 56)
	btn.text = label_text
	btn.add_theme_font_size_override("font_size", 18)
	btn.flat = false
	return btn


func _make_bar(pos: Vector2, max_w: float, _fill_color: Color) -> Dictionary:
	var bg := ColorRect.new()
	bg.position = pos
	bg.size = Vector2(max_w, 16)
	bg.color = Color(0.12, 0.15, 0.22)
	var fill := ColorRect.new()
	fill.position = Vector2.ZERO
	fill.size = Vector2(max_w, 16)
	fill.color = _fill_color
	bg.add_child(fill)
	return {"bg": bg, "fill": fill}


func _sprite_at(root: Control, species_id: String, pos: Vector2) -> void:
	var path := CREATURE_SPRITE_DIR + species_id + ".png"
	if not ResourceLoader.exists(path):
		push_warning("BattleLayer: missing creature sprite for '%s'" % species_id)
		return
	var sp := Sprite2D.new()
	sp.texture = load(path)
	sp.position = pos
	root.add_child(sp)


func _set_selection(index: int) -> void:
	if _menu_buttons.is_empty():
		return
	_selection = wrapi(index, 0, _menu_buttons.size())
	for i in _menu_buttons.size():
		var b := _menu_buttons[i]
		if i == _selection:
			b.modulate = Color(1.15, 1.2, 1.35)
		else:
			b.modulate = Color.WHITE


func _show_menu(shown: bool) -> void:
	_menu_open = shown
	for b in _menu_buttons:
		b.visible = shown
	if shown:
		_set_selection(0)


# ---------------------------------------------------------------------------
# Input
# ---------------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if _over:
		return
	var k := event as InputEventKey
	if k == null or not k.pressed or k.echo:
		return
	if not _menu_open:
		return
	match k.keycode:
		KEY_LEFT, KEY_A:
			_set_selection(_selection - 1)
		KEY_RIGHT, KEY_D:
			_set_selection(_selection + 1)
		KEY_UP, KEY_W:
			_set_selection(_selection - 2)
		KEY_DOWN, KEY_S:
			_set_selection(_selection + 2)
		KEY_Z, KEY_E, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
			_confirm_selection()
		KEY_X, KEY_ESCAPE:
			_set_selection(_menu_buttons.size() - 1)
			_confirm_selection()


func _on_button_pressed(index: int) -> void:
	if _busy or _over or not _menu_open:
		return
	_confirm(index)


func _confirm_selection() -> void:
	_confirm(_selection)


func _confirm(index: int) -> void:
	if _busy or _over or not _menu_open:
		return
	if index >= _menu_buttons.size():
		return
	_busy = true
	_show_menu(false)
	if index < player.get("moves", []).size():
		var move: Dictionary = GameData.get_move(str((player["moves"] as Array)[index]))
		await _fight_round(move)
	else:
		await _say("Got away safely!")
		_end("run")
	if not _over:
		_show_menu(true)


# ---------------------------------------------------------------------------
# Battle flow
# ---------------------------------------------------------------------------

func _fight_round(player_move: Dictionary) -> void:
	var enemy_move := _enemy_pick_move()
	var p_spe := int(player.get("stats", {}).get("spe", 5))
	var e_spe := int(enemy.get("stats", {}).get("spe", 5))
	if p_spe >= e_spe:
		await _do_action(true, player_move)
		if _over:
			return
		await _do_action(false, enemy_move)
	else:
		await _do_action(false, enemy_move)
		if _over:
			return
		await _do_action(true, player_move)
	_busy = false


func _enemy_pick_move() -> Dictionary:
	var move_ids: Array = enemy.get("moves", [])
	if move_ids.is_empty():
		return {}
	var mid: String = str(move_ids[_rng.randi() % move_ids.size()])
	return GameData.get_move(mid)


func _do_action(player_turn: bool, move: Dictionary) -> void:
	if move.is_empty():
		await _say("...")
		return
	var atk_c := player if player_turn else enemy
	var def_c := enemy if player_turn else player
	var move_name := str(move.get("name", "???"))
	await _say("%s used %s!" % [_name_of(atk_c), move_name])

	# --- Status move (power is null/0) ---
	if int(move.get("power", 0) or 0) <= 0:
		var effect := str(move.get("effect", ""))
		if effect == "def_up":
			if player_turn:
				_player_buff = mini(_player_buff + 1, MAX_BUFF_STACKS)
			else:
				_enemy_buff = mini(_enemy_buff + 1, MAX_BUFF_STACKS)
			await _say("%s's guard rose!" % _name_of(atk_c))
		else:
			await _say("...")
		return

	# --- Damage move ---
	var atk_sp := GameData.get_species(_species_id_of(atk_c))
	var def_sp := GameData.get_species(_species_id_of(def_c))
	var move_type := str(move.get("type", "normal"))
	var stab := (atk_sp.get("types", []) as Array).has(move_type)
	var mult := TypeScript.multiplier(move_type, def_sp.get("types", []), GameData.type_chart)
	var physical := str(move.get("category", "physical")) == "physical"
	var atk_key := "atk" if physical else "spa"
	var def_key := "def" if physical else "spd"
	var atk_stat := int(atk_c.get("stats", {}).get(atk_key, 10))
	var stacks := _player_buff if player_turn else _enemy_buff
	var def_stat := maxi(int(round(int(def_c.get("stats", {}).get(def_key, 10)) * pow(DEF_BUFF, stacks))), 1)

	var res := DamageScript.calculate(
		int(atk_c.get("level", 1)),
		int(move.get("power", 0) or 0),
		atk_stat,
		def_stat,
		stab,
		mult,
		_rng
	)
	if mult > 1.0:
		await _say("It's super effective!")
	elif mult > 0.0 and mult < 1.0:
		await _say("It's not very effective...")
	var dmg := int(res.get("damage", 0))
	if dmg > 0:
		def_c["hp"] = maxi(int(def_c.get("hp", 1)) - dmg, 0)
		_update_hp()
	else:
		await _say("The attack had no effect!")

	if int(def_c.get("hp", 0)) <= 0:
		await _say("%s fainted!" % _name_of(def_c))
		if player_turn:
			await _victory()
		else:
			await _defeat()


## Grant XP (and apply level-ups) to the player's active creature.
func _victory() -> void:
	var esp := GameData.get_species(_species_id_of(enemy))
	var gain := XpScript.gain(int(enemy.get("level", 1)), int(esp.get("base_xp", 50)))
	var before := maxi(int(player.get("level", 1)), 1)
	var xp := maxi(int(player.get("xp", 0)), 0) + gain
	var level := before
	while level < MAX_LEVEL and xp >= XpScript.xp_to_reach(level + 1) - XpScript.xp_to_reach(level):
		xp -= XpScript.xp_to_reach(level + 1) - XpScript.xp_to_reach(level)
		level += 1
	player["xp"] = xp
	if level > before:
		var old_max := int(player.get("max_hp", 1))
		_rebuild_stats(player)
		player["level"] = level
		var new_max := int(player.get("max_hp", 1))
		player["hp"] = clampi(int(player.get("hp", 0)) + (new_max - old_max), 1, new_max)
	await _say("%s gained %d XP!" % [_name_of(player), gain])
	if level > before:
		await _say("%s grew to level %d!" % [_name_of(player), level])
	_update_hp()
	_end("win")


func _defeat() -> void:
	await _say("All of your pals fainted...")
	_end("lose")


func _end(result: String) -> void:
	_over = true
	_busy = true
	_show_menu(false)
	battle_ended.emit(result)


## Say a message and wait for MESSAGE_DELAY.
func _say(msg: String) -> void:
	_message.text = msg
	await get_tree().create_timer(MESSAGE_DELAY).timeout


# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

func _refresh_header() -> void:
	_player_name.text = "%s  Lv.%d" % [_name_of(player), int(player.get("level", 1))]
	_enemy_name.text = "Wild %s  Lv.%d" % [_name_of(enemy), int(enemy.get("level", 1))]


func _update_hp() -> void:
	if _player_hp_fill == null:
		return
	var p_max := maxi(int(player.get("max_hp", 1)), 1)
	var p_hp := clampi(int(player.get("hp", 0)), 0, p_max)
	_player_hp_fill.size.x = _player_bar_max * float(p_hp) / float(p_max)
	_player_hp_text.text = "HP  %d / %d" % [p_hp, p_max]
	var e_max := maxi(int(enemy.get("max_hp", 1)), 1)
	var e_hp := clampi(int(enemy.get("hp", 0)), 0, e_max)
	_enemy_hp_fill.size.x = _enemy_bar_max * float(e_hp) / float(e_max)


## Same math as GameState._rebuild_stats (keeps max_hp in sync with level).
func _rebuild_stats(c: Dictionary) -> void:
	var sp := GameData.get_species(_species_id_of(c))
	if sp.is_empty():
		return
	var base: Dictionary = sp.get("base_stats", {})
	var level := maxi(int(c.get("level", 1)), 1)
	var stats: Dictionary = c.get("stats", {})
	stats["hp"] = StatsScript.hp_at_level(int(base.get("hp", 40)), level)
	stats["atk"] = StatsScript.stat_at_level(int(base.get("atk", 40)), level)
	stats["def"] = StatsScript.stat_at_level(int(base.get("def", 40)), level)
	stats["spa"] = StatsScript.stat_at_level(int(base.get("spa", 40)), level)
	stats["spd"] = StatsScript.stat_at_level(int(base.get("spd", 40)), level)
	stats["spe"] = StatsScript.stat_at_level(int(base.get("spe", 40)), level)
	c["max_hp"] = int(stats["hp"])


func _name_of(creature: Dictionary) -> String:
	var sp := GameData.get_species(_species_id_of(creature))
	return str(sp.get("name", "???"))


func _species_id_of(creature: Dictionary) -> String:
	return str(creature.get("species_id", ""))
