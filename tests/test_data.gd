extends GutTest

## Validates the loaded data bundle as a whole (cross-references included).

var bundle: Dictionary = {}


func before_all() -> void:
	bundle = GameData.load_all()
	assert_true(bundle["ok"], "GameData.load_all() must succeed")


func test_species_count() -> void:
	assert_eq((bundle["species"] as Dictionary).size(), 48, "exactly 48 species (M-2 vertical-slice roster)")


func test_move_count() -> void:
	assert_eq((bundle["moves"] as Dictionary).size(), 40, "exactly 40 moves")


func test_types_count() -> void:
	assert_eq((bundle["type_ids"] as Array).size(), 17, "exactly 17 types")


func test_item_count() -> void:
	assert_eq((bundle["items"] as Dictionary).size(), 5, "exactly 5 items")


func test_learnset_moves_exist() -> void:
	var moves: Dictionary = bundle["moves"]
	var missing: PackedStringArray = []
	for sid in bundle["species"]:
		var sp: Dictionary = bundle["species"][sid]
		for mv in sp.get("learnset", []):
			if not moves.has(mv):
				missing.append("%s -> %s" % [sid, mv])
	assert_true(missing.is_empty(), "learnset refs missing: " + ", ".join(missing))


func test_species_types_in_chart() -> void:
	var ids: Array = bundle["type_ids"]
	var bad: PackedStringArray = []
	for sid in bundle["species"]:
		var sp: Dictionary = bundle["species"][sid]
		var types: Array = sp.get("types", [])
		assert_true(types.size() >= 1 and types.size() <= 2, "%s: 1-2 types" % sid)
		for t in types:
			if not ids.has(t):
				bad.append("%s -> %s" % [sid, t])
	assert_true(bad.is_empty(), "unknown species types: " + ", ".join(bad))


func test_starters_have_valid_evolutions() -> void:
	var starters := ["cinderpup", "tidepinch", "marshwisp"]
	var species: Dictionary = bundle["species"]
	var expected := {
		"cinderpup": "blazeclaw",
		"tidepinch": "brineshield",
		"marshwisp": "reedstallion",
	}
	for s in starters:
		var sp: Dictionary = species[s]
		var evolve: Variant = sp.get("evolve")
		assert_eq(typeof(evolve), TYPE_DICTIONARY, "%s must have an evolve dict" % s)
		if typeof(evolve) == TYPE_DICTIONARY:
			var ev: Dictionary = evolve
			var lvl: int = int(ev.get("level", 0))
			assert_true(lvl >= 2 and lvl <= 50, "%s evolution level sane" % s)
			# The hard-coded roster mapping, asserted against the data.
			var evo_name: String = expected[s]
			assert_eq(str(ev.get("to", "")), evo_name, "%s evolve.to must be '%s'" % [s, evo_name])
			assert_true(species.has(evo_name), "evolution %s must exist in species.json" % evo_name)


func test_base_stats_in_range() -> void:
	for sid in bundle["species"]:
		var sp: Dictionary = bundle["species"][sid]
		var base: Dictionary = sp.get("base_stats", {})
		for key in ["hp", "atk", "def", "spa", "spd", "spe"]:
			var v := int(base.get(key, 0))
			assert_true(v >= 40 and v <= 75, "%s stat %s=%d within 40-75" % [sid, key, v])


func test_catch_rates_in_range() -> void:
	for sid in bundle["species"]:
		var sp: Dictionary = bundle["species"][sid]
		var cr := float(sp.get("catch_rate", 0.0))
		assert_true(cr >= 0.05 and cr <= 0.8, "%s catch_rate=%f within 0.05-0.8" % [sid, cr])
