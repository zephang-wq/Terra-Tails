extends GutTest

## Validates the M-2 vertical-slice world data against the contracts:
##   - zone JSON schema          (scripts/world/zone.gd)
##   - NPC / trainer-battle shape (scripts/world/npc.gd, main.gd dispatch)
##   - encounter tables          (autoload/encounters.gd)
##
## The suite never asserts a zone COUNT: adding zones later only requires
## extending ZONE_IDS / GYM_ZONES below (and, for gyms, their leader name).

const ZONE_IDS := [
	"portmery",
	"seawall_route",
	"crestgate_quarry",
	"brinemouth_docks",
	"gridhall",
	"saltgrass_marsh",
	"saltgrass_hollow",
	"verdmere_grove",
	"brawlgate_den",
	"lucid_spire",
	"wyrmkeep_peak",
	"tidewright_sanctum",
	"champion_hall",
]

# Gym zone -> expected leader speaker name.
const GYM_ZONES := {
	"crestgate_quarry": "Garrick",
	"brinemouth_docks": "Nessa",
	"gridhall": "Maren",
	"saltgrass_hollow": "Widow Vell",
	"verdmere_grove": "Bramble",
	"brawlgate_den": "Doran",
	"lucid_spire": "Oria",
	"wyrmkeep_peak": "Veyra",
}

# Badge ids are the zone id of the gym that awards it (design contract).
# tidewright_sanctum is the villain boss's sigil (awards a badge, gates the hall).
const BADGE_IDS := [
	"crestgate_quarry",
	"brinemouth_docks",
	"gridhall",
	"saltgrass_hollow",
	"verdmere_grove",
	"brawlgate_den",
	"lucid_spire",
	"wyrmkeep_peak",
	"tidewright_sanctum",
]

# Forward portal out of each gated zone, and the zone that receives it:
#   crestgate -> brinemouth needs the crestgate badge, and so on.
# champion_hall is the terminus: it has no forward portal (back portal only).
const GATED_PORTALS := {
	"crestgate_quarry": "brinemouth_docks",
	"brinemouth_docks": "gridhall",
	"gridhall": "saltgrass_marsh",
	"saltgrass_hollow": "verdmere_grove",
	"verdmere_grove": "brawlgate_den",
	"brawlgate_den": "lucid_spire",
	"lucid_spire": "wyrmkeep_peak",
	"wyrmkeep_peak": "tidewright_sanctum",
	"tidewright_sanctum": "champion_hall",
}

var zones := {}  # id -> parsed zone dict
var roster := {} # species id -> species dict
var enc := {}    # encounters.gd ZONES dict
var enc_script: GDScript = null


func before_all() -> void:
	var bundle: Dictionary = GameData.load_all()
	roster = bundle.get("species", {}) as Dictionary

	enc_script = load("res://autoload/encounters.gd")
	assert_not_null(enc_script, "encounters.gd must compile in the live project")
	if enc_script != null:
		var e: Node = enc_script.new()
		enc = e.ZONES
		e.free()

	for zid in ZONE_IDS:
		var path := "res://data/zones/%s.json" % zid
		if not FileAccess.file_exists(path):
			assert_true(false, "%s: zone file must exist" % path)
			continue
		var f := FileAccess.open(path, FileAccess.READ)
		var data: Variant = JSON.parse_string(f.get_as_text())
		f.close()
		if typeof(data) != TYPE_DICTIONARY:
			assert_true(false, "%s: must parse as a JSON object" % zid)
			continue
		zones[zid] = data as Dictionary


# ---------------------------------------------------------------------------
# Zone schema
# ---------------------------------------------------------------------------

func _z(zid: String) -> Dictionary:
	return zones.get(zid, {}) as Dictionary


func _is_int_list(v: Variant) -> bool:
	if typeof(v) != TYPE_ARRAY:
		return false
	for x in (v as Array):
		if typeof(x) != TYPE_INT and typeof(x) != TYPE_FLOAT:
			return false
	return true


# Largest tile id a sheet supports, derived from the sheet's own pixel geometry
# (each cell is 16x16): (width/16) * (height/16) - 1. Returns -1 if the sheet
# cannot be located/decoded, so callers can fail loudly instead of guessing.
# Loads the imported Texture2D resource (Android-safe; never a raw file read —
# see zone.gd _load_texture) and reads dimensions off the Texture2D base.
# load() may return an ImageTexture or a CompressedTexture2D depending on build;
# Texture2D.get_width()/get_height() works for both (same pattern as
# test_art_runtime.gd). We never branch on the concrete texture/image class.
func _sheet_max_id(sheet: Variant) -> int:
	if typeof(sheet) != TYPE_STRING:
		return -1
	if not ResourceLoader.exists(str(sheet)):
		return -1
	var tex := load(str(sheet)) as Texture2D
	if tex == null:
		return -1
	var cols := int(tex.get_width()) / 16
	var rows := int(tex.get_height()) / 16
	if cols < 1 or rows < 1:
		return -1
	return cols * rows - 1


func test_zone_required_keys_and_ids() -> void:
	for zid in ZONE_IDS:
		var z: Dictionary = _z(zid)
		if z.is_empty():
			continue
		for key in ["id", "name", "tileset", "width", "height", "tile_size",
			"grid", "solid", "encounter", "spawn", "portals", "npcs"]:
			assert_true(z.has(key), "%s: missing key '%s'" % [zid, key])
		assert_eq(str(z.get("id", "")), zid, "%s: id must round-trip to its file name" % zid)
		var name: Variant = z.get("name", "")
		assert_true(typeof(name) == TYPE_STRING and (name as String) != "", "%s: name must be a non-empty string" % zid)
		var w := int(z.get("width", 0))
		var h := int(z.get("height", 0))
		assert_true(w >= 1 and h >= 1, "%s: width/height must be positive" % zid)
		assert_true(int(z.get("tile_size", 0)) > 0, "%s: tile_size must be positive" % zid)
		var sheet: Variant = z.get("tileset", "")
		assert_true(typeof(sheet) == TYPE_STRING and (sheet as String).begins_with("res://assets/tiles/"), "%s: tileset must be a res://assets/tiles/ path" % zid)
		assert_true(FileAccess.file_exists(str(sheet)), "%s: tileset %s must exist" % [zid, str(sheet)])


func test_zone_grid_dimensions_and_tile_range() -> void:
	for zid in ZONE_IDS:
		var z: Dictionary = _z(zid)
		if z.is_empty():
			continue
		var grid: Variant = z.get("grid", [])
		assert_true(typeof(grid) == TYPE_ARRAY, "%s: grid must be an array" % zid)
		if typeof(grid) != TYPE_ARRAY:
			continue
		grid = grid as Array
		assert_eq(grid.size(), int(z.get("height", 0)), "%s: grid rows must equal height" % zid)
		var max_id := _sheet_max_id(z.get("tileset", ""))
		assert_true(max_id >= 0, "%s: tileset sheet must load to derive its id range" % zid)
		var bad_ids: Array = []
		for ty in grid.size():
			var row: Variant = grid[ty]
			assert_true(typeof(row) == TYPE_ARRAY, "%s: grid row %d must be an array" % [zid, ty])
			if typeof(row) != TYPE_ARRAY:
				continue
			row = row as Array
			assert_eq(row.size(), int(z.get("width", 0)), "%s: grid row %d must equal width" % [zid, ty])
			for tx in row.size():
				if typeof(row[tx]) != TYPE_INT and typeof(row[tx]) != TYPE_FLOAT:
					bad_ids.append("grid[%d][%d]=%s" % [ty, tx, str(row[tx])])
				else:
					var tid := int(row[tx])
					if tid < 0 or tid > max_id:
						bad_ids.append("grid[%d][%d]=%d out of sheet range 0-%d" % [ty, tx, tid, max_id])
		assert_true(bad_ids.is_empty(), "%s: bad tile ids: %s" % [zid, ", ".join(bad_ids)])


func test_zone_solid_and_encounter_ids_in_range() -> void:
	for zid in ZONE_IDS:
		var z: Dictionary = _z(zid)
		if z.is_empty():
			continue
		var max_id := _sheet_max_id(z.get("tileset", ""))
		assert_true(max_id >= 0, "%s: tileset sheet must load to derive its id range" % zid)
		if max_id < 0:
			continue
		for key in ["solid", "encounter"]:
			var list: Variant = z.get(key, [])
			assert_true(_is_int_list(list), "%s: %s must be an array of ints" % [zid, key])
			if _is_int_list(list):
				for tid in (list as Array):
					var t := int(tid)
					assert_true(t >= 0 and t <= max_id, "%s: %s id %d in sheet range 0-%d" % [zid, key, t, max_id])


func test_zone_spawn_is_walkable() -> void:
	for zid in ZONE_IDS:
		var z: Dictionary = _z(zid)
		if z.is_empty():
			continue
		var spawn: Variant = z.get("spawn", [])
		assert_true(_is_int_list(spawn) and (spawn as Array).size() == 2, "%s: spawn must be [x, y]" % zid)
		if not _is_int_list(spawn) or (spawn as Array).size() != 2:
			continue
		var sx := int((spawn as Array)[0])
		var sy := int((spawn as Array)[1])
		assert_true(sx >= 0 and sx < int(z.get("width", 0)) and sy >= 0 and sy < int(z.get("height", 0)), "%s: spawn in bounds" % zid)
		var grid: Array = z.get("grid", []) as Array
		if sy < grid.size() and sx < (grid[sy] as Array).size():
			var solid: Array = z.get("solid", []) as Array
			var spawn_tile := int(grid[sy][sx])
			assert_true(not solid.has(spawn_tile), "%s: spawn tile %d must not be solid" % [zid, spawn_tile])


func test_zone_portal_reachable_from_spawn() -> void:
	# 4-neighbour BFS over walkable tiles: every portal tile must be reachable
	# from the zone spawn. Holds for all zones; portmery is the one we just
	# re-laid-out, so this is the regression guard for its new layout.
	for zid in ZONE_IDS:
		var z: Dictionary = _z(zid)
		if z.is_empty():
			continue
		var spawn: Variant = z.get("spawn", [])
		if not _is_int_list(spawn) or (spawn as Array).size() != 2:
			continue
		var sx := int((spawn as Array)[0])
		var sy := int((spawn as Array)[1])
		var grid: Variant = z.get("grid", [])
		if typeof(grid) != TYPE_ARRAY:
			continue
		var grid_arr: Array = grid as Array
		var solid: Array = z.get("solid", []) as Array
		var w := int(z.get("width", 0))
		var h := int(z.get("height", 0))
		if sx < 0 or sy < 0 or sx >= w or sy >= h:
			assert_true(false, "%s: spawn [%d,%d] out of bounds" % [zid, sx, sy])
			continue
		# seen[y][x] = visited.
		var seen: Array = []
		for y in h:
			var r: Array = []
			for x in w:
				r.append(false)
			seen.append(r)
		seen[sy][sx] = true
		var queue: Array = [[sx, sy]]
		while not queue.is_empty():
			var cur: Array = queue.pop_front()
			var cx := int(cur[0])
			var cy := int(cur[1])
			for d in [[1, 0], [-1, 0], [0, 1], [0, -1]]:
				var nx := cx + int(d[0])
				var ny := cy + int(d[1])
				if nx < 0 or ny < 0 or nx >= w or ny >= h:
					continue
				if seen[ny][nx]:
					continue
				if ny >= grid_arr.size():
					continue
				var row: Array = grid_arr[ny] as Array
				if nx >= row.size():
					continue
				if solid.has(int(row[nx])):
					continue
				seen[ny][nx] = true
				queue.append([nx, ny])
		assert_true(seen[sy][sx], "%s: spawn tile [%d,%d] must be walkable" % [zid, sx, sy])
		var portals: Variant = z.get("portals", [])
		if typeof(portals) != TYPE_ARRAY:
			continue
		for p in (portals as Array):
			if typeof(p) != TYPE_DICTIONARY:
				continue
			p = p as Dictionary
			var tile: Variant = p.get("tile", [])
			if not _is_int_list(tile) or (tile as Array).size() != 2:
				continue
			var px := int((tile as Array)[0])
			var py := int((tile as Array)[1])
			if px < 0 or py < 0 or px >= w or py >= h:
				assert_true(false, "%s: portal tile [%d,%d] out of bounds" % [zid, px, py])
				continue
			assert_true(seen[py][px], "%s: portal tile [%d,%d] must be reachable from spawn [%d,%d]" % [zid, px, py, sx, sy])


func test_zone_portals() -> void:
	for zid in ZONE_IDS:
		var z: Dictionary = _z(zid)
		if z.is_empty():
			continue
		var portals: Variant = z.get("portals", [])
		assert_true(typeof(portals) == TYPE_ARRAY, "%s: portals must be an array" % zid)
		if typeof(portals) != TYPE_ARRAY:
			continue
		for p in (portals as Array):
			assert_true(typeof(p) == TYPE_DICTIONARY, "%s: portal must be a dict" % zid)
			if typeof(p) != TYPE_DICTIONARY:
				continue
			p = p as Dictionary
			assert_true(_is_int_list(p.get("tile", [])) and (p["tile"] as Array).size() == 2, "%s: portal.tile must be [x, y]" % zid)
			var dest: Variant = p.get("dest_zone", "")
			assert_true(typeof(dest) == TYPE_STRING and (dest as String) != "", "%s: portal.dest_zone must be a non-empty string" % zid)
			assert_true(FileAccess.file_exists("res://data/zones/%s.json" % dest), "%s: portal target %s must be an existing zone" % [zid, str(dest)])
			# Dest tile in bounds and walkable in the destination zone.
			var dz: Dictionary = _z(str(dest))
			if dz.is_empty() and ZONE_IDS.has(str(dest)):
				assert_true(false, "%s: portal target %s failed to load" % [zid, str(dest)])
				continue
			var dt: Variant = p.get("dest_tile", [])
			if dz.is_empty():
				assert_true(_is_int_list(dt) and (dt as Array).size() == 2, "%s: portal.dest_tile must be [x, y]" % zid)
				continue
			if not _is_int_list(dt) or (dt as Array).size() != 2:
				continue
			var dx := int((dt as Array)[0])
			var dy := int((dt as Array)[1])
			assert_true(dx >= 0 and dx < int(dz.get("width", 0)) and dy >= 0 and dy < int(dz.get("height", 0)), "%s -> %s: dest_tile in bounds" % [zid, str(dest)])
			var grid: Array = dz.get("grid", []) as Array
			if dy < grid.size() and dx < (grid[dy] as Array).size():
				var solid: Array = dz.get("solid", []) as Array
				var dest_tile := int(grid[dy][dx])
				assert_true(not solid.has(dest_tile), "%s -> %s: dest tile %d must not be solid" % [zid, str(dest), dest_tile])


func test_zone_npcs_have_valid_shape() -> void:
	for zid in ZONE_IDS:
		var z: Dictionary = _z(zid)
		if z.is_empty():
			continue
		var npcs: Variant = z.get("npcs", [])
		assert_true(typeof(npcs) == TYPE_ARRAY, "%s: npcs must be an array" % zid)
		if typeof(npcs) != TYPE_ARRAY:
			continue
		for n in (npcs as Array):
			assert_true(typeof(n) == TYPE_DICTIONARY, "%s: npc must be a dict" % zid)
			if typeof(n) != TYPE_DICTIONARY:
				continue
			n = n as Dictionary
			var speaker: Variant = n.get("speaker", "")
			assert_true(typeof(speaker) == TYPE_STRING and (speaker as String) != "", "%s: npc.speaker non-empty" % zid)
			var sprite: Variant = n.get("sprite", "")
			assert_true(typeof(sprite) == TYPE_STRING and (sprite as String) != "", "%s: npc.sprite must be a path" % zid)
			assert_true(FileAccess.file_exists(str(sprite)), "%s: npc sprite %s must exist" % [zid, str(sprite)])
			assert_true(_is_int_list(n.get("tile", [])) and (n["tile"] as Array).size() == 2, "%s: npc.tile must be [x, y]" % zid)
			var dlg: Variant = n.get("dialogue", [])
			assert_true(typeof(dlg) == TYPE_ARRAY and (dlg as Array).size() >= 1, "%s: npc.dialogue must be a non-empty array" % zid)
			if typeof(dlg) == TYPE_ARRAY:
				for line in (dlg as Array):
					assert_true(typeof(line) == TYPE_STRING and (line as String) != "", "%s: dialogue line non-empty" % zid)
			# NPC tile must be walkable.
			var grid: Array = z.get("grid", []) as Array
			if _is_int_list(n.get("tile", [])) and (n["tile"] as Array).size() == 2:
				var nx := int((n["tile"] as Array)[0])
				var ny := int((n["tile"] as Array)[1])
				if ny < grid.size() and nx < (grid[ny] as Array).size():
					var solid: Array = z.get("solid", []) as Array
					assert_true(not solid.has(int(grid[ny][nx])), "%s: npc %s stands on a solid tile" % [zid, str(speaker)])


# ---------------------------------------------------------------------------
# Gym leaders (trainer battles)
# ---------------------------------------------------------------------------

func test_gym_zones_have_battle_leaders() -> void:
	for zid in GYM_ZONES:
		var z: Dictionary = _z(zid)
		assert_true(not z.is_empty(), "%s zone must be loaded" % zid)
		if z.is_empty():
			continue
		var npcs: Array = z.get("npcs", []) as Array
		var leaders: Array = []
		for n in npcs:
			if typeof(n) == TYPE_DICTIONARY and str((n as Dictionary).get("action", "")) == "battle":
				leaders.append(n)
		assert_eq(leaders.size(), 1, "%s: exactly one battle NPC (leader)" % zid)
		if leaders.is_empty():
			continue
		var leader: Dictionary = leaders[0] as Dictionary
		assert_eq(str(leader.get("speaker", "")), GYM_ZONES[zid], "%s: leader must be %s" % [zid, GYM_ZONES[zid]])
		var b: Variant = leader.get("battle", {})
		assert_true(typeof(b) == TYPE_DICTIONARY, "%s: battle must be a dict" % zid)
		if typeof(b) != TYPE_DICTIONARY:
			continue
		b = b as Dictionary
		assert_true(str(b.get("name", "")) != "", "%s: battle.name non-empty" % zid)
		var team: Variant = b.get("team", [])
		assert_true(typeof(team) == TYPE_ARRAY, "%s: battle.team must be an array" % zid)
		if typeof(team) != TYPE_ARRAY:
			continue
		team = team as Array
		assert_true(team.size() >= 1 and team.size() <= 6, "%s: team size 1-6 (got %d)" % [zid, team.size()])
		for entry in team:
			assert_true(typeof(entry) == TYPE_ARRAY and (entry as Array).size() == 2, "%s: team entry must be [species_id, level]" % zid)
			if typeof(entry) != TYPE_ARRAY or (entry as Array).size() != 2:
				continue
			entry = entry as Array
			var sid := str(entry[0])
			assert_true(roster.has(sid), "%s: team species '%s' must be in the roster" % [zid, sid])
			var lvl := int(entry[1])
			assert_true(lvl >= 1 and lvl <= 99, "%s: team level %d sane" % [zid, lvl])


# ---------------------------------------------------------------------------
# Badges and progression gating
# ---------------------------------------------------------------------------

func _leader_badge(zid: String) -> Variant:
	var z: Dictionary = _z(zid)
	for n in z.get("npcs", []) as Array:
		if typeof(n) == TYPE_DICTIONARY and str((n as Dictionary).get("action", "")) == "battle":
			var b: Variant = (n as Dictionary).get("battle", {})
			if typeof(b) == TYPE_DICTIONARY:
				return (b as Dictionary).get("badge", null)
	return null


func _portal_to(zid: String, dest_zid: String) -> Dictionary:
	var z: Dictionary = _z(zid)
	for p in z.get("portals", []) as Array:
		if typeof(p) == TYPE_DICTIONARY and str((p as Dictionary).get("dest_zone", "")) == dest_zid:
			return p as Dictionary
	return {}


func test_gym_leaders_award_their_zone_badge() -> void:
	for zid in GYM_ZONES:
		assert_true(not _z(zid).is_empty(), "%s zone must be loaded" % zid)
		assert_eq(str(_leader_badge(zid)), zid, "%s: leader badge id must equal the zone id (design contract)" % zid)


func test_gated_forward_portals_require_the_source_badge() -> void:
	for src in GATED_PORTALS:
		var dest: String = GATED_PORTALS[src]
		var p: Dictionary = _portal_to(src, dest)
		assert_true(not p.is_empty(), "%s: forward portal to %s must exist" % [src, dest])
		if p.is_empty():
			continue
		var req: Variant = p.get("requires", [])
		assert_true(typeof(req) == TYPE_ARRAY, "%s -> %s: must declare 'requires'" % [src, dest])
		if typeof(req) != TYPE_ARRAY:
			continue
		assert_true((req as Array).has(src), "%s -> %s: requires must name the source gym badge '%s'" % [src, dest, src])


func test_ungated_portals_carry_no_requires() -> void:
	for zid in ZONE_IDS:
		var z: Dictionary = _z(zid)
		if z.is_empty():
			continue
		for p in z.get("portals", []) as Array:
			if typeof(p) != TYPE_DICTIONARY:
				continue
			p = p as Dictionary
			var dest := str(p.get("dest_zone", ""))
			if GATED_PORTALS.has(zid) and GATED_PORTALS[zid] == dest:
				continue
			var req: Variant = p.get("requires", [])
			assert_true(
				not (typeof(req) == TYPE_ARRAY and not (req as Array).is_empty()),
				"%s -> %s: ungated portal must not require badges" % [zid, dest]
			)


func test_all_requires_reference_known_badge_ids() -> void:
	for zid in ZONE_IDS:
		var z: Dictionary = _z(zid)
		if z.is_empty():
			continue
		for p in z.get("portals", []) as Array:
			if typeof(p) != TYPE_DICTIONARY:
				continue
			p = p as Dictionary
			var req: Variant = p.get("requires", [])
			if typeof(req) != TYPE_ARRAY:
				continue
			for b in (req as Array):
				assert_true(BADGE_IDS.has(str(b)), "%s: portal requires unknown badge '%s'" % [zid, str(b)])


# ---------------------------------------------------------------------------
# Encounter tables
# ---------------------------------------------------------------------------

func test_every_route_zone_has_an_encounter_table() -> void:
	for zid in ZONE_IDS:
		if zid == "portmery":
			continue # town hub: no wild encounters by design
		assert_true(enc.has(zid), "encounters.gd must have a table for %s" % zid)


func test_encounter_tables_reference_real_species() -> void:
	for zid in enc:
		var table: Variant = enc[zid]
		assert_true(typeof(table) == TYPE_ARRAY and (table as Array).size() >= 1, "%s: table non-empty" % zid)
		if typeof(table) != TYPE_ARRAY:
			continue
		var total_weight := 0
		for e in (table as Array):
			assert_true(typeof(e) == TYPE_DICTIONARY, "%s: entry must be a dict" % zid)
			if typeof(e) != TYPE_DICTIONARY:
				continue
			e = e as Dictionary
			var sid := str(e.get("species_id", ""))
			assert_true(sid != "", "%s: species_id non-empty" % zid)
			assert_true(roster.has(sid), "%s: species '%s' must be in the roster" % [zid, sid])
			var w := int(e.get("weight", 0))
			assert_true(w > 0, "%s: weight must be > 0" % zid)
			total_weight += w
			var lo := int(e.get("level_min", 0))
			var hi := int(e.get("level_max", 0))
			assert_true(lo >= 1 and hi <= 99, "%s: levels %d-%d sane" % [zid, lo, hi])
			assert_true(lo <= hi, "%s: level_min must be <= level_max" % zid)
		assert_true(total_weight > 0, "%s: total weight > 0" % zid)


func test_encounter_roll_constants() -> void:
	if enc_script == null:
		return
	assert_eq(int(enc_script.ROLL_EVERY_STEPS), 2, "one encounter roll every 2 steps")
	assert_eq(float(enc_script.ROLL_CHANCE), 0.10, "10% chance per roll")


# Balance contract: gym aces are normal species (base totals ~365-386).
# Legendaries stay out of gym rosters; they are evolution goals, the
# seawall storm encounter, or endgame material.
func test_gym_teams_contain_no_legendaries() -> void:
	for zid in GYM_ZONES:
		var npcs: Array = _z(zid).get("npcs", []) as Array
		for n in npcs:
			var battle: Dictionary = (n as Dictionary).get("battle", {}) as Dictionary
			if battle.is_empty():
				continue
			for entry in (battle.get("team", []) as Array):
				var sid := str((entry as Array)[0])
				var sp: Dictionary = roster.get(sid, {}) as Dictionary
				assert_false(bool(sp.get("legendary", false)),
					"%s: gym team must not contain legendary '%s'" % [zid, sid])


# Balance contract: legendaries are normally obtained by evolving the base
# form; the single intentional wild legendary is drakewing's storm encounter
# on seawall_route (matching its species description).
func test_wild_tables_hold_only_the_storm_legendary() -> void:
	var wild_legendaries := {}
	for zid in enc:
		for e in (enc[zid] as Array):
			var sid := str((e as Dictionary).get("species_id", ""))
			var sp: Dictionary = roster.get(sid, {}) as Dictionary
			if bool(sp.get("legendary", false)):
				wild_legendaries[sid] = zid
	assert_eq(wild_legendaries, {"drakewing": "seawall_route"},
		"wild legendaries must be only the intended seawall storm encounter")


func test_drakewing_storm_encounter_is_rare_and_late() -> void:
	var table: Array = enc.get("seawall_route", []) as Array
	var entry: Dictionary = {}
	var total := 0
	for e in table:
		total += int((e as Dictionary).get("weight", 0))
		if str((e as Dictionary).get("species_id", "")) == "drakewing":
			entry = e as Dictionary
	assert_true(not entry.is_empty(), "drakewing must have a wild encounter in seawall_route")
	if entry.is_empty():
		return
	var w := int(entry.get("weight", 0))
	assert_true(total > 0 and w * 20 <= total,
		"drakewing must be rare: weight %d of %d (<=5%%)" % [w, total])
	assert_true(int(entry.get("level_min", 0)) >= 14,
		"drakewing must be a late-game encounter: level_min >= 14")
