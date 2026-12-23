## SaveManager — save/load the GameState snapshot to user://save.json.
##
## Save file shape:
##   {
##     "version": 1,
##     "state": { ...snapshot of GameState... }
##   }
## Unknown versions pass through `migrate()` version-by-version; the stub
## currently copies unknown data through unchanged (documented M1 pattern).
extends Node

const SAVE_VERSION := 1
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
		"flags": GameState.flags,
		"dex_seen": GameState.dex_seen,
		"dex_caught": GameState.dex_caught,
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
	GameState.flags = state.get("flags", {})
	GameState.dex_seen = state.get("dex_seen", [])
	GameState.dex_caught = state.get("dex_caught", [])
	return true


## Migrate a save document to the current version.
##
## Pattern (M1): for `v = version .. SAVE_VERSION - 1`, run `migrate_vN_to_vN+1`.
## The stub below is the extension point; for M0 it copies unknown versions
## through unchanged and stamps them with SAVE_VERSION.
func migrate(data: Dictionary) -> Dictionary:
	var v := int(data.get("version", 0))
	if v < SAVE_VERSION:
		# Stub: future versions hook in here, e.g.
		#   if v == 1: data = _migrate_1_to_2(data)
		data["version"] = SAVE_VERSION
	elif v > SAVE_VERSION:
		push_warning(
			"SaveManager.migrate: save version %d is newer than supported %d; loading as-is"
			% [v, SAVE_VERSION]
		)
	return data
