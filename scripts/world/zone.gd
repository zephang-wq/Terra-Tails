## Zone — a tile-based overworld area built in code from a JSON data file.
##
## Data shape (see tools/gen_zones.gd for the generator):
##   {
##     "id": String, "name": String,
##     "tileset": String,        # PNG path (4x2 grid of 16x16 tiles)
##     "width": int, "height": int, "tile_size": int,
##     "grid": [[id, ...], ...], # grid[ty][tx]
##     "solid": [int, ...],      # blocked tile ids
##     "encounter": [int, ...],  # tiles that can trigger wild encounters
##     "spawn": [x, y],
##     "portals": [{ "tile": [x, y], "dest_zone": String, "dest_tile": [x, y] }],
##     "npcs": [{ "speaker": String, "sprite": String, "tile": [x, y],
##               "dialogue": [String, ...],
##               "action": String (optional, e.g. "shop") }]
##   }
##
## The generator embeds the grid; load via `setup()` before adding to the
## tree (the TileMapLayer is built in _ready).
class_name Zone
extends Node2D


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
	for npc in npcs:
		npc.position = Vector2(npc.tile) + Vector2(0.5, 0.5) * float(tile_size)
		add_child(npc)


func _build_tilemap() -> void:
	var tset_path := str(get_meta("tileset_path", ""))
	if tset_path.is_empty() or grid.is_empty() or not ResourceLoader.exists(tset_path):
		push_error("Zone %s: missing tileset or grid (%s)" % [zone_id, tset_path])
		return
	# Load as an imported resource (export-safe); an imported PNG arrives as
	# a Texture2D, which is all TileSetAtlasSource needs.
	var tex := load(tset_path) as Texture2D
	if tex == null:
		push_error("Zone %s: failed to load tileset %s" % [zone_id, tset_path])
		return
	var tileset := TileSet.new()
	tileset.tile_size = Vector2i(tile_size, tile_size)
	var source := TileSetAtlasSource.new()
	source.texture = tex
	var cols := int(tex.get_width()) / tile_size
	var rows := int(tex.get_height()) / tile_size
	for ty in rows:
		for tx in cols:
			source.create_tile(Vector2i(tx, ty))
	tileset.add_source(source, 0)
	var layer := TileMapLayer.new()
	layer.tile_set = tileset
	add_child(layer)
	for ty in height:
		if ty >= grid.size():
			break
		var row: Array = grid[ty]
		for tx in width:
			if tx >= row.size():
				break
			layer.set_cell(Vector2i(tx, ty), 0, Vector2i(int(row[tx]), 0))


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
