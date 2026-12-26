## Main — M1 overworld orchestrator.
##
## Owns: the current Zone, the Player, the DialogueBox, battle spawning,
## the HUD, and the save-on-zone-change / save-on-battle-end rules.
## Everything is built in code (see zone.gd / player.gd / dialogue_box.gd /
## battle_layer.gd); the scene is a bare Node + this script.
extends Node

const ZONES_DIR := "res://data/zones/"
const HOME_ZONE := "portmery"
const HOME_TILE := Vector2i(16, 12)

# Display names for badge ids (ids are the awarding gym's zone id).
const BADGE_NAMES := {
	"crestgate_quarry": "Crestgate Badge",
	"brinemouth_docks": "Brinemouth Badge",
	"gridhall": "Gridhall Badge",
	"saltgrass_hollow": "Saltgrass Badge",
	"verdmere_grove": "Verdmere Badge",
	"brawlgate_den": "Brawlgate Badge",
	"lucid_spire": "Lucid Badge",
	"wyrmkeep_peak": "Wyrmkeep Badge",
	"tidewright_sanctum": "Tidewright Sigil",
}

var _zone: Zone
var _player: Player
var _dialogue: DialogueBox
var _shop: Shop
var _battle: BattleLayer
var _transition = null  # W0 zone-swap fade (Transition), created lazily
var _zone_label: Label
var _rng := RandomNumberGenerator.new()
var _busy := false  # dialogue or battle in progress
var _pending_badge := ""  # badge id to award if the current trainer battle is won
var _pending_trainer := ""  # trainer name for the badge-award dialogue


func _ready() -> void:
	_rng.randomize()
	_build_hud()

	_dialogue = DialogueBox.new()
	add_child(_dialogue)
	_dialogue.closed.connect(_on_dialogue_closed)

	_shop = Shop.new()
	add_child(_shop)
	_shop.closed.connect(_on_shop_closed)

	# Starter + starting economy: granted once, when the party starts empty.
	if GameState.party.is_empty():
		GameState.add_to_party(GameState.make_creature("cinderpup", 5))
		if not GameState.dex_caught.has("cinderpup"):
			GameState.dex_caught.append("cinderpup")
		GameState.add_gold(GameState.STARTING_GOLD)
		for id in GameState.STARTING_BAG:
			GameState.add_item(id, int(GameState.STARTING_BAG[id]))

	var needs_welcome := not GameState.flags.has("seen_welcome")
	_enter_zone(GameState.player_zone, GameState.player_tile)

	if needs_welcome:
		GameState.flags["seen_welcome"] = true
		SaveManager.save_game()
		_show_dialogue("Mara", [
			"Welcome to Portmery, traveler! I heard the harbor crew just gave you a Cinderpup.",
			"The Seawall Route runs past the pier. Wild pals hide in the tall grass out there.",
			"Face a pal or a person and press E to talk. Hold Shift to run.",
		])


# ---------------------------------------------------------------------------
# Zones
# ---------------------------------------------------------------------------

func _enter_zone(zone_id: String, tile: Vector2i) -> void:
	if _zone != null:
		_zone.free()
		_zone = null

	var data := _load_zone(zone_id)
	if data.is_empty():
		push_warning("Main: zone '%s' failed to load; falling back to %s" % [zone_id, HOME_ZONE])
		zone_id = HOME_ZONE
		data = _load_zone(zone_id)
		tile = HOME_TILE

	_zone = Zone.new()
	_zone.setup(zone_id, data)
	add_child(_zone)  # _ready builds the tilemap and positions the NPCs

	if _player == null:
		_player = Player.new()
		_player.stepped.connect(_on_player_stepped)
		add_child(_player)
	elif _player.get_parent() == self:
		# Player already has Main as its parent from a previous zone. Re-adding it
		# would raise an "already has a parent" error and silently no-op, so re-order
		# it to the end of Main's children instead to keep it drawn above the zone.
		move_child(_player, get_child_count() - 1)
	_player.setup(_zone)
	_player.set_tile(tile)
	_player.enabled = not _busy
	# Clamp the overworld camera to this zone so the whole map stays in
	# frame and fills the viewport (zoom already set on the player's camera).
	_player.camera.limit_left = 0
	_player.camera.limit_top = 0
	_player.camera.limit_right = int(_zone.width * _zone.tile_size)
	_player.camera.limit_bottom = int(_zone.height * _zone.tile_size)

	Encounters.set_zone(zone_id)
	GameState.player_zone = zone_id
	GameState.player_tile = tile
	_zone_label.text = str(_zone.zone_name)
	SaveManager.save_game()


func _load_zone(zone_id: String) -> Dictionary:
	var path := ZONES_DIR + zone_id + ".json"
	if not ResourceLoader.exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}
	return parsed


## W0 zone swap with a fade (see transition.gd). Every failure mode — missing
## helper, script error, fade that never completes — still ends in a direct
## swap, so the player can never be stuck on a black screen or the old zone.
func _swap_zone(dest: String, dest_tile: Vector2i) -> void:
	_busy = true
	if _player != null:
		_player.enabled = false
	var done := [false]
	var do_swap := func():
		if done[0]:
			return
		done[0] = true
		_enter_zone(dest, dest_tile)
	var t := _transition_node()
	if t == null or not t.has_method("start"):
		push_warning("Main: transition unavailable; swapping directly")
		do_swap.call()
		_restore_swap()
		return
	t.start(do_swap)
	# Safety net: if the fade never finishes (tween killed, headless,
	# error), force the swap so the screen is never held black.
	await get_tree().create_timer(2.0).timeout
	if not done[0]:
		push_warning("Main: transition did not finish; forcing zone swap")
		do_swap.call()
	_restore_swap()


func _restore_swap() -> void:
	_busy = false
	if _player != null:
		_player.enabled = true


## Lazily create the transition layer (kept on Main so it survives swaps).
func _transition_node() -> Node:
	if _transition != null and is_instance_valid(_transition):
		return _transition
	var t := Transition.new()
	add_child(t)
	_transition = t
	return t


## The current zone's optional battle backdrop path ("" when it has none).
func _zone_backdrop() -> String:
	if _zone != null:
		return str(_zone.backdrop_path)
	return ""


# ---------------------------------------------------------------------------
# Player stepping: portal -> encounter (NPCs are face + press, not step-on)
# ---------------------------------------------------------------------------

func _on_player_stepped(t: Vector2i) -> void:
	if _busy or _zone == null:
		return

	# 1) Portal.
	var portal := _zone.portal_at(t.x, t.y)
	if not portal.is_empty():
		var dest := str(portal.get("dest_zone", ""))
		# Badge gate: the forward portal is shut until every required badge
		# is held. Backtrack portals carry no "requires" and stay open.
		var requires: Array = portal.get("requires", [])
		var missing := _missing_badges(requires)
		if not missing.is_empty():
			_show_dialogue("???", _gate_lines(missing))
			return
		var dest_raw: Array = portal.get("dest_tile", [HOME_TILE.x, HOME_TILE.y])
		var dest_tile := Vector2i(
			int(dest_raw[0]) if dest_raw.size() > 0 else HOME_TILE.x,
			int(dest_raw[1]) if dest_raw.size() > 1 else HOME_TILE.y
		)
		if not dest.is_empty():
			_swap_zone(dest, dest_tile)
		return

	# 2) Wild encounter (tall grass only). NPCs are no longer stepped on:
	# you face them and press — see _unhandled_input / _interact_npc.
	if _zone.is_encounter_tile(t.x, t.y) and Encounters.on_step():
		var entry := Encounters.roll_encounter(GameState.player_zone, _rng)
		if not entry.is_empty():
			_start_battle(str(entry.get("species_id", "")), int(entry.get("level", 3)))


# ---------------------------------------------------------------------------
# Interact (face + press)
# ---------------------------------------------------------------------------

## FireRed-style interaction: stand next to an NPC, face them, press a key.
## Portals and wild encounters remain step-on.
const INTERACT_KEYS := [KEY_E, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_Z]


func _unhandled_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k == null or not k.pressed or k.echo:
		return
	if k.keycode not in INTERACT_KEYS:
		return
	# While dialogue, shop or battle is up, that system owns the key. The
	# guard also covers the dispatch order where this handler runs before
	# the panel has finished closing (the panels additionally call
	# set_input_as_handled(), so the event never reaches this code path
	# from their side).
	if _busy or _dialogue.is_open() or _shop.is_open():
		return
	if _zone == null or _player == null:
		return
	var target := _player.tile() + _player.facing
	for npc in _zone.npcs:
		if npc.tile == target:
			_interact_npc(npc)
			return


## Dispatch to the NPC currently faced: talk, shop or battle — the same
## logic the old step-on flow used.
func _interact_npc(npc: Npc) -> void:
	if npc.action == "shop":
		_open_shop(npc.speaker)
	elif npc.action == "battle" and not npc.battle.get("team", []).is_empty():
		var badge_id := str(npc.battle.get("badge", ""))
		if badge_id != "" and GameState.has_badge(badge_id):
			# Defeated leader: no re-fight, only a parting line.
			_show_dialogue(
				str(npc.speaker),
				["%s: You wear the %s well. The road ahead is yours now." % [
					str(npc.battle.get("name", str(npc.speaker))),
					str(BADGE_NAMES.get(badge_id, badge_id)),
				]]
			)
		else:
			_start_trainer_battle(
				str(npc.battle.get("name", npc.speaker)),
				npc.battle.get("team", []),
				badge_id
			)
	else:
		_show_dialogue(npc.speaker, npc.lines)


# ---------------------------------------------------------------------------
# Badge gating helpers
# ---------------------------------------------------------------------------

## Return the badge ids in `requires` that the player has not yet earned.
func _missing_badges(requires: Array) -> Array:
	var out: Array = []
	for id in requires:
		var bid := str(id)
		if not GameState.has_badge(bid):
			out.append(bid)
	return out


## Build a short, in-world line describing which badge(s) block a portal.
func _gate_lines(missing: Array) -> Array[String]:
	var names: Array[String] = []
	for id in missing:
		names.append(str(BADGE_NAMES.get(str(id), str(id))))
	var joined := names[0]
	if names.size() > 1:
		joined = ",".join(names.slice(0, -2)) + " and " + names[-1]
	return ["The way ahead is held shut. You need the %s to pass." % joined]


## Lines a leader speaks when handing over the badge after a win.
func _badge_award_lines(trainer: String, badge_id: String) -> Array[String]:
	var name := str(BADGE_NAMES.get(badge_id, badge_id))
	var speaker := trainer if trainer != "" else "???"
	return [
		"%s: Well fought. Take this — the %s is yours." % [speaker, name],
		"The path ahead lies open now.",
	]


# ---------------------------------------------------------------------------
# Dialogue
# ---------------------------------------------------------------------------

func _show_dialogue(speaker: String, lines: Array[String]) -> void:
	_busy = true
	if _player != null:
		_player.enabled = false
	_dialogue.begin(speaker, lines)


func _on_dialogue_closed() -> void:
	_busy = false
	if _player != null:
		_player.enabled = true


# ---------------------------------------------------------------------------
# Shop
# ---------------------------------------------------------------------------

func _open_shop(speaker: String) -> void:
	_busy = true
	if _player != null:
		_player.enabled = false
	_shop.begin(speaker)


func _on_shop_closed() -> void:
	_busy = false
	if _player != null:
		_player.enabled = true
	SaveManager.save_game()


# ---------------------------------------------------------------------------
# Battle
# ---------------------------------------------------------------------------

func _start_battle(species_id: String, level: int) -> void:
	if GameState.party.is_empty() or species_id.is_empty():
		return
	_busy = true
	_player.enabled = false
	_battle = BattleLayer.new()
	_battle.backdrop_path = _zone_backdrop()
	_battle.start(GameState.party[0], species_id, level)
	_battle.battle_ended.connect(_on_battle_ended)
	add_child(_battle)


## Trainer battle: the enemy team is [[species_id, level], ...] from the
## zone's NPC data; creatures are minted at battle start (never persisted).
## `badge_id` (optional) is the gym badge awarded on victory.
func _start_trainer_battle(trainer_name: String, team: Array, badge_id: String = "") -> void:
	_pending_badge = badge_id
	_pending_trainer = trainer_name
	if GameState.party.is_empty():
		return
	var creatures: Array = []
	for entry in team:
		var pair: Array = entry if entry is Array else []
		var species_id := str(pair[0]) if pair.size() > 0 else ""
		var level := int(pair[1]) if pair.size() > 1 else 3
		if not species_id.is_empty() and not GameData.get_species(species_id).is_empty():
			creatures.append(GameState.make_creature(species_id, level))
	if creatures.is_empty():
		return
	_busy = true
	_player.enabled = false
	_battle = BattleLayer.new()
	_battle.backdrop_path = _zone_backdrop()
	_battle.start_trainer(GameState.party[0], creatures, trainer_name)
	_battle.battle_ended.connect(_on_battle_ended)
	add_child(_battle)


func _on_battle_ended(result: String) -> void:
	if _battle != null:
		_battle.queue_free()
		_battle = null
	_busy = false
	# Snapshot the pending badge, then clear it so a stale id can never leak
	# into a later battle (e.g. a wild win after a trainer loss).
	var earned_badge := _pending_badge
	var badge_trainer := _pending_trainer
	_pending_badge = ""
	_pending_trainer = ""
	match result:
		"lose":
			GameState.heal_party()
			_enter_zone(HOME_ZONE, HOME_TILE)
			_show_dialogue("Mara", ["You made it back in one piece. Take it easy for a bit."])
		"win":
			# XP was applied in the battle; save below.
			if not earned_badge.is_empty():
				GameState.add_badge(earned_badge)
				_show_dialogue(badge_trainer, _badge_award_lines(badge_trainer, earned_badge))
		"caught":
			# The capture was stored (party or box) during the battle; save below.
			pass
		"run":
			pass
	SaveManager.save_game()


# ---------------------------------------------------------------------------
# HUD
# ---------------------------------------------------------------------------

func _build_hud() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(root)

	_zone_label = Label.new()
	_zone_label.position = Vector2(24, 14)
	_zone_label.add_theme_font_size_override("font_size", 30)
	_zone_label.add_theme_color_override("font_color", Color.WHITE)
	# Ink outline (same #14161F the title screen and fades use) so the map name
	# reads against any sky/water/terrain behind it — see title.gd.
	_zone_label.add_theme_color_override("font_outline_color", Color("#14161F"))
	_zone_label.add_theme_constant_override("outline_size", 6)
	root.add_child(_zone_label)

	var hint := Label.new()
	hint.position = Vector2(24, 48)
	hint.text = "WASD/Arrows: move    Shift: run    Face a person or pal, press E to talk"
	hint.add_theme_font_size_override("font_size", 15)
	hint.add_theme_color_override("font_color", Color(0.75, 0.8, 0.9, 0.9))
	root.add_child(hint)
