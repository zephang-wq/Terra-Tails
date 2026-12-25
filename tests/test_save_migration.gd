extends GutTest

## Validates the save-migration chain, ending at v5: v3 creatures gain the
## battle-v4 fields (pp / status / atk_buff / def_buff), and v4 saves gain the
## empty badge list — while existing data is preserved.
##
## Drives the pure `migrate()` on hand-built v3/v4 fixtures on a fresh
## instance of the save-manager script — no autoload global state, no disk
## access. (preload, not the autoload name: in GUT's -s context the
## autoload global is not an in-tree instance, so `SaveManager.new()` on it
## fails and leaves the handle null.)

const SaveManagerScript = preload("res://autoload/save_manager.gd")

var sm: SaveManager = null


func before_each() -> void:
	sm = SaveManagerScript.new()


func after_each() -> void:
	if sm:
		sm.free()
		sm = null


## A minimal v3 save: one creature in the party and one in the box, neither
## carrying the v4 battle fields yet.
func _v3_fixture() -> Dictionary:
	var creature := {
		"species_id": "cinderpup",
		"level": 5,
		"xp": 0,
		"hp": 10,
		"stats": { "hp": 10, "atk": 8, "def": 7, "spa": 7, "spd": 6, "spe": 8 },
		"moves": ["pounce", "flare_fang", "guard_up"],
		"max_hp": 10,
	}
	return {
		"version": 3,
		"state": {
			"party": [creature],
			"box": [creature.duplicate(true)],
			"bag": {},
			"gold": 50,
			"flags": {},
			"dex_seen": ["cinderpup"],
			"dex_caught": [],
			"player": { "zone": "portmery", "tile": [16, 12] },
		},
	}


func _first_party(doc: Dictionary) -> Dictionary:
	var state: Dictionary = doc.get("state", {})
	var party: Array = state.get("party", [])
	return party[0] as Dictionary


func test_fixture_is_genuinely_v3() -> void:
	var c := _first_party(_v3_fixture())
	assert_false(c.has("pp"), "v3 fixture must not yet have pp")
	assert_false(c.has("status"), "v3 fixture must not yet have status")
	assert_false(c.has("atk_buff"), "v3 fixture must not yet have atk_buff")
	assert_false(c.has("def_buff"), "v3 fixture must not yet have def_buff")


func test_migrate_bumps_version_to_5() -> void:
	var doc := sm.migrate(_v3_fixture())
	assert_eq(int(doc.get("version", 0)), 5, "migrate() must bring a v3 save to version 5")


func test_migrate_v4_defaults_badges_empty() -> void:
	# A v4 save predates badges: the v4->v5 step must default the list to [].
	var v4 := _v3_fixture()
	v4["version"] = 4
	var doc := sm.migrate(v4)
	var state: Dictionary = doc.get("state", {})
	assert_true(state.has("badges"), "v4 save must gain a badges key on migration")
	assert_eq(int((state.get("badges", ["x"]) as Array).size()), 0, "defaulted badge list must be empty")


func test_migrate_adds_pp_covering_all_moves() -> void:
	var c := _first_party(sm.migrate(_v3_fixture()))
	assert_true(c.has("pp"), "migrated creature must have a pp map")
	var pp: Dictionary = c["pp"]
	for mid in ["pounce", "flare_fang", "guard_up"]:
		assert_true(pp.has(mid), "pp map must cover '%s'" % mid)
		assert_gt(int(pp[mid]), 0, "pp['%s'] must be a positive int" % mid)


func test_migrate_sets_status_and_zero_buffs() -> void:
	var c := _first_party(sm.migrate(_v3_fixture()))
	assert_eq(str(c.get("status", "")), "none", "migrated status must be 'none'")
	assert_eq(int(c.get("atk_buff", -1)), 0, "migrated atk_buff must be 0")
	assert_eq(int(c.get("def_buff", -1)), 0, "migrated def_buff must be 0")


func test_migrate_covers_box_creatures() -> void:
	var doc := sm.migrate(_v3_fixture())
	var b: Dictionary = ((doc.get("state", {}) as Dictionary).get("box", []) as Array)[0]
	assert_true(b.has("pp"), "box creature must also gain a pp map")
	assert_eq(str(b.get("status", "")), "none", "box creature status must be 'none'")
	assert_eq(int(b.get("atk_buff", -1)), 0, "box creature atk_buff must be 0")
	assert_eq(int(b.get("def_buff", -1)), 0, "box creature def_buff must be 0")


func test_migrate_preserves_existing_data() -> void:
	var doc := sm.migrate(_v3_fixture())
	var c := _first_party(doc)
	assert_eq(str(c.get("species_id", "")), "cinderpup", "species_id preserved")
	assert_eq(int(c.get("level", -1)), 5, "level preserved")
	assert_eq(int(c.get("hp", -1)), 10, "hp preserved")
	var state: Dictionary = doc.get("state", {})
	assert_eq(int(state.get("gold", -1)), 50, "gold preserved")
	var player: Dictionary = state.get("player", {})
	assert_eq(str(player.get("zone", "")), "portmery", "player zone preserved")
