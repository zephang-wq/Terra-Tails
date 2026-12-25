## SaveManager — save/load the GameState snapshot to user://save.json.
##
## Save file shape:
##   {
##     "version": 4,
##     "state": {
##       "party": [...], "box": [...], "bag": {...}, "gold": int,
##       "flags": {...},
##       "dex_seen": [...], "dex_caught": [...],
##       "player": { "zone": String, "tile": [x, y] }
##     }
##   }
## Versions older than SAVE_VERSION pass through `migrate()` version-by-version.
extends Node

const SAVE_VERSION := 5
const SAVE_PATH := "user://save.json"


func _ready() -> void:
	# Autoload order: GameState exists by the time we are added, so it is
	# safe to auto-load a previous save here (GameState itself must not
	# reference SaveManager).
	if has_save():
		load_game()


## Whether a save file exists on disk.
func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


## Snapshot GameState into a versioned dict and write it (pretty-printed).
## Returns true on success.
func save_game() -> bool:
	var snapshot := {
		"party": GameState.party,
		"box": GameState.box,
		"bag": GameState.bag,
		"gold": GameState.gold,
		"flags": GameState.flags,
		"dex_seen": GameState.dex_seen,
		"dex_caught": GameState.dex_caught,
		"badges": GameState.badges,
		"player": {
			"zone": GameState.player_zone,
			"tile": [GameState.player_tile.x, GameState.player_tile.y],
		},
	}
	var doc := {
		"version": SAVE_VERSION,
		"state": snapshot,
	}
	var json := JSON.stringify(doc, "  ")
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		push_error("SaveManager.save_game: cannot open %s (err %d)" % [SAVE_PATH, FileAccess.get_open_error()])
		return false
	f.store_string(json)
	f.close()
	return true


## Load the save, run it through migrations, and restore GameState.
## Returns true on success, false if missing/invalid.
func load_game() -> bool:
	if not has_save():
		return false
	var text := FileAccess.get_file_as_string(SAVE_PATH)
	var parsed = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY or not (parsed as Dictionary).has("version"):
		push_error("SaveManager.load_game: save file is not a valid save document")
		return false
	var doc: Dictionary = migrate(parsed)
	var state: Dictionary = doc.get("state", {})
	GameState.party = state.get("party", [])
	GameState.box = state.get("box", [])
	GameState.bag = state.get("bag", {})
	GameState.gold = int(state.get("gold", 0))
	GameState.flags = state.get("flags", {})
	# JSON.parse_string yields untyped arrays; GameState.dex_* are typed
	# Array[String], so rebuild them element-by-element (Godot 4.8 rejects
	# a plain Array assignment into a typed-array property).
	GameState.dex_seen = _str_array(state.get("dex_seen", []))
	GameState.dex_caught = _str_array(state.get("dex_caught", []))
	GameState.badges = _str_array(state.get("badges", []))
	var player: Dictionary = state.get("player", {})
	if player is Dictionary and player.has("zone") and player.has("tile"):
		GameState.player_zone = str(player["zone"])
		var t: Array = player["tile"]
		if t.size() == 2:
			GameState.player_tile = Vector2i(int(t[0]), int(t[1]))
	return true


## Migrate a save document to the current version.
##
## Runs version steps in order; add a new `_migrate_N_to_N+1` for each
## future SAVE_VERSION bump.
func migrate(data: Dictionary) -> Dictionary:
	var v := int(data.get("version", 0))
	while v < SAVE_VERSION:
		if v == 1:
			data = _migrate_1_to_2(data)
		elif v == 2:
			data = _migrate_2_to_3(data)
		elif v == 3:
			data = _migrate_3_to_4(data)
		elif v == 4:
			data = _migrate_4_to_5(data)
		v += 1
		data["version"] = v
	if int(data.get("version", 0)) > SAVE_VERSION:
		push_warning(
			"SaveManager.migrate: save version %d is newer than supported %d; loading as-is"
			% [int(data.get("version", 0)), SAVE_VERSION]
		)
	return data


## Rebuild a JSON array value as a typed Array[String].
func _str_array(v: Variant) -> Array[String]:
	var out: Array[String] = []
	if typeof(v) == TYPE_ARRAY:
		for item in (v as Array):
			out.append(str(item))
	return out


## v1 -> v2: add the player position (v1 had no overworld).
func _migrate_1_to_2(data: Dictionary) -> Dictionary:
	var state: Dictionary = data.get("state", {})
	if not state.has("player"):
		state["player"] = {"zone": "portmery", "tile": [16, 12]}
	data["state"] = state
	return data


## v2 -> v3: add the gold economy (v2 predates gold).
func _migrate_2_to_3(data: Dictionary) -> Dictionary:
	var state: Dictionary = data.get("state", {})
	if not state.has("gold"):
		state["gold"] = 0
	data["state"] = state
	return data


## v3 -> v4: add the battle-v4 creature fields (pp / status / atk_buff / def_buff).
## v3 saves carried only stats + hp + moves, so every creature in the party and
## the box gains a full-PP map (max PP from the static move table), a cleared
## status, and zeroed battle-stage buffs. Idempotent: existing fields are kept.
func _migrate_3_to_4(data: Dictionary) -> Dictionary:
	var state: Dictionary = data.get("state", {})
	# Static, file-backed read: works headless / in tests without requiring the
	# GameData autoload instance to be in the scene tree.
	var moves_map: Dictionary = (GameData.load_all() as Dictionary).get("moves", {})
	for key in ["party", "box"]:
		var arr: Array = state.get(key, [])
		for i in arr.size():
			if not (arr[i] is Dictionary):
				continue
			var c: Dictionary = arr[i]
			var learnset: Array = c.get("moves", [])
			var pp: Dictionary = {}
			for mv in learnset:
				var mid := str(mv)
				var m: Dictionary = moves_map.get(mid, {})
				pp[mid] = maxi(int((m as Dictionary).get("pp", 1)), 1)
			c["pp"] = pp
			if not c.has("status"):
				c["status"] = "none"
			if not c.has("atk_buff"):
				c["atk_buff"] = 0
			if not c.has("def_buff"):
				c["def_buff"] = 0
	data["state"] = state
	return data


## v4 -> v5: add the badge list (v4 predates gym-badge progression).
## New saves start with no badges, matching a fresh GameState. Idempotent.
func _migrate_4_to_5(data: Dictionary) -> Dictionary:
	var state: Dictionary = data.get("state", {})
	if not state.has("badges"):
		state["badges"] = []
	data["state"] = state
	return data
