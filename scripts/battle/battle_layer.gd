## BattleLayer — the M2 battle overlay (CanvasLayer).
##
## FireRed-style two-level menu:
##   Top level: Fight / Catch / Switch / Bag / Run
##   Fight  -> up to 4 moves
##   Catch  -> the balls you carry (Drift / Crest / Storm)
##   Switch -> party members 2..N (only those still standing)
##   Bag    -> the heals you carry (Silt Balm / Shore Balm)
##
## Catching, switching and using a bag item all consume the player's turn:
## the enemy then takes one action (a failed catch is released, and the
## enemy attacks). Run ends the battle with result "run".
##
## Winning grants XP (with level-ups) plus gold (30 + enemy_level * 10).
## If the leveled-up creature reaches its species' evolution level, it
## evolves on the spot: species_id switches to the target, the learnset is
## adopted from the target, and stats are rebuilt (full heal).
##
## Usage (matches the Zone/Npc pattern — configure before `add_child`):
##   var bl := BattleLayer.new()
##   bl.start(player_creature_dict, enemy_species_id, enemy_level)   # wild
##   # or
##   bl.start_trainer(player_creature_dict, creature_dicts, "Corin") # trainer
##   bl.battle_ended.connect(on_ended)   # "win" | "lose" | "run" | "caught"
##   parent.add_child(bl)
##
## Trainer battles: the enemy is a multi-creature team. Catch and Run are
## unavailable (you cannot flee or catch a trainer's pals). Each enemy that
## faints grants XP (and can trigger a level-up and an evolution); gold is
## paid once, at victory, summed over the whole team.
##
## `player_creature` is a reference into GameState.party, so HP/XP/level
## mutations here persist after the battle.
##
## Controls: arrows/WASD move the selection, Z/E/Enter/Space confirms,
## X or Esc goes back (from a submenu) or moves the selection to Run
## (from the top menu). Buttons are also clickable.
class_name BattleLayer
extends CanvasLayer

## The battle math scripts are preloaded (not class_name-resolved) so this
## script parses headlessly, without the editor's global class cache.
const DamageScript := preload("res://scripts/battle/damage.gd")
const XpScript := preload("res://scripts/battle/xp.gd")
const StatsScript := preload("res://scripts/battle/stats.gd")
const TypeScript := preload("res://scripts/battle/type_chart.gd")
const CatchScript := preload("res://scripts/battle/catch.gd")
const EvolutionScript := preload("res://scripts/evolution.gd")

signal battle_ended(result: String)

const CREATURE_SPRITE_DIR := "res://assets/sprites/creatures/"
const PANEL_TEX := "res://assets/ui/panel.png"
const ICONS_DIR := "res://assets/ui/icons/"
## Battle stat-change multiplier per stage. stage >= 0 raises, < 0 lowers.
const BUFF_MULT := 1.3
const MAX_BUFF_STACKS := 2
const MAX_LEVEL := 100
const MESSAGE_DELAY := 0.7
const WIN_GOLD_BASE := 30
const WIN_GOLD_PER_LEVEL := 10

## Era-style flat UI (STYLE.md §7), the same palette as shop.gd.
const C_INK := Color("#14161F")     # ink    — outlines, borders, text ink
const C_SLATE := Color("#2A2D3E")   # slate  — panel fill
const C_SNOW := Color("#F2F4F8")    # snow   — bright base text

const PLAYER_BAR_W := 200.0
const ENEMY_BAR_W := 240.0

var player: Dictionary = {}
var enemy: Dictionary = {}
# --- Trainer-battle state (wild battles run a 1-member team) ---
var enemy_team: Array = []
var enemy_idx := 0
var is_trainer := false
var trainer_name := ""
## Set when a sent-out enemy faints mid-round; its replacement must not act.
var _enemy_changed := false
## Set when the active player faints mid-round and a replacement is sent in;
## the replacement must not act or drain the rest of that round (the enemy
## already moved this turn). Mirrors _enemy_changed on the player side.
var _player_changed := false
## W0 battle backdrop: a res:// (or other loadable) image path set by Main
## BEFORE add_child. Empty, or failing to load, keeps the classic flat
## background — the battle never depends on the art existing.
var backdrop_path := ""

var _rng := RandomNumberGenerator.new()
var _busy := false
var _over := false

# --- Menu state: "top" (5 actions) or "sub" (contextual list) ---
var _menu_state := "top"
var _sub_kind := ""
var _sub_values: Array = []
var _selection := 0
var _top_buttons: Array[Button] = []
var _sub_buttons: Array[Button] = []
var _top_row: GridContainer
var _sub_grid: GridContainer
## Move-description panel, shown to the LEFT of the battle menu while a move
## in the Fight submenu is highlighted (keyboard selection or mouse hover).
var _desc_panel: Panel
var _desc_title: Label
var _desc_text: Label

# UI references (built in _ready).
## §7 flat bubble behind the message label: dark slate fill, 2-px ink border.
var _msg_panel: Panel
var _message: Label
var _player_name: Label
var _enemy_name: Label
var _gold_label: Label
var _player_hp_text: Label
var _player_hp_fill: ColorRect
## Thin blue XP bar directly under the player HP bar (player only).
var _player_xp_fill: ColorRect
var _enemy_hp_fill: ColorRect
var _player_bar_max := PLAYER_BAR_W
var _enemy_bar_max := ENEMY_BAR_W
var _player_sprite: Sprite2D
var _enemy_sprite: Sprite2D
var _hp_ready := false
var _bar_tweens: Dictionary = {}
var _flash_tween: Tween
var _faint_tween: Tween


## Configure a wild battle. Call before `add_child`.
func start(player_c: Dictionary, enemy_species_id: String, enemy_level: int) -> void:
	player = player_c
	# Stat stages don't carry over between fights; each battle starts flat.
	player["atk_buff"] = 0
	player["def_buff"] = 0
	_rng.randomize()
	var sp := GameData.get_species(enemy_species_id)
	if sp.is_empty():
		push_error("BattleLayer.start: unknown enemy species '%s'" % enemy_species_id)
		return
	enemy = GameState.make_creature(enemy_species_id, maxi(enemy_level, 1))
	enemy_team = [enemy]
	enemy_idx = 0
	is_trainer = false
	trainer_name = ""
	_enemy_changed = false
	_player_changed = false


## Configure a trainer battle against a multi-creature enemy team.
## `enemy_team_in` must hold fresh creature dicts (GameState.make_creature).
## Call before `add_child`.
func start_trainer(player_c: Dictionary, enemy_team_in: Array, trainer_name_in: String) -> void:
	player = player_c
	# Stat stages don't carry over between fights; each battle starts flat.
	player["atk_buff"] = 0
	player["def_buff"] = 0
	_rng.randomize()
	if enemy_team_in.is_empty():
		push_error("BattleLayer.start_trainer: enemy team is empty")
		return
	for c in enemy_team_in:
		c["atk_buff"] = 0
		c["def_buff"] = 0
	enemy_team = enemy_team_in
	enemy_idx = 0
	is_trainer = true
	trainer_name = trainer_name_in
	enemy = enemy_team[0]
	_enemy_changed = false
	_player_changed = false


func _ready() -> void:
	layer = 20
	_build_ui()
	_refresh_header()
	_update_hp()
	_show_menu(true)
	if is_trainer:
		_message.text = "%s challenges you!\nGo, %s!" % [trainer_name, _name_of(enemy)]
	else:
		_message.text = "A wild %s appeared!" % _name_of(enemy)


# ---------------------------------------------------------------------------
# UI construction
# ---------------------------------------------------------------------------

## Load a backdrop texture. `res://` paths go through the import pipeline
## (export-safe); everything else falls back to a raw file read so
## runtime-generated images (and headless user:// files) also work.
## Returns null on any failure so the caller can keep the flat background.
func _load_backdrop_texture(path: String) -> Texture2D:
	if path.is_empty():
		return null
	if ResourceLoader.exists(path):
		var t := load(path) as Texture2D
		if t != null:
			return t
	# Raw file read only for paths that actually exist on disk, so a bad
	# path stays quiet instead of logging engine errors.
	if FileAccess.file_exists(path):
		var img := Image.load_from_file(path)
		if img != null:
			return ImageTexture.create_from_image(img)
	return null


func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)

	# Background: a zone backdrop image when one loads, otherwise the
	# classic flat color. (W0 art: backdrop_path, set before add_child.)
	var backdrop := _load_backdrop_texture(backdrop_path)
	if backdrop != null:
		var bg := TextureRect.new()
		bg.texture = backdrop
		bg.set_anchors_preset(Control.PRESET_FULL_RECT)
		bg.stretch_mode = TextureRect.STRETCH_KEEP
		root.add_child(bg)
	else:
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

	_enemy_sprite = _sprite_at(root, _species_id_of(enemy), Vector2(920, 230))

	# --- Player block (bottom-left) ---
	_player_sprite = _sprite_at(root, _species_id_of(player), Vector2(300, 470))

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

	# XP bar (player only): thin blue bar directly under the HP bar.
	var xbg := ColorRect.new()
	xbg.position = Vector2(60, 560)
	xbg.size = Vector2(PLAYER_BAR_W, 8)
	xbg.color = Color(0.12, 0.15, 0.22)
	_player_xp_fill = ColorRect.new()
	_player_xp_fill.position = Vector2.ZERO
	_player_xp_fill.size = Vector2(PLAYER_BAR_W, 8)
	_player_xp_fill.color = Color(0.27, 0.45, 0.89)
	xbg.add_child(_player_xp_fill)
	root.add_child(xbg)

	# --- Gold display (top-left) ---
	_gold_label = Label.new()
	_gold_label.position = Vector2(24, 70)
	_gold_label.add_theme_font_size_override("font_size", 18)
	_gold_label.add_theme_color_override("font_color", Color(0.95, 0.87, 0.45))
	root.add_child(_gold_label)

	# --- Message bubble (§7 flat slate + ink border) ---
	# Sits in the free band LEFT of the battle menu (menu starts at x820),
	# below the player HP block (ends y556) and the description panel (ends
	# y570), above the hint text (y660). Always visible so the current line
	# is never lost against the backdrop.
	_msg_panel = Panel.new()
	_msg_panel.position = Vector2(60, 572)
	_msg_panel.size = Vector2(748, 84)
	var mstyle := StyleBoxFlat.new()
	mstyle.bg_color = C_SLATE
	mstyle.border_width_left = 2
	mstyle.border_width_top = 2
	mstyle.border_width_right = 2
	mstyle.border_width_bottom = 2
	mstyle.border_color = C_INK
	_msg_panel.add_theme_stylebox_override("panel", mstyle)
	root.add_child(_msg_panel)

	_message = Label.new()
	_message.position = Vector2(16, 10)
	_message.size = Vector2(716, 64)
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_message.add_theme_font_size_override("font_size", 18)
	_message.add_theme_color_override("font_color", C_SNOW)
	_message.add_theme_color_override("font_outline_color", C_INK)
	_message.add_theme_constant_override("outline_size", 3)
	_msg_panel.add_child(_message)

	# --- Menu (bottom-right): top row (2 cols, 5 actions) + sub grid ---
	var menu := VBoxContainer.new()
	menu.position = Vector2(820, 450)
	menu.add_theme_constant_override("separation", 8)
	root.add_child(menu)

	_top_row = GridContainer.new()
	_top_row.columns = 2
	_top_row.add_theme_constant_override("h_separation", 8)
	_top_row.add_theme_constant_override("v_separation", 8)
	menu.add_child(_top_row)

	var top_labels: Array[String]
	if is_trainer:
		top_labels = ["Fight", "Switch", "Bag"]
	else:
		top_labels = ["Fight", "Catch", "Switch", "Bag", "Run"]
	for i in top_labels.size():
		var btn := _make_menu_button(top_labels[i], Vector2(150, 44))
		btn.pressed.connect(_on_top_pressed.bind(i))
		_top_row.add_child(btn)
		_top_buttons.append(btn)

	_sub_grid = GridContainer.new()
	_sub_grid.columns = 2
	_sub_grid.add_theme_constant_override("h_separation", 8)
	_sub_grid.add_theme_constant_override("v_separation", 8)
	_sub_grid.visible = false
	menu.add_child(_sub_grid)

	var hint := Label.new()
	hint.position = Vector2(60, 660)
	if is_trainer:
		hint.text = "Arrows/WASD: move   Z/E/Enter/Space: confirm   X/Esc: back"
	else:
		hint.text = "Arrows/WASD: move   Z/E/Enter/Space: confirm   X/Esc: back / Run"
	hint.add_theme_font_size_override("font_size", 14)
	hint.add_theme_color_override("font_color", Color(0.7, 0.75, 0.85))
	root.add_child(hint)

	# --- Move-description panel (§7 flat slate + ink border) ---
	# Sits to the LEFT of the bottom-right menu; visible only while a move in
	# the Fight submenu is highlighted (keyboard selection or mouse hover).
	_desc_panel = Panel.new()
	_desc_panel.position = Vector2(396, 450)
	_desc_panel.size = Vector2(412, 120)
	var dstyle := StyleBoxFlat.new()
	dstyle.bg_color = C_SLATE
	dstyle.border_width_left = 2
	dstyle.border_width_top = 2
	dstyle.border_width_right = 2
	dstyle.border_width_bottom = 2
	dstyle.border_color = C_INK
	_desc_panel.add_theme_stylebox_override("panel", dstyle)
	_desc_panel.visible = false
	root.add_child(_desc_panel)

	_desc_title = Label.new()
	_desc_title.position = Vector2(16, 12)
	_desc_title.size = Vector2(380, 26)
	_desc_title.add_theme_font_size_override("font_size", 18)
	_desc_title.add_theme_color_override("font_color", C_SNOW)
	_desc_title.add_theme_color_override("font_outline_color", C_INK)
	_desc_title.add_theme_constant_override("outline_size", 4)
	_desc_panel.add_child(_desc_title)

	_desc_text = Label.new()
	_desc_text.position = Vector2(16, 44)
	_desc_text.size = Vector2(380, 68)
	_desc_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc_text.add_theme_font_size_override("font_size", 15)
	_desc_text.add_theme_color_override("font_color", C_SNOW)
	_desc_text.add_theme_color_override("font_outline_color", C_INK)
	_desc_text.add_theme_constant_override("outline_size", 3)
	_desc_panel.add_child(_desc_text)


func _make_menu_button(label_text: String, min_size: Vector2) -> Button:
	var btn := Button.new()
	btn.custom_minimum_size = min_size
	btn.text = label_text
	btn.add_theme_font_size_override("font_size", 18)
	btn.flat = false
	# W8 UI kit: every menu button uses the nine-slice panel sprite.
	for state: String in ["normal", "hover", "pressed", "focus"]:
		var sb := StyleBoxTexture.new()
		sb.texture = load(PANEL_TEX)
		# Godot 4.8: nine-slice borders live on the texture margins (border_* is gone).
		sb.set_texture_margin_all(3)
		match state:
			"hover":
				sb.modulate_color = Color(1.1, 1.15, 1.3)
			"pressed":
				sb.modulate_color = Color(0.85, 0.88, 0.95)
		btn.add_theme_stylebox_override(state, sb)
	return btn


## Show the highlighted move's description; hide the panel otherwise.
## `index` is a row in the Fight submenu (`_sub_values`); pass -1 to hide.
func _refresh_move_desc(index: int) -> void:
	if _desc_panel == null:
		return
	if index < 0 or _menu_state != "sub" or _sub_kind != "moves" \
			or index >= _sub_values.size():
		_desc_panel.visible = false
		return
	var mv: Dictionary = GameData.get_move(str(_sub_values[index]))
	_desc_title.text = "%s  ·  %s %s" % [
		str(mv.get("name", "???")),
		str(mv.get("type", "normal")),
		str(mv.get("category", "")),
	]
	_desc_text.text = str(mv.get("description", ""))
	_desc_panel.visible = true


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


func _sprite_at(root: Control, species_id: String, pos: Vector2) -> Sprite2D:
	var path := CREATURE_SPRITE_DIR + species_id + ".png"
	if not ResourceLoader.exists(path):
		push_warning("BattleLayer: missing creature sprite for '%s'" % species_id)
		return null
	var sp := Sprite2D.new()
	sp.texture = load(path)
	sp.position = pos
	root.add_child(sp)
	return sp


## Re-point the player sprite at a new species (switch / evolution).
func _swap_player_sprite() -> void:
	if _player_sprite == null or not is_instance_valid(_player_sprite):
		return
	# A faint/flash tween may still be animating this sprite; stop it.
	for tw in [_faint_tween, _flash_tween]:
		if tw != null and tw.is_valid():
			tw.kill()
	var path := CREATURE_SPRITE_DIR + _species_id_of(player) + ".png"
	if not ResourceLoader.exists(path):
		push_warning("BattleLayer: missing creature sprite for '%s'" % _species_id_of(player))
		return
	_player_sprite.texture = load(path)
	_player_sprite.position = Vector2(300, 470)
	_player_sprite.scale = Vector2.ONE
	_player_sprite.modulate = Color.WHITE


## Re-point the enemy sprite at a new species (next team member sent out).
func _swap_enemy_sprite() -> void:
	if _enemy_sprite == null or not is_instance_valid(_enemy_sprite):
		return
	# A faint/flash tween may still be animating this sprite; stop it.
	for tw in [_faint_tween, _flash_tween]:
		if tw != null and tw.is_valid():
			tw.kill()
	var path := CREATURE_SPRITE_DIR + _species_id_of(enemy) + ".png"
	if not ResourceLoader.exists(path):
		push_warning("BattleLayer: missing creature sprite for '%s'" % _species_id_of(enemy))
		return
	_enemy_sprite.texture = load(path)
	_enemy_sprite.position = Vector2(920, 230)
	_enemy_sprite.scale = Vector2.ONE
	_enemy_sprite.modulate = Color.WHITE


# ---------------------------------------------------------------------------
# Menu navigation
# ---------------------------------------------------------------------------

func _current_buttons() -> Array[Button]:
	return _top_buttons if _menu_state == "top" else _sub_buttons


func _set_selection(index: int) -> void:
	var btns := _current_buttons()
	if btns.is_empty():
		return
	_selection = wrapi(index, 0, btns.size())
	for i in btns.size():
		if i == _selection:
			btns[i].modulate = Color(1.15, 1.2, 1.35)
		else:
			btns[i].modulate = Color.WHITE
	# Keep the move-description panel in sync with the highlighted row.
	_refresh_move_desc(_selection if _menu_state == "sub" and _sub_kind == "moves" else -1)


func _show_menu(shown: bool) -> void:
	if _top_row == null:
		return
	_top_row.visible = shown and _menu_state == "top"
	_sub_grid.visible = shown and _menu_state == "sub"
	if _desc_panel != null:
		_desc_panel.visible = shown and _menu_state == "sub" and _sub_kind == "moves"
	if shown:
		_set_selection(0)


func _back_to_top() -> void:
	_menu_state = "top"
	_sub_kind = ""
	_sub_values.clear()
	_sub_buttons.clear()
	for c in _sub_grid.get_children():
		_sub_grid.remove_child(c)
		c.free()
	_show_menu(true)


## Build and show the contextual submenu for one of the top-level actions.
func _open_sub(kind: String) -> void:
	var values: Array = []
	var labels: Array[String] = []
	var icons: Array[String] = []   # icon file stem per row ("" = none)
	match kind:
		"moves":
			var mids: Array = player.get("moves", [])
			var pp: Dictionary = player.get("pp", {})
			for i in mini(mids.size(), 4):
				var mid: String = str(mids[i])
				var mv: Dictionary = GameData.get_move(mid)
				values.append(mid)
				labels.append("%s (%d/%d)" % [str(mv.get("name", "???")), int(pp.get(mid, 0)), int(mv.get("pp", 0))])
				icons.append(str(mv.get("type", "")))
		"balls":
			for id in GameData.items:
				var it: Dictionary = GameData.items[id]
				if str(it.get("kind", "")) == "ball" and GameState.has_item(str(id)):
					values.append(str(id))
					labels.append("%s  x%d" % [str(it.get("name", id)), int(GameState.bag.get(str(id), 0))])
					icons.append(str(id))
		"party":
			for i in range(1, GameState.party.size()):
				var c: Dictionary = GameState.party[i]
				if int(c.get("hp", 0)) > 0:
					values.append(i)
					labels.append("%s  Lv.%d" % [_name_of(c), int(c.get("level", 1))])
					icons.append("")
		"bag":
			for id in GameData.items:
				var it: Dictionary = GameData.items[id]
				if str(it.get("kind", "")) == "heal" and GameState.has_item(str(id)):
					values.append(str(id))
					labels.append("%s  x%d" % [str(it.get("name", id)), int(GameState.bag.get(str(id), 0))])
					icons.append(str(id))

	if values.is_empty():
		await _say(_empty_sub_message(kind))
		return

	for c in _sub_grid.get_children():
		_sub_grid.remove_child(c)
		c.free()
	_sub_buttons.clear()
	for i in labels.size():
		var btn := _make_menu_button(labels[i], Vector2(180, 52))
		var stem: String = icons[i]
		if not stem.is_empty():
			var ipath := ICONS_DIR + stem + ".png"
			if ResourceLoader.exists(ipath):
				btn.icon = load(ipath)
				btn.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
				btn.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
		btn.pressed.connect(_on_sub_pressed.bind(i))
		if kind == "moves":
			# Hovering a move also moves the keyboard selection and shows its
			# description, so mouse and keyboard stay in sync.
			btn.mouse_entered.connect(_set_selection.bind(i))
		_sub_grid.add_child(btn)
		_sub_buttons.append(btn)

	_sub_kind = kind
	_sub_values = values
	_menu_state = "sub"
	_show_menu(true)


func _empty_sub_message(kind: String) -> String:
	match kind:
		"moves":
			return "Your pal has no moves to use!"
		"balls":
			return "You have no balls to throw!"
		"party":
			return "No other pal is ready to go!"
		"bag":
			return "Your bag has nothing useful!"
	return "..."


# ---------------------------------------------------------------------------
# Input
# ---------------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if _over or _busy:
		return
	var k := event as InputEventKey
	if k == null or not k.pressed or k.echo:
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
			if _menu_state == "top":
				_confirm_top(_selection)
			else:
				_confirm_sub(_selection)
		KEY_X, KEY_Q, KEY_ESCAPE:
			if _menu_state == "top":
				if not is_trainer:
					_set_selection(_top_buttons.size() - 1)  # move selection to Run
			else:
				_back_to_top()


func _on_top_pressed(index: int) -> void:
	if _busy or _over or _menu_state != "top":
		return
	_confirm_top(index)


func _on_sub_pressed(index: int) -> void:
	if _busy or _over or _menu_state != "sub":
		return
	_confirm_sub(index)


func _confirm_top(index: int) -> void:
	if _busy or _over or _menu_state != "top" or index >= _top_buttons.size():
		return
	_busy = true
	if is_trainer:
		await _open_sub(["moves", "party", "bag"][index])
	else:
		if index == 4:
			await _do_run()
			return
		await _open_sub(["moves", "balls", "party", "bag"][index])
	if not _over:
		_busy = false


func _confirm_sub(index: int) -> void:
	if _busy or _over or _menu_state != "sub" or index >= _sub_values.size():
		return
	var value = _sub_values[index]
	_busy = true
	_show_menu(false)
	match _sub_kind:
		"moves":
			var mv: Dictionary = GameData.get_move(str(value))
			if int(player.get("pp", {}).get(str(value), 0)) <= 0:
				await _say("%s has no PP left for %s!" % [_name_of(player), mv.get("name", "???")])
			else:
				await _fight_round(mv)
		"balls":
			await _do_ball(str(value))
		"party":
			await _do_switch(int(value))
		"bag":
			await _do_bag(str(value))
	if not _over:
		_menu_state = "top"
		_sub_kind = ""
		_sub_values.clear()
		_sub_buttons.clear()
		for c in _sub_grid.get_children():
			_sub_grid.remove_child(c)
			c.free()
		_busy = false
		_show_menu(true)


# ---------------------------------------------------------------------------
# Top-level actions: run
# ---------------------------------------------------------------------------

func _do_run() -> void:
	_busy = true
	_show_menu(false)
	await _say("Got away safely!")
	_end("run")


# ---------------------------------------------------------------------------
# Submenu actions: catch / switch / bag
# ---------------------------------------------------------------------------

func _do_ball(item_id: String) -> void:
	var it: Dictionary = GameData.get_item(item_id)
	if it.is_empty() or not GameState.has_item(item_id):
		return
	var sp := GameData.get_species(_species_id_of(enemy))
	var e_max := maxi(int(enemy.get("max_hp", 1)), 1)
	var hp_frac := float(enemy.get("hp", 0)) / float(e_max)
	var ball := str(it.get("ball", "basic"))
	var bonus := float((CatchScript.BALLS as Dictionary).get(ball, 1.0))
	var chance := CatchScript.chance(hp_frac, float(sp.get("catch_rate", 0.2)), bonus)

	GameState.consume_item(item_id)
	await _say("You threw a %s!" % str(it.get("name", "ball")))
	await _catch_arc()

	if _rng.randf() < chance:
		await _say("Gotcha! %s was caught!" % _name_of(enemy))
		await _store_captured()
		_end("caught")
		return

	await _say("Oh no! %s broke free!" % _name_of(enemy))
	if not _over:
		await _do_action(false, _enemy_pick_move())


## Put the caught creature into the party (or the box, or release it).
func _store_captured() -> void:
	var c: Dictionary = enemy.duplicate(true)
	var name := _name_of(c)
	var sid := _species_id_of(c)
	if GameState.party.size() < GameState.MAX_PARTY:
		GameState.party.append(c)
		await _say("A %s joined your party!" % name)
	elif GameState.box.size() < GameState.BOX_SIZE:
		GameState.box.append(c)
		await _say("Your party is full, so a %s was sent to the box." % name)
	else:
		await _say("Your box is full, so you had to release %s!" % name)
	if not GameState.dex_caught.has(sid):
		GameState.dex_caught.append(sid)


## Swap party[0] with party[index]; the enemy gets a free attack.
func _do_switch(party_index: int) -> void:
	if party_index <= 0 or party_index >= GameState.party.size():
		return
	var incoming: Dictionary = GameState.party[party_index]
	if int(incoming.get("hp", 0)) <= 0:
		return
	var old: Dictionary = player
	GameState.party[0] = incoming
	GameState.party[party_index] = old
	player = GameState.party[0]
	old["atk_buff"] = 0  # stat stages are lost once the pal leaves
	old["def_buff"] = 0
	_swap_player_sprite()
	_refresh_header()
	_update_hp()
	await _say("Go, %s!" % _name_of(player))
	if not _over:
		await _do_action(false, _enemy_pick_move())


## Heal the active pal with a bag item; the enemy gets a free attack.
func _do_bag(item_id: String) -> void:
	var it: Dictionary = GameData.get_item(item_id)
	if it.is_empty() or str(it.get("kind", "")) != "heal" or not GameState.has_item(item_id):
		return
	var max_hp := maxi(int(player.get("max_hp", 1)), 1)
	var before := int(player.get("hp", 0))
	if str(it.get("heal_mode", "amount")) == "full":
		player["hp"] = max_hp
	else:
		player["hp"] = clampi(before + int(it.get("heal_amount", 0)), 1, max_hp)
	GameState.consume_item(item_id)
	_update_hp()
	await _say("%s recovered HP!" % _name_of(player))
	if not _over:
		await _do_action(false, _enemy_pick_move())


# ---------------------------------------------------------------------------
# Battle flow
# ---------------------------------------------------------------------------

func _fight_round(player_move: Dictionary) -> void:
	_enemy_changed = false  # this round starts with the current active
	_player_changed = false
	var enemy_move := _enemy_pick_move()
	var p_spe := int(player.get("stats", {}).get("spe", 5))
	var e_spe := int(enemy.get("stats", {}).get("spe", 5))
	if p_spe >= e_spe:
		await _do_action(true, player_move)
		if _over:
			return
		# A replacement sent out this round must not also act.
		if not _enemy_changed and int(enemy.get("hp", 0)) > 0:
			await _do_action(false, enemy_move)
	else:
		await _do_action(false, enemy_move)
		if _over:
			return
		# A replacement sent in this round must not also act.
		if not _player_changed:
			await _do_action(true, player_move)

	# --- End of turn: poison/burn drain, sleep counts down ---
	if not _over and not _player_changed:
		await _turn_end(player, true)
	# A replacement sent out this round must not drain/count down either.
	if not _over and not _enemy_changed:
		await _turn_end(enemy, false)


## End-of-turn status for one creature: poison/burn drain 1/8 of max HP,
## sleep counts down its remaining turns. A fatal drain runs the same
## faint flow as a damaging move.
func _turn_end(c: Dictionary, is_player: bool) -> void:
	var st := str(c.get("status", "none"))
	if st != "poison" and st != "burn" and st != "sleep":
		return
	if st == "poison" or st == "burn":
		c["hp"] = maxi(int(c.get("hp", 1)) - maxi(1, int(c.get("max_hp", 8)) / 8), 0)
		_update_hp()
		_flash(_player_sprite if is_player else _enemy_sprite)
		await _say("%s is hurt by its %s!" % [_name_of(c), "poison" if st == "poison" else "burn"])
	elif st == "sleep":
		var turns := int(c.get("status_turns", 1)) - 1
		if turns <= 0:
			c["status"] = "none"
			await _say("%s woke up!" % _name_of(c))
		else:
			c["status_turns"] = turns
			await _say("%s is fast asleep..." % _name_of(c))
	if (st == "poison" or st == "burn") and int(c.get("hp", 0)) <= 0:
		_faint(_player_sprite if is_player else _enemy_sprite)
		await _say("%s fainted!" % _name_of(c))
		if is_player:
			if not await _try_send_next_player():
				await _defeat()
		else:
			await _award_xp(c)
			if enemy_idx + 1 < enemy_team.size():
				await _send_next_enemy()
			else:
				await _victory()


func _enemy_pick_move() -> Dictionary:
	var move_ids: Array = enemy.get("moves", [])
	if move_ids.is_empty():
		return {}
	var pp: Dictionary = enemy.get("pp", {})
	var usable: Array = []
	for mid in move_ids:
		if int(pp.get(str(mid), 0)) > 0:
			usable.append(mid)
	if usable.is_empty():
		usable = move_ids  # out of PP: still acts, but nothing is consumed
	var mid: String = str(usable[_rng.randi() % usable.size()])
	return GameData.get_move(mid)


func _do_action(player_turn: bool, move: Dictionary) -> void:
	if move.is_empty():
		await _say("...")
		return
	var atk_c := player if player_turn else enemy
	var def_c := enemy if player_turn else player

	# --- Status gate: can this creature act at all this turn? ---
	var st := str(atk_c.get("status", "none"))
	if st == "sleep":
		await _say("%s is fast asleep..." % _name_of(atk_c))
		return
	if st == "freeze":
		if _rng.randf() < 0.2:
			atk_c["status"] = "none"
			await _say("%s thawed out!" % _name_of(atk_c))
		else:
			await _say("%s is frozen solid! It can't move!" % _name_of(atk_c))
			return
	if st == "paralyze" and _rng.randf() < 0.25:
		await _say("%s is fully paralyzed! It can't move!" % _name_of(atk_c))
		return

	var move_name := str(move.get("name", "???"))
	# Attribute the move to its owner; in trainer battles the enemy side is
	# credited to the trainer (era-style: "Rival's Pidgey used Gust!").
	var who := _name_of(atk_c)
	if not player_turn and is_trainer and trainer_name != "":
		who = "%s's %s" % [trainer_name, who]
	await _say("%s used %s!" % [who, move_name])
	# PP is spent the moment a move is used (even if it later misses).
	var cur_pp: Dictionary = atk_c.get("pp", {})
	var mid := str(move.get("id", ""))
	if cur_pp.has(mid) and int(cur_pp[mid]) > 0:
		cur_pp[mid] = int(cur_pp[mid]) - 1
		atk_c["pp"] = cur_pp

	# --- Status move (power is null/0) ---
	# `power` may be null (status moves) or a float. Note: GDScript's `or` is a
	# boolean operator, so `int(x or 0)` collapses any truthy x to int(true)=1 —
	# guard the null case explicitly instead of using the `or` idiom.
	var move_power := int(move.get("power", 0)) if move.get("power", 0) != null else 0
	if move_power <= 0:
		var effect := str(move.get("effect", ""))
		match effect:
			"def_up":
				def_c["def_buff"] = clampi(int(def_c.get("def_buff", 0)) + 1, -MAX_BUFF_STACKS, MAX_BUFF_STACKS)
				await _say("%s's guard rose!" % _name_of(atk_c))
			"atk_down":
				def_c["atk_buff"] = clampi(int(def_c.get("atk_buff", 0)) - 1, -MAX_BUFF_STACKS, MAX_BUFF_STACKS)
				await _say("%s's attack fell!" % _name_of(atk_c))
			"poison", "burn", "freeze", "paralyze", "sleep":
				if str(def_c.get("status", "none")) != "none":
					await _say("But it had no effect!")
				else:
					def_c["status"] = effect
					match effect:
						"poison":
							await _say("%s was poisoned!" % _name_of(def_c))
						"burn":
							await _say("%s was burned!" % _name_of(def_c))
						"freeze":
							await _say("%s was frozen solid!" % _name_of(def_c))
						"paralyze":
							await _say("%s was paralyzed!" % _name_of(def_c))
						"sleep":
							def_c["status_turns"] = 1 + _rng.randi() % 3
							await _say("%s fell asleep!" % _name_of(def_c))
			_:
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
	var atk_stat := _buffed_stat(int(atk_c.get("stats", {}).get(atk_key, 10)), int(atk_c.get("atk_buff", 0)))
	if physical and str(atk_c.get("status", "none")) == "burn":
		atk_stat = maxi(atk_stat / 2, 1)  # burn halves physical attack
	var def_stat := _buffed_stat(int(def_c.get("stats", {}).get(def_key, 10)), int(def_c.get("def_buff", 0)))

	if not DamageScript.roll_hit(int(move.get("accuracy", 100)), _rng):
		await _say("But it missed!")
		return

	var crit := _rng.randf() < 0.0625
	var res := DamageScript.calculate(
		int(atk_c.get("level", 1)),
		move_power,
		atk_stat,
		def_stat,
		stab,
		mult,
		_rng,
		crit
	)
	if crit:
		await _say("A critical hit!")
	if mult > 1.0:
		await _say("It's super effective!")
	elif mult > 0.0 and mult < 1.0:
		await _say("It's not very effective...")
	var dmg := int(res.get("damage", 0))
	if dmg > 0:
		def_c["hp"] = maxi(int(def_c.get("hp", 1)) - dmg, 0)
		_update_hp()
		_flash(_enemy_sprite if player_turn else _player_sprite)
	else:
		await _say("The attack had no effect!")

	if int(def_c.get("hp", 0)) <= 0:
		_faint(_enemy_sprite if player_turn else _player_sprite)
		await _say("%s fainted!" % _name_of(def_c))
		if player_turn:
			await _award_xp(def_c)
			if enemy_idx + 1 < enemy_team.size():
				await _send_next_enemy()
			else:
				await _victory()
		else:
			if not await _try_send_next_player():
				await _defeat()


## Grant the active creature XP for one fainted enemy, apply level-ups, and
## check for an evolution. Called once per enemy that faints (wild and
## trainer battles alike).
func _award_xp(foe: Dictionary) -> void:
	var esp := GameData.get_species(_species_id_of(foe))
	var gain := XpScript.gain(int(foe.get("level", 1)), int(esp.get("base_xp", 50)))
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
	_update_hp()
	await _say("%s gained %d XP!" % [_name_of(player), gain])
	if level > before:
		await _say("%s grew to level %d!" % [_name_of(player), level])

	# --- Evolution check ---
	var sp := GameData.get_species(_species_id_of(player))
	if not sp.is_empty() and EvolutionScript.should_evolve(player, sp):
		await _evolve()


## The trainer's active fainted but the team has more: send the next one
## out. Stat stages are reset (they never survive a switch) and the HP bar
## snaps to the new creature instead of tweening.
func _send_next_enemy() -> void:
	enemy_idx += 1
	enemy = enemy_team[enemy_idx]
	enemy["atk_buff"] = 0
	enemy["def_buff"] = 0
	_enemy_changed = true  # replacement: skip the rest of this round
	_swap_enemy_sprite()
	_refresh_header()
	_hp_ready = false
	_update_hp()
	await _say("Go, %s!" % _name_of(enemy))


## The player's active fainted but the party has more: send the next
## survivor in. Unlike the manual switch, the incoming pal neither acts nor
## drains the rest of this round (the enemy already moved this turn), and its
## stat stages are reset because they never survive a switch.
func _try_send_next_player() -> bool:
	var party: Array = GameState.party
	var old: Dictionary = player
	for i in range(1, party.size()):
		var incoming: Dictionary = party[i]
		if int(incoming.get("hp", 0)) <= 0:
			continue
		party[0] = incoming
		party[i] = old
		player = party[0]
		old["atk_buff"] = 0  # stat stages are lost once the pal leaves
		old["def_buff"] = 0
		_player_changed = true  # replacement: skip the rest of this round
		_swap_player_sprite()
		_refresh_header()
		_hp_ready = false  # snap the bar to the fresh pal instead of tweening
		_update_hp()
		await _say("Go, %s!" % _name_of(player))
		return true
	return false


## Battle won: grant the gold reward (summed over the whole enemy team in
## trainer battles) and close the battle. XP was already granted per faint.
func _victory() -> void:
	var reward := 0
	for foe in enemy_team:
		reward += WIN_GOLD_BASE + int(foe.get("level", 1)) * WIN_GOLD_PER_LEVEL
	GameState.add_gold(reward)
	_refresh_header()
	await _say("You earned %d gold!" % reward)
	_end("win")


func _defeat() -> void:
	await _say("All of your pals fainted...")
	_end("lose")


## Evolve `player` into its target species: swap the species id, adopt the
## target's learnset, rebuild stats from the target's base stats (full heal).
func _evolve() -> void:
	var sp := GameData.get_species(_species_id_of(player))
	var target_id := EvolutionScript.target_of(sp)
	var tsp := GameData.get_species(target_id)
	if tsp.is_empty():
		return
	var old_name := _name_of(player)
	await _say("Wait... %s is acting strange!" % old_name)
	await _sparkle()
	player["species_id"] = target_id
	player["moves"] = (tsp.get("learnset", []) as Array).duplicate()
	# Adopt the target's learnset with fresh PP from the move table.
	var new_pp: Dictionary = {}
	for mid in player["moves"]:
		new_pp[str(mid)] = int(GameData.get_move(str(mid)).get("pp", 0))
	player["pp"] = new_pp
	_rebuild_stats(player)
	player["hp"] = int(player.get("max_hp", 1))
	_swap_player_sprite()
	_refresh_header()
	_update_hp()
	await _say("...! %s evolved into %s!" % [old_name, _name_of(player)])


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
# VFX
# ---------------------------------------------------------------------------

## Quick white flash on the sprite that just took damage.
func _flash(sprite: Sprite2D) -> void:
	if sprite == null or not is_instance_valid(sprite):
		return
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()
	sprite.modulate = Color(2.6, 2.6, 3.0)
	_flash_tween = create_tween()
	_flash_tween.tween_property(sprite, "modulate", Color.WHITE, 0.25)


## Faint: sink and fade the sprite.
func _faint(sprite: Sprite2D) -> void:
	if sprite == null or not is_instance_valid(sprite):
		return
	if _faint_tween != null and _faint_tween.is_valid():
		_faint_tween.kill()
	_faint_tween = create_tween()
	_faint_tween.tween_property(sprite, "position:y", sprite.position.y + 40.0, 0.35).set_trans(Tween.TRANS_QUAD)
	_faint_tween.parallel().tween_property(sprite, "modulate:a", 0.0, 0.35)


## The ball wobble while the capture roll resolves.
func _catch_arc() -> void:
	if _enemy_sprite == null or not is_instance_valid(_enemy_sprite):
		await get_tree().create_timer(0.6).timeout
		return
	var t := create_tween()
	_enemy_sprite.scale = Vector2(1.15, 1.15)
	t.tween_property(_enemy_sprite, "scale", Vector2(0.55, 0.7), 0.18).set_trans(Tween.TRANS_BACK)
	t.tween_property(_enemy_sprite, "scale", Vector2.ONE, 0.22)
	t.tween_property(_enemy_sprite, "scale", Vector2(0.9, 1.08), 0.12)
	t.tween_property(_enemy_sprite, "scale", Vector2.ONE, 0.18)
	await t.finished


## Evolution sparkle: pulse + golden shimmer on the player sprite.
func _sparkle() -> void:
	if _player_sprite == null or not is_instance_valid(_player_sprite):
		await get_tree().create_timer(0.8).timeout
		return
	var t := create_tween()
	t.tween_property(_player_sprite, "scale", Vector2(1.3, 1.3), 0.25)
	t.tween_property(_player_sprite, "modulate", Color(1.0, 0.95, 0.4), 0.25)
	t.tween_property(_player_sprite, "scale", Vector2.ONE, 0.3)
	t.tween_property(_player_sprite, "modulate", Color.WHITE, 0.3)
	await t.finished


# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

## Apply a stat stage to a base stat: positive stages multiply by
## BUFF_MULT^|stacks|, negative stages divide. Result floored to at least 1.
static func _buffed_stat(base: int, stacks: int) -> int:
	if stacks == 0:
		return maxi(base, 1)
	var f: float = pow(BUFF_MULT, absi(stacks))
	var v: float = float(base) * f if stacks > 0 else float(base) / f
	return maxi(int(round(v)), 1)


func _refresh_header() -> void:
	_player_name.text = "%s  Lv.%d" % [_name_of(player), int(player.get("level", 1))]
	if is_trainer:
		_enemy_name.text = "%s  Lv.%d" % [_name_of(enemy), int(enemy.get("level", 1))]
	else:
		_enemy_name.text = "Wild %s  Lv.%d" % [_name_of(enemy), int(enemy.get("level", 1))]
	if _gold_label != null:
		_gold_label.text = "Gold  %d" % int(GameState.gold)


func _update_hp() -> void:
	if _player_hp_fill == null:
		return
	var p_max := maxi(int(player.get("max_hp", 1)), 1)
	var p_hp := clampi(int(player.get("hp", 0)), 0, p_max)
	var e_max := maxi(int(enemy.get("max_hp", 1)), 1)
	var e_hp := clampi(int(enemy.get("hp", 0)), 0, e_max)
	_player_hp_text.text = "HP  %d / %d" % [p_hp, p_max]
	if not _hp_ready:
		_player_hp_fill.size.x = _player_bar_max * float(p_hp) / float(p_max)
		_player_xp_fill.size.x = _player_bar_max * _xp_fraction()
		_enemy_hp_fill.size.x = _enemy_bar_max * float(e_hp) / float(e_max)
		_hp_ready = true
		return
	_tween_bar(_player_hp_fill, _player_bar_max * float(p_hp) / float(p_max))
	_tween_bar(_player_xp_fill, _player_bar_max * _xp_fraction())
	_tween_bar(_enemy_hp_fill, _enemy_bar_max * float(e_hp) / float(e_max))


## Progress of the player creature toward its next level (0.0–1.0).
func _xp_fraction() -> float:
	var level := maxi(int(player.get("level", 1)), 1)
	if level >= MAX_LEVEL:
		return 1.0
	var need := XpScript.xp_to_reach(level + 1) - XpScript.xp_to_reach(level)
	if need <= 0:
		return 0.0
	return clampf(float(int(player.get("xp", 0))) / float(need), 0.0, 1.0)


## Animate a bar's width toward `target_w`.
func _tween_bar(fill: ColorRect, target_w: float) -> void:
	if fill.has_meta("tween"):
		var old = fill.get_meta("tween")
		if old is Tween and (old as Tween).is_valid():
			(old as Tween).kill()
	var t := create_tween()
	fill.set_meta("tween", t)
	t.tween_property(fill, "size:x", target_w, 0.35).set_trans(Tween.TRANS_CUBIC)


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
