## merge_species.gd — one-shot roster merger (M-3 scale-out).
##
## Reads the existing data/species.json (preserved verbatim) plus any number of
## additional "batch" spec files (each { "species": [ ... ] }), concatenates the
## species arrays, writes the combined roster back to data/species.json, and runs
## a light self-check (unique ids, valid types, valid learnset moves, stat range,
## catch-rate range, evolve targets exist within the combined set).
##
## Run with:
##   godot --headless --path <project> --script tools/merge_species.gd -- \
##       "<spec_a.json>" "<spec_b.json>" ...
##
## The base species.json is always merged first (existing 48 preserved), so the
## batch files only ever ADD species; they must not re-declare an existing id.
extends SceneTree


const BASE_SPECIES := "res://data/species.json"
const TYPES_PATH := "res://data/types.json"
const MOVES_PATH := "res://data/moves.json"


func _initialize() -> void:
	var batches := OS.get_cmdline_user_args()
	if batches.is_empty():
		push_error("merge_species: no batch files given (pass paths after `--`)")
		quit(1)
		return

	var errors: PackedStringArray = []
	var species: Array = _read_species(BASE_SPECIES, "base", errors)
	var base_count := species.size()

	for path in batches:
		var added := _read_species(path, "batch", errors)
		print("merge_species: %s -> %d species" % [path, added.size()])
		species.append_array(added)

	# --- Light self-check (CI re-validates, but catch the big errors early). ---
	var type_ids := _read_type_ids(errors)
	var move_ids := _read_move_ids(errors)
	var seen := {}
	var evolve_targets := {}
	for s in species:
		var sid := str(s.get("id", ""))
		if sid.is_empty():
			errors.append("entry missing 'id'")
			continue
		if seen.has(sid):
			errors.append("duplicate id '%s'" % sid)
		seen[sid] = true
		for t in s.get("types", []):
			if not type_ids.is_empty() and not type_ids.has(str(t)):
				errors.append("'%s' unknown type '%s'" % [sid, str(t)])
		for mv in s.get("learnset", []):
			if not move_ids.is_empty() and not move_ids.has(str(mv)):
				errors.append("'%s' unknown move '%s'" % [sid, str(mv)])
		var base = s.get("base_stats", {})
		for key in ["hp", "atk", "def", "spa", "spd", "spe"]:
			var v := int(base.get(key, 0))
			if v < 40 or v > 75:
				errors.append("'%s' stat %s=%d out of 40-75" % [sid, key, v])
		var cr := float(s.get("catch_rate", -1.0))
		if cr < 0.05 or cr > 0.8:
			errors.append("'%s' catch_rate=%f out of 0.05-0.8" % [sid, cr])
		var ev = s.get("evolve")
		if ev != null and typeof(ev) == TYPE_DICTIONARY:
			var to := str((ev as Dictionary).get("to", ""))
			if to.is_empty():
				errors.append("'%s' evolves but no 'evolve.to'" % sid)
			else:
				evolve_targets[to] = true
	# Evolve targets must exist in the combined set.
	for to in evolve_targets:
		if not seen.has(to):
			errors.append("evolve target '%s' not present in combined roster" % to)

	if not errors.is_empty():
		for e in errors:
			push_error("merge_species: " + e)
		print("merge_species: FAILED with %d errors (not written)" % errors.size())
		quit(1)
		return

	# --- Write the combined roster. ---
	var out := { "species": species }
	var text := JSON.stringify(out, "  ")
	var f := FileAccess.open(BASE_SPECIES, FileAccess.WRITE)
	if f == null:
		push_error("merge_species: cannot open %s for write" % BASE_SPECIES)
		quit(1)
		return
	f.store_string(text)
	f.close()
	print("merge_species: wrote %s (base %d + new %d = %d species)" % [
		BASE_SPECIES, base_count, species.size() - base_count, species.size(),
	])
	quit(0)


func _read_species(path: String, label: String, errors: PackedStringArray) -> Array:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		errors.append("%s: cannot open %s (err %d)" % [label, path, FileAccess.get_open_error()])
		return []
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		errors.append("%s: %s is not a JSON object" % [label, path])
		return []
	var arr = (parsed as Dictionary).get("species", [])
	if typeof(arr) != TYPE_ARRAY:
		errors.append("%s: %s 'species' is not an array" % [label, path])
		return []
	return arr


func _read_type_ids(errors: PackedStringArray) -> Array:
	var f := FileAccess.open(TYPES_PATH, FileAccess.READ)
	if f == null:
		errors.append("cannot open types.json")
		return []
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return []
	var arr = (parsed as Dictionary).get("types", [])
	return arr if typeof(arr) == TYPE_ARRAY else []


func _read_move_ids(errors: PackedStringArray) -> Array:
	var f := FileAccess.open(MOVES_PATH, FileAccess.READ)
	if f == null:
		errors.append("cannot open moves.json")
		return []
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return []
	var ids: Array = []
	var arr = (parsed as Dictionary).get("moves", [])
	if typeof(arr) == TYPE_ARRAY:
		for m in arr:
			if typeof(m) == TYPE_DICTIONARY:
				ids.append(str((m as Dictionary).get("id", "")))
	return ids
