extends GutTest

## W0 art runtime tests — the zone.gd row-major atlas, the optional
## foreground / animated / backdrop keys, and BattleLayer's backdrop
## fallback. Every assertion is headless-safe: tile geometry is verified
## with TileMapLayer.get_cell_atlas_coords (no pixel rendering), and
## textures are generated into user:// at runtime, read back through the
## same load fallback (ResourceLoader first, Image.load_from_file second)
## that zone.gd and battle_layer.gd use.
##
## Conventions (see zone.gd, battle_layer.gd):
##   - Tile ids fill the sheet row-major: id N -> cell (N % cols, N / cols).
##   - setup() BEFORE add_child (the layers are built in _ready).
##   - BattleLayer.start() and backdrop_path BEFORE add_child; the UI
##     root Control is bl.get_child(0).
##   - Animation is stepped deterministically via zone.advance_animation();
##     the internal Timer is a 60 Hz tick clock (1 / ANIM_FPS per tick), so it
##     is stopped before any manual stepping to keep it from racing the
##     asserts (a few stray ticks are harmless: every assertion below is
##     period-relative, not tick-absolute).

const SHEET_PATH := "user://art_rt_sheet.png"
const BACKDROP_PATH := "user://art_rt_backdrop.png"
const FLAT_BG := Color(0.05, 0.09, 0.18, 0.98)  # must match battle_layer.gd

var zones_dir := "res://data/zones"
var zone_files: Array[String] = []


func before_all() -> void:
	# 128x64 sheet = 8x4 cells of 16 px, each cell a distinct color, so any
	# wrong atlas cell is detectable purely by geometry assertions.
	_save_sheet(SHEET_PATH, 128, 64, 16)
	var dir := DirAccess.open(zones_dir)
	assert_true(dir != null, "%s must be openable" % zones_dir)
	if dir != null:
		for f in dir.get_files():
			if f.ends_with(".json"):
				zone_files.append(f)
	zone_files.sort()


func after_all() -> void:
	_remove_if_exists(SHEET_PATH)
	_remove_if_exists(BACKDROP_PATH)


# ---------------------------------------------------------------------------
# atlas_pos — the row-major mapping itself
# ---------------------------------------------------------------------------

func test_atlas_pos_is_row_major() -> void:
	assert_eq(Zone.atlas_pos(0, 8), Vector2i(0, 0), "id 0 -> top-left cell")
	assert_eq(Zone.atlas_pos(7, 8), Vector2i(7, 0), "id 7 -> last cell of row 0")
	assert_eq(Zone.atlas_pos(8, 8), Vector2i(0, 1), "id 8 -> first cell of row 1")
	assert_eq(Zone.atlas_pos(16, 8), Vector2i(0, 2), "id 16 -> first cell of row 2")
	assert_eq(Zone.atlas_pos(31, 8), Vector2i(7, 3), "id 31 -> last cell of row 3")
	assert_eq(Zone.atlas_pos(5, 4), Vector2i(1, 1), "4-column sheet: id 5 -> (1, 1)")
	assert_eq(Zone.atlas_pos(9), Vector2i(1, 1), "cols defaults to 8")


# ---------------------------------------------------------------------------
# Backward compatibility — every shipped zone JSON must fit its sheet, and
# the legacy ids (0-7) must map to exactly the old Vector2i(id, 0) cells.
# ---------------------------------------------------------------------------

func test_all_zone_jsons_fit_their_sheets() -> void:
	assert_true(zone_files.size() >= 13,
		"expected at least the 13 shipped zone JSONs, found %d" % zone_files.size())
	for fname in zone_files:
		var path := "%s/%s" % [zones_dir, fname]
		var f := FileAccess.open(path, FileAccess.READ)
		var data: Variant = JSON.parse_string(f.get_as_text())
		f.close()
		assert_true(typeof(data) == TYPE_DICTIONARY, "%s must parse as a JSON object" % fname)
		if typeof(data) != TYPE_DICTIONARY:
			continue
		var z: Dictionary = data as Dictionary
		var tile_size := int(z.get("tile_size", 16))
		var tex: Texture2D = load(str(z.get("tileset", "")))
		assert_not_null(tex, "%s: tileset %s must load" % [fname, str(z.get("tileset", ""))])
		if tex == null:
			continue
		var cols := int(tex.get_width()) / tile_size
		var rows := int(tex.get_height()) / tile_size
		assert_true(cols >= 8 and rows >= 2, "%s: sheet must be at least 8x2 cells" % fname)

		var bad: Array[String] = []
		var ids: Dictionary = {}
		for key in ["solid", "encounter"]:
			for v in (z.get(key, []) as Array):
				var t := int(v)
				ids[t] = true
				if t < 0 or t >= cols * rows:
					bad.append("%s=%d" % [key, t])
		for section in ["grid", "foreground"]:
			for row in (z.get(section, []) as Array):
				for v in (row as Array):
					var t := int(v)
					ids[t] = true
					if t < 0 or t >= cols * rows:
						bad.append("%s=%d" % [section, t])
		assert_true(bad.is_empty(),
			"%s: every tile id must fit the sheet's %dx%d cells: %s" % [fname, cols, rows, ", ".join(bad)])
		assert_true(ids.size() >= 1, "%s: must use at least one tile id" % fname)

		# Legacy mapping: ids 0-7 on an 8-column sheet must reproduce the
		# old hardcoded Vector2i(id, 0) exactly, so 8x2 data renders unchanged.
		for t in ids:
			var tid := int(t)
			if tid < 8:
				assert_eq(Zone.atlas_pos(tid, 8), Vector2i(tid, 0),
					"%s: legacy id %d must map exactly like the old Vector2i(id, 0)" % [fname, tid])


# ---------------------------------------------------------------------------
# Row-major rendering — a synthetic 128x64 sheet (8x4 cells) with ids from
# different rows/cols, verified through get_cell_atlas_coords.
# ---------------------------------------------------------------------------

func test_row_major_render_maps_grid_ids_to_sheet_cells() -> void:
	var z := Zone.new()
	z.setup("art_rt", _zone_data([
		[0, 8, 16, 31],
		[31, 16, 8, 0],
	]))
	add_child_autofree(z)
	await get_tree().process_frame  # layers are built in _ready
	var layer := z._base_layer
	assert_not_null(layer, "the base TileMapLayer must be built")
	if layer == null:
		return
	assert_eq(layer.get_cell_atlas_coords(Vector2i(0, 0)), Vector2i(0, 0), "grid id 0 must draw from cell (0, 0)")
	assert_eq(layer.get_cell_atlas_coords(Vector2i(1, 0)), Vector2i(0, 1), "grid id 8 must draw from cell (0, 1)")
	assert_eq(layer.get_cell_atlas_coords(Vector2i(2, 0)), Vector2i(0, 2), "grid id 16 must draw from cell (0, 2)")
	assert_eq(layer.get_cell_atlas_coords(Vector2i(3, 0)), Vector2i(7, 3), "grid id 31 must draw from cell (7, 3)")
	assert_eq(layer.get_cell_atlas_coords(Vector2i(1, 1)), Vector2i(0, 2), "row 1 id 16 must draw from cell (0, 2)")


# ---------------------------------------------------------------------------
# NPC placement — NPC nodes must render at their tile's center, scaled by
# tile_size (same convention as the player). Regression: the old formula
# treated tile coords as raw pixels, so every NPC clustered at the zone's
# top-left corner and was invisible in-game while interaction (data-level)
# still worked.
# ---------------------------------------------------------------------------

func test_npc_nodes_render_at_their_tile_center() -> void:
	var npc_tiles := [Vector2i(3, 1), Vector2i(0, 0)]
	var npcs: Array[Dictionary] = []
	for t in npc_tiles:
		npcs.append({
			"speaker": "Ada",
			"sprite": "res://assets/chars/npc_mara.png",
			"tile": [t.x, t.y],
			"dialogue": ["hi"],
		})
	var z := Zone.new()
	z.setup("npc_pos", _zone_data([
		[0, 8, 16, 31],
		[31, 16, 8, 0],
	], {"npcs": npcs}))
	add_child_autofree(z)
	await get_tree().process_frame  # NPCs are positioned in _ready
	for i in z.npcs.size():
		var expected := (Vector2(npc_tiles[i]) + Vector2(0.5, 0.5)) * 16.0
		assert_eq((z.npcs[i] as Node2D).position, expected,
			"NPC %d at tile %s must sit at the tile center scaled by tile_size" % [i, str(npc_tiles[i])])


# ---------------------------------------------------------------------------
# Foreground — a second TileMapLayer above NPCs/player, only when keyed
# ---------------------------------------------------------------------------

func test_foreground_layer_present_when_keyed() -> void:
	var z := Zone.new()
	z.setup("art_rt_fg", _zone_data([[0, 0], [0, 0]], {"foreground": [[1, 2], [3, 4]]}))
	add_child_autofree(z)
	await get_tree().process_frame
	var layers := _tilemap_layers(z)
	assert_eq(layers.size(), 2, "a 'foreground' grid must add a second TileMapLayer")
	if layers.size() == 2:
		assert_eq(layers[1].z_index, Zone.FOREGROUND_Z_INDEX,
			"the foreground layer must draw above NPCs/player (z_index %d)" % Zone.FOREGROUND_Z_INDEX)
		assert_eq(layers[1].get_cell_atlas_coords(Vector2i(0, 0)), Vector2i(1, 0), "foreground id 1 -> cell (1, 0)")
		assert_eq(layers[1].get_cell_atlas_coords(Vector2i(0, 1)), Vector2i(3, 0), "foreground id 3 -> cell (3, 0)")


func test_foreground_absent_keeps_single_layer() -> void:
	var z := Zone.new()
	z.setup("art_rt_legacy", _zone_data([[0, 1], [2, 3]]))
	add_child_autofree(z)
	await get_tree().process_frame
	var layers := _tilemap_layers(z)
	assert_eq(layers.size(), 1, "without a 'foreground' key there must be exactly one TileMapLayer")
	if layers.size() == 1:
		assert_eq(layers[0].z_index, 0, "the base layer must keep the default z_index")


# ---------------------------------------------------------------------------
# Animated tiles — frame 2 is the cell 8 below (id + 8), stepped by hand.
# The clock is a 60 Hz tick counter; each tile holds a frame for
# ANIM_TICKS_PER_FRAME ticks, so half a period is what flips one tile.
# ---------------------------------------------------------------------------

func test_animated_tiles_flip_between_cell_and_cell_plus_8() -> void:
	var z := Zone.new()
	z.setup("art_rt_anim", _zone_data([[16]], {"animated": [16]}))
	add_child_autofree(z)
	await get_tree().process_frame
	var layer := z._base_layer
	assert_not_null(layer, "the base TileMapLayer must be built")
	if layer == null:
		return
	var timer := z._anim_timer
	assert_not_null(timer, "an animated zone must own its tick Timer")
	if timer != null:
		assert_eq(timer.wait_time, 1.0 / Zone.ANIM_FPS, "the Timer must be a 60 Hz tick clock (1 tick per ANIM_FPS frame)")
		# Godot consumes Timer.autostart when it fires (the 4.8 source resets
		# the flag to false right after start()), so the running state is the
		# contract, not the flag.
		assert_false(timer.is_stopped(), "the Timer must be running once the zone is in the tree")
		timer.stop()  # step frames by hand below; the Timer must not race the asserts
	var frame_a := layer.get_cell_atlas_coords(Vector2i.ZERO)
	assert_true(frame_a == Vector2i(0, 2) or frame_a == Vector2i(0, 3),
		"the animated cell must sit on one of the two frame cells, got %s" % frame_a)
	z.advance_animation(Zone.ANIM_TICKS_PER_FRAME)
	var frame_b := layer.get_cell_atlas_coords(Vector2i.ZERO)
	assert_true(frame_b != frame_a, "half a period (ANIM_TICKS_PER_FRAME ticks) must flip the tile to the other frame")
	assert_true(frame_b == Vector2i(0, 2) or frame_b == Vector2i(0, 3),
		"after the flip the cell must still be a valid frame cell, got %s" % frame_b)
	z.advance_animation(Zone.ANIM_TICKS_PER_FRAME)
	var frame_c := layer.get_cell_atlas_coords(Vector2i.ZERO)
	assert_eq(frame_c, frame_a, "a full period must return the tile to its starting frame")


func test_anim_frame_b_is_pure_integer_phase() -> void:
	# No scene needed: the ripple phase is a static, deterministic function.
	assert_false(Zone.anim_frame_b(0, 0, 0), "tile (0,0) at tick 0 is on frame A")
	assert_true(Zone.anim_frame_b(0, 0, 40), "tile (0,0) at tick 40 is on frame B")
	assert_true(Zone.anim_frame_b(0, 0, 79), "tile (0,0) holds frame B until the period wraps")
	assert_false(Zone.anim_frame_b(0, 0, 80), "the phase wraps: tick 80 is tick 0 again")
	assert_true(Zone.anim_frame_b(10, 0, 0), "tile (10,0) sits half a period out of phase with (0,0)")
	assert_false(Zone.anim_frame_b(10, 0, 40), "... and is back in phase at tick 40")


func test_ripple_phases_tiles_by_grid_position() -> void:
	# 11 animated tiles in a row: tile (0,0) has phase offset 0, tile (10,0)
	# has offset 10 * ANIM_RIPPLE_STEP = 40 — exactly half a period — so the
	# two must show different frames at the very same tick (the diagonal
	# shimmer that replaces the old unison flip).
	var row: Array = []
	for i in 11:
		row.append(16)
	var z := Zone.new()
	z.setup("art_rt_ripple", _zone_data([row], {"animated": [16]}))
	add_child_autofree(z)
	await get_tree().process_frame
	var layer := z._base_layer
	assert_not_null(layer, "the base TileMapLayer must be built")
	if layer == null:
		return
	if z._anim_timer != null:
		z._anim_timer.stop()
	var a := layer.get_cell_atlas_coords(Vector2i(0, 0))
	var b := layer.get_cell_atlas_coords(Vector2i(10, 0))
	assert_true(a != b,
		"tiles half a phase-period apart must show different frames at the same tick (got %s vs %s)" % [a, b])
	z.advance_animation(2 * Zone.ANIM_TICKS_PER_FRAME)
	assert_eq(layer.get_cell_atlas_coords(Vector2i(0, 0)), a, "tile (0,0) must return to its starting frame after a full period")
	assert_eq(layer.get_cell_atlas_coords(Vector2i(10, 0)), b, "tile (10,0) must return to its starting frame after a full period")


# ---------------------------------------------------------------------------
# Battle backdrop — flat ColorRect fallback vs. full-canvas TextureRect
# ---------------------------------------------------------------------------

func test_battle_backdrop_falls_back_to_flat_when_missing() -> void:
	for bad_path in ["", "res://art_rt/missing_backdrop.png"]:
		var bl = _new_battle(bad_path)
		await get_tree().process_frame
		var root: Node = bl.get_child(0)
		assert_true(_flat_bg_present(root), "backdrop '%s': the flat ColorRect must be used" % bad_path)
		assert_eq(_backdrop_rects(root).size(), 0, "backdrop '%s': no backdrop texture must be shown" % bad_path)


func test_battle_backdrop_uses_texture_when_loadable() -> void:
	_save_solid(BACKDROP_PATH, 320, 180, Color(0.2, 0.6, 0.9))
	var bl = _new_battle(BACKDROP_PATH)
	await get_tree().process_frame
	var root: Node = bl.get_child(0)
	var rects := _backdrop_rects(root)
	assert_eq(rects.size(), 1, "a loadable backdrop must become exactly one backdrop TextureRect")
	if rects.size() == 1:
		var bg: TextureRect = rects[0] as TextureRect
		assert_eq(bg.anchor_right, 1.0, "the backdrop must span the full canvas (anchor_right)")
		assert_eq(bg.anchor_bottom, 1.0, "the backdrop must span the full canvas (anchor_bottom)")
		assert_eq(bg.stretch_mode, TextureRect.STRETCH_KEEP, "the backdrop must use stretch keep")
	assert_false(_flat_bg_present(root), "with a backdrop the flat ColorRect must not be added")
	_remove_if_exists(BACKDROP_PATH)  # texture is already in memory; the file can go


# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

## Minimal valid zone dict over the synthetic 128x64 sheet (8x4 cells).
func _zone_data(grid: Array, extra: Dictionary = {}) -> Dictionary:
	var d := {
		"id": "art_rt",
		"name": "Art Runtime Zone",
		"tileset": SHEET_PATH,
		"width": grid[0].size(),
		"height": grid.size(),
		"tile_size": 16,
		"grid": grid,
		"solid": [],
		"encounter": [],
		"spawn": [0, 0],
		"portals": [],
		"npcs": [],
	}
	for k in extra:
		d[k] = extra[k]
	return d


func _new_battle(backdrop: String):
	var bl = load("res://scripts/battle/battle_layer.gd").new()
	bl.start(GameState.make_creature("puffpelt", 10), "tidepinch", 10)
	bl.backdrop_path = backdrop
	add_child_autofree(bl)
	return bl


func _tilemap_layers(z: Node) -> Array[TileMapLayer]:
	var out: Array[TileMapLayer] = []
	for c in z.get_children():
		if c is TileMapLayer:
			out.append(c)
	return out


func _flat_bg_present(root: Node) -> bool:
	for c in root.get_children():
		if c is ColorRect and (c as ColorRect).color == FLAT_BG:
			return true
	return false


func _backdrop_rects(root: Node) -> Array:
	var out: Array = []
	for c in root.get_children():
		if c is TextureRect and (c as TextureRect).texture != null:
			out.append(c)
	return out


## w x h image, each 16-px cell a distinct color (row-major).
func _save_sheet(path: String, w: int, h: int, cell: int) -> void:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var cols := w / cell
	var rows := h / cell
	var n := cols * rows
	for ty in rows:
		for tx in cols:
			var idx := ty * cols + tx
			var c := Color(idx / float(n - 1), 0.4, 1.0 - idx / float(n - 1))
			for y in range(ty * cell, (ty + 1) * cell):
				for x in range(tx * cell, (tx + 1) * cell):
					img.set_pixel(x, y, c)
	img.save_png(path)


func _save_solid(path: String, w: int, h: int, color: Color) -> void:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(color)
	img.save_png(path)


func _remove_if_exists(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
