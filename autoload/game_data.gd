## GameData — loads and validates the static game data (types, moves, species).
##
## Autoload singleton. Note: no `class_name` here — Godot 4 forbids a global
## class name that hides an autoload singleton (same name).
##
## Also usable headless / in tests via the static `load_all()` entry point,
## which returns a validated bundle dictionary WITHOUT requiring a scene tree.
extends Node

const DATA_DIR := "res://data/"
const TYPES_PATH := DATA_DIR + "types.json"
const MOVES_PATH := DATA_DIR + "moves.json"
const SPECIES_PATH := DATA_DIR + "species.json"

const VALID_MULTIPLIERS := [0.0, 0.5, 1.0, 2.0]

var type_ids: Array[String] = []
var type_chart: Dictionary = {}
var species: Dictionary = {}
var moves: Dictionary = {}


func _ready() -> void:
	var bundle := load_all()
	_apply(bundle)
	if bundle["ok"]:
		print_verbose(
			"GameData: loaded %d types, %d moves, %d species" % [
				type_ids.size(), move_count, species_count
			]
		)
	else:
		# Validation failed; load_all() already pushed errors and quit.
		# Kept explicit for clarity.
		pass


## Returns a bundle dictionary:
## {
##   "ok": bool,
##   "type_ids": Array[String],
##   "type_chart": Dictionary,   # {attacker: {defender: float}}
##   "moves": Dictionary,        # id -> move dict
##   "species": Dictionary,      # id -> species dict
## }
## Static so tests can run without a scene tree. On validation failure this
## pushes `push_error` for each problem and (if a scene tree exists) quits with
## exit code 1; it still returns the bundle with "ok" = false.
static func load_all() -> Dictionary:
	var errors: PackedStringArray = []
	var type_ids_local: Array[String] = []
	var chart: Dictionary = {}
	var moves_local: Dictionary = {}
	var species_local: Dictionary = {}

	# --- types.json ---
	var types_data := _read_json(TYPES_PATH, errors)
	if types_data:
		var ids: Array = types_data.get("types", [])
		for t in ids:
			type_ids_local.append(str(t))
		chart = types_data.get("chart", {})
		# 8x8 completeness + legal values.
		if type_ids_local.size() != 8:
			errors.append("types.json: expected 8 types, got %d" % type_ids_local.size())
		for atk in type_ids_local:
			if not chart.has(atk):
				errors.append("types.json: chart missing attacker row '%s'" % atk)
				continue
			var row: Dictionary = chart[atk]
			for dfd in type_ids_local:
				if not row.has(dfd):
					errors.append("types.json: chart missing entry '%s -> %s'" % [atk, dfd])
					continue
				var v: float = float(row[dfd])
				if not VALID_MULTIPLIERS.has(v):
					errors.append(
						"types.json: chart entry '%s -> %s' = %s not in {0, 0.5, 1, 2}"
						% [atk, dfd, v]
					)

	# --- moves.json ---
	var moves_data := _read_json(MOVES_PATH, errors)
	if moves_data:
		for m in moves_data.get("moves", []):
			var mid: String = str(m.get("id", ""))
			if mid.is_empty():
				errors.append("moves.json: move entry missing 'id'")
				continue
			moves_local[mid] = m
			var mtype: String = str(m.get("type", ""))
			if not type_ids_local.is_empty() and not type_ids_local.has(mtype):
				errors.append("moves.json: move '%s' has unknown type '%s'" % [mid, mtype])
			var pp: int = int(m.get("pp", 0))
			if pp <= 0:
				errors.append("moves.json: move '%s' has pp %d (must be > 0)" % [mid, pp])

	# --- species.json ---
	var species_data := _read_json(SPECIES_PATH, errors)
	if species_data:
		for s in species_data.get("species", []):
			var sid: String = str(s.get("id", ""))
			if sid.is_empty():
				errors.append("species.json: species entry missing 'id'")
				continue
			species_local[sid] = s
			for st in s.get("types", []):
				var stype := str(st)
				if not type_ids_local.is_empty() and not type_ids_local.has(stype):
					errors.append("species.json: '%s' has unknown type '%s'" % [sid, stype])
			for mv in s.get("learnset", []):
				var mvid := str(mv)
				if not moves_local.has(mvid):
					errors.append("species.json: '%s' learnset references unknown move '%s'" % [sid, mvid])

	for e in errors:
		push_error("GameData validation: " + e)

	var bundle := {
		"ok": errors.is_empty(),
		"type_ids": type_ids_local,
		"type_chart": chart,
		"moves": moves_local,
		"species": species_local,
	}

	if not errors.is_empty() and Engine.is_editor_hint() == false:
		# Quit only when running the actual game/tests with a live tree.
		var tree := Engine.get_main_loop()
		if tree is SceneTree:
			(tree as SceneTree).quit(1)
	return bundle


func _apply(bundle: Dictionary) -> void:
	type_ids = bundle["type_ids"]
	type_chart = bundle["type_chart"]
	moves = bundle["moves"]
	species = bundle["species"]


func get_species(id: String) -> Dictionary:
	return species.get(id, {})


func get_move(id: String) -> Dictionary:
	return moves.get(id, {})


var species_count: int = 0:
	set(_v):
		species_count = _v
	get:
		return species.size()


var move_count: int = 0:
	set(_v):
		move_count = _v
	get:
		return moves.size()


static func _read_json(path: String, errors: PackedStringArray) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		errors.append("cannot open %s (err %d)" % [path, FileAccess.get_open_error()])
		return {}
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		errors.append("%s is not a JSON object" % path)
		return {}
	return parsed
