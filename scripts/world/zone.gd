## Zone — a tile-based overworld area built in code from a JSON data file.
##
## Data shape (see tools/gen_zones.gd for the generator):
##   {
##     "id": String, "name": String,
##     "tileset": String,        # PNG path of 16x16 tiles (8+ columns)
##     "width": int, "height": int, "tile_size": int,
##     "grid": [[id, ...], ...], # grid[ty][tx], row-major atlas ids
##     "solid": [int, ...],      # blocked tile ids
##     "encounter": [int, ...],  # tiles that can trigger wild encounters
##     "spawn": [x, y],
##     "portals": [{ "tile": [x, y], "dest_zone": String, "dest_tile": [x, y] }],
##     "npcs": [{ "speaker": String, "sprite": String, "tile": [x, y],
##               "dialogue": [String, ...],
##               "action": String (optional, e.g. "shop") }]
##   }
##
## Optional W0 art keys — all backward-compatible: omitting them reproduces
## the exact pre-W0 behavior (8x2 sheets, ids 0-7, single tile layer).
##   "foreground": [[id, ...], ...]  Same shape as "grid". Drawn on a second
##                                    TileMapLayer with a higher z_index, i.e.
##                                    ABOVE the NPCs and the player.
##   "animated": [int, ...]          Base tile ids that flip between their own
##                                    cell and the cell 8 below (a + 8, i.e.
##                                    the same column one row down). Ticks
##                                    every 8 frames @ 60 fps (STYLE.md 6).
##   "backdrop": String              res:// image path, exposed as the
##                                    `backdrop_path` getter for the battle
##                                    layer (full-canvas backdrop when set).
##
## Tile ids are ROW-MAJOR over the sheet's columns: id N sits at cell
## (N % cols, N / cols) — see atlas_pos().
##
## The generator embeds the grid; load via `setup()` before adding to the
## tree (the TileMapLayer is built in _ready).
class_name Zone
extends Node2D

## The foreground layer must draw above the NPCs and the player, which both
## use the default z_index 0.
const FOREGROUND_Z_INDEX := 10
## Animation tick cadence: 2-frame tile loop at 8 ticks per 60 fps frame
## (STYLE.md 6).
const ANIM_TICKS_PER_FRAME := 8
const ANIM_FPS := 60.0


var zone_id := ""
var zone_name := ""  # "name" collides with Node.name — do not rename back
var width := 0
var height := 0
var tile_size := 16
var grid: Array = []
var solid: Array[int] = []
var encounter_tiles: Array[int] = []
var portals: Array = []
var npcs: Array[Npc] = []
var spawn_tile := Vector2i.ZERO

# --- W0 optional art (empty = exactly the legacy behavior) ---
## Optional battle backdrop image (res:// path from the zone JSON).
var backdrop_path := ""
## Optional second tile layer (same shape as `grid`), drawn above the player.
var foreground: Array = []
## Optional list of base tile ids that animate (frame 2 is id + 8).
var animated: Array[int] = []

var _base_layer: TileMapLayer = null
## [world_pos, cell_frame_1, cell_frame_2] for each animated grid cell.
var _anim_frames: Array = []
var _anim_flip := false
var _anim_timer: Timer = null


## Row-major atlas cell for a flat tile id: ids fill the sheet left-to-right,
## top-to-bottom, `cols` per row (id 0 is the top-left cell). `cols` defaults
## to 8 — for legacy 8-column sheets and ids 0-7 this is exactly the old
## hardcoded Vector2i(id, 0), so 8x2 data renders unchanged. Static so it can
## be tested without a scene.
static func atlas_pos(id: int, cols: int = 8) -> Vector2i:
	var c := cols if cols > 0 else 8
	return Vector2i(id % c, int(id) / c)


## The zone's optional battle backdrop path ("" when the zone has none).
func get_backdrop() -> String:
	return backdrop_path


## Configure from parsed JSON. Call before `add_child`.
func setup(z_id: String, data: Dictionary) -> void:
	zone_id = z_id
	zone_name = str(data.get("name", z_id))
	width = int(data.get("width", 0))
	height = int(data.get("height", 0))
	tile_size = int(data.get("tile_size", 16))
	grid = data.get("grid", [])
	var s: Array = data.get("solid", [])
	for v in s:
		solid.append(int(v))
	var e: Array = data.get("encounter", [])
	for v in e:
		encounter_tiles.append(int(v))
	portals = data.get("portals", [])
	spawn_tile = _tile_of(data.get("spawn", [0, 0]))
	# W0 optional art (absent keys keep the legacy behavior).
	backdrop_path = str(data.get("backdrop", ""))
	foreground = data.get("foreground", [])
	var an: Array = data.get("animated", [])
	for v in an:
		animated.append(int(v))
	var tset_path := str(data.get("tileset", ""))
	for nd in data.get("npcs", []):
		var npc := Npc.new()
		npc.configure(
			str(nd.get("speaker", "")),
			str(nd.get("sprite", "")),
			_tile_of(nd.get("tile", [0, 0])),
			_lines_of(nd.get("dialogue", [])),
			str(nd.get("action", "")),
			nd.get("battle", {})
		)
		npcs.append(npc)
	# Remember the tileset path for _ready (kept on self, not a separate var).
	set_meta("tileset_path", tset_path)


func _ready() -> void:
	_build_tilemap()
	_build_foreground()
	_start_animation()
	for npc in npcs:
		npc.position = Vector2(npc.tile) + Vector2(0.5, 0.5) * float(tile_size)
		add_child(npc)


## Load the tileset texture. `res://` paths go through the import pipeline
## (export-safe); `user://` and any other on-disk path falls back to a raw
## file read so the same code also works for runtime-generated sheets.
func _load_texture(path: String) -> Texture2D:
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


func _build_tilemap() -> void:
	var tset_path := str(get_meta("tileset_path", ""))
	if tset_path.is_empty() or grid.is_empty():
		push_error("Zone %s: missing tileset or grid (%s)" % [zone_id, tset_path])
		return
	var tex := _load_texture(tset_path)
	if tex == null:
		push_error("Zone %s: failed to load tileset %s" % [zone_id, tset_path])
		return
	var cols := int(tex.get_width()) / tile_size
	var rows := int(tex.get_height()) / tile_size
	var tileset := _make_tileset(tex, cols, rows)
	var layer := TileMapLayer.new()
	layer.tile_set = tileset
	add_child(layer)
	_base_layer = layer
	for ty in height:
		if ty >= grid.size():
			break
		var row: Array = grid[ty]
		for tx in width:
			if tx >= row.size():
				break
			var id := int(row[tx])
			layer.set_cell(Vector2i(tx, ty), 0, atlas_pos(id, cols))
			if animated.has(id):
				# Frame 2 is the cell 8 below; only usable when that row
				# actually exists in the sheet, else both frames are the same.
				var frame_b := id + 8 if id + 8 < cols * rows else id
				_anim_frames.append([
					Vector2i(tx, ty),
					atlas_pos(id, cols),
					atlas_pos(frame_b, cols),
				])


## Optional second layer for the "foreground" grid, drawn above the NPCs and
## the player via z_index. Absent/empty foreground = exactly the legacy
## single-layer build (no extra node at all).
func _build_foreground() -> void:
	if foreground.is_empty():
		return
	var tset_path := str(get_meta("tileset_path", ""))
	var tex := _load_texture(tset_path)
	if tex == null:
		return
	var cols := int(tex.get_width()) / tile_size
	var rows := int(tex.get_height()) / tile_size
	var tileset := _make_tileset(tex, cols, rows)
	var layer := TileMapLayer.new()
	layer.tile_set = tileset
	layer.z_index = FOREGROUND_Z_INDEX
	add_child(layer)
	for ty in foreground.size():
		var row: Array = foreground[ty]
		for tx in row.size():
			var id := int(row[tx])
			if id < 0 or id >= cols * rows:
				continue
			layer.set_cell(Vector2i(tx, ty), 0, atlas_pos(id, cols))


func _make_tileset(tex: Texture2D, cols: int, rows: int) -> TileSet:
	var tileset := TileSet.new()
	tileset.tile_size = Vector2i(tile_size, tile_size)
	var source := TileSetAtlasSource.new()
	source.texture = tex
	for ty in rows:
		for tx in cols:
			source.create_tile(Vector2i(tx, ty))
	tileset.add_source(source, 0)
	return tileset


func _start_animation() -> void:
	if animated.is_empty() or _base_layer == null or _anim_frames.is_empty():
		return
	_anim_timer = Timer.new()
	_anim_timer.wait_time = float(ANIM_TICKS_PER_FRAME) / ANIM_FPS
	_anim_timer.autostart = true
	add_child(_anim_timer)
	_anim_timer.timeout.connect(advance_animation)


## Flip the animated tiles to the other frame (and back). Driven by the
## internal Timer at the STYLE.md 6 cadence; also exposed no-arg so tests and
## debug tooling can step frames deterministically without real time.
func advance_animation() -> void:
	if _base_layer == null or _anim_frames.is_empty():
		return
	_anim_flip = not _anim_flip
	var cell_idx := 2 if _anim_flip else 1
	for entry in _anim_frames:
		_base_layer.set_cell(entry[0] as Vector2i, 0, entry[cell_idx])


## Tile id at (tx, ty), or -1 out of bounds.
func tile_at(tx: int, ty: int) -> int:
	if tx < 0 or ty < 0 or tx >= width or ty >= height:
		return -1
	if ty >= grid.size():
		return -1
	var row: Array = grid[ty]
	if tx >= row.size():
		return -1
	return int(row[tx])


func is_solid(tx: int, ty: int) -> bool:
	var t := tile_at(tx, ty)
	return t != -1 and solid.has(t)


func is_encounter_tile(tx: int, ty: int) -> bool:
	var t := tile_at(tx, ty)
	return t != -1 and encounter_tiles.has(t)


## Portal whose trigger tile is (tx, ty), or {} if none.
func portal_at(tx: int, ty: int) -> Dictionary:
	for p in portals:
		var t: Array = (p as Dictionary).get("tile", [])
		if t.size() == 2 and int(t[0]) == tx and int(t[1]) == ty:
			return p
	return {}


func _tile_of(v: Variant) -> Vector2i:
	var a: Array = v if typeof(v) == TYPE_ARRAY else []
	if a.size() < 2:
		return Vector2i.ZERO
	return Vector2i(int(a[0]), int(a[1]))


func _lines_of(v: Variant) -> Array[String]:
	var out: Array[String] = []
	if typeof(v) == TYPE_ARRAY:
		for line in (v as Array):
			out.append(str(line))
	return out
