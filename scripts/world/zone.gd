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
##   "props": [{ "sprite": String,   Optional 2.5D objects with real height:
##               "tile": [x, y],     tall trees, houses, fences, etc. Each is
##               "z": int?,          a Sprite2D (bottom-anchored to its tile)
##               "center": bool?,   at z_index `z` (default PROP_Z_INDEX,
##               "solid_w": int?    i.e. BEHIND the player/NPCs — the FireRed
##             }]                   2.5D look). The prop is a physical
##                                  obstacle: its base row is marked solid
##                                  across `solid_w` tiles (default = full base
##                                  width; use a smaller value for a narrow
##                                  object like a tree trunk).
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

## Draw order (z_index), lowest to highest. z_index is per-CanvasItem and NOT
## inherited in Godot 4, so each Sprite2D is assigned its own value directly.
##   0  ground tiles + portal markers
##   1  background props (tall trees, houses, fences) — BEHIND the character
##   5  the player and NPCs — read on top of background props (FireRed 2.5D)
##  10  the optional foreground layer — overdraws the character (e.g. tall grass)
const PROP_Z_INDEX := 1
const CHARACTER_Z_INDEX := 5
const FOREGROUND_Z_INDEX := 10
## Tile animation: a 2-frame loop per animated tile (frame 2 = tile id + 8),
## driven by a 60 Hz tick clock (ANIM_FPS). Each frame is held for
## ANIM_TICKS_PER_FRAME ticks — 40 ticks at 60 fps ~= 0.67 s, so a full
## 2-frame cycle is ~1.3 s: a gentle FireRed-style sway, not a fast flicker.
## Instead of every tile flipping in unison, each tile's loop is phase-shifted
## by its grid position, so a diagonal band of the second frame sweeps across
## the zone (FireRed-style shimmer). Pure integer math — no RNG, no shaders:
##   offset(tx, ty) = ((tx + ty) * ANIM_RIPPLE_STEP) % (2 * ANIM_TICKS_PER_FRAME)
##   frame(tile, t)  = B when (t + offset) % (2 * ANIM_TICKS_PER_FRAME) >= ANIM_TICKS_PER_FRAME
## RIPPLE_STEP = 4 ticks per diagonal tile: a 10-tile-wide band that crosses
## the zone at 15 tiles per second.
const ANIM_TICKS_PER_FRAME := 40
const ANIM_FPS := 60.0
const ANIM_RIPPLE_STEP := 4


var zone_id := ""
var zone_name := ""  # "name" collides with Node.name — do not rename back
var width := 0
var height := 0
var tile_size := 16
var grid: Array = []
var solid: Array[int] = []
## Position-based solidity: tiles blocked because a 2.5D prop occupies them
## (filled by _build_props). Complements the tile-id `solid` set above.
var solid_pos: Array = []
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
## Optional 2.5D objects (each a dict: sprite / tile / z / center), drawn as
## bottom-anchored Sprite2D children. Empty = no props at all (legacy).
var props: Array = []

var _base_layer: TileMapLayer = null
## [world_pos, cell_frame_1, cell_frame_2, current_index] per animated cell;
## current_index (1 = frame A, 2 = frame B) is the change-detection guard so
## each set_cell only happens on an actual frame flip.
var _anim_frames: Array = []
## Global animation tick counter (wraps at 2 * ANIM_TICKS_PER_FRAME).
var _anim_tick := 0
var _anim_timer: Timer = null
## Portal marker sprites, pulsed in _process so exits are easy to find.
var _portal_sprites: Array = []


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
	props = data.get("props", [])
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
		# An NPC occupies its tile (FireRed-style): solid, so you can't walk
		# through them — you stand adjacent, face them, and press to interact.
		if not solid_pos.has(npc.tile):
			solid_pos.append(npc.tile)
		npcs.append(npc)
	# Remember the tileset path for _ready (kept on self, not a separate var).
	set_meta("tileset_path", tset_path)


func _ready() -> void:
	_build_tilemap()
	_build_portals()
	_build_foreground()
	_build_props()
	_start_animation()
	for npc in npcs:
		# Tile coords must be scaled to pixels (same as the player's _center),
		# otherwise every NPC clusters at the zone's top-left corner.
		npc.position = (Vector2(npc.tile) + Vector2(0.5, 0.5)) * float(tile_size)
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
					1,  # starts on frame A; advance_animation() re-renders flips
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


## Draw 2.5D objects (tall trees, houses, fences) as bottom-anchored Sprite2D
## children, so they have real height above the flat ground. Each prop is
## pinned to the bottom edge of its tile, so its base sits on the ground and
## its canopy/roof rises over the tiles behind it. `z` (default PROP_Z_INDEX)
## puts it BEHIND the player/NPCs — the FireRed 2.5D look, where the character
## reads on top of background trees/houses. Raise a prop's `z` to
## FOREGROUND_Z_INDEX if you instead want it to overdraw the character.
## `center: true` centers the sprite on its tile instead of left-aligning it.
## Empty `props` = nothing built (legacy).
func _build_props() -> void:
	if props.is_empty():
		return
	for p in props:
		var d := p as Dictionary
		if d == null:
			continue
		var tex := _load_texture(str(d.get("sprite", "")))
		if tex == null:
			continue
		var t: Array = d.get("tile", [])
		if t.size() != 2:
			continue
		var tx := int(t[0])
		var ty := int(t[1])
		var sp := Sprite2D.new()
		sp.texture = tex
		sp.centered = false
		var tw := float(tex.get_width())
		var th := float(tex.get_height())
		# Bottom edge on the tile's bottom; left-aligned by default, or
		# horizontally centered when the entry asks for it.
		var left := float(tx) * float(tile_size)
		if bool(d.get("center", false)):
			left = (float(tx) + 0.5) * float(tile_size) - tw * 0.5
		sp.position = Vector2(left, (float(ty) + 1.0) * float(tile_size) - th)
		sp.z_index = int(d.get("z", PROP_Z_INDEX))
		add_child(sp)
		# A prop is a physical obstacle (FireRed-style): you can't walk
		# through its trunk / into its walls. Mark the tiles its base covers
		# solid — the full base width by default, or `solid_w` fewer tiles
		# (centered on the anchor) for a narrow object like a tree trunk.
		# `left` is the sprite's left edge (centered = false), so its base
		# spans pixels [left, left + tw).
		var x0 := int(floor(left / float(tile_size)))
		var x1 := int(floor((left + tw - 0.5) / float(tile_size)))
		var total := x1 - x0 + 1
		var sw := clampi(int(d.get("solid_w", total)), 1, max(total, 1))
		var lft := x0 + int(floor((total - sw) / 2.0))
		for k in range(sw):
			var cell := Vector2i(lft + k, ty)
			if not solid_pos.has(cell):
				solid_pos.append(cell)


## Draw a visible, biome-agnostic warp marker on every portal tile so exits
## are findable (the #1 playtest friction: portals were invisible triggers).
## Markers are Zone children at the default z_index, added after the base
## layer, so they sit above the ground but below the player and NPCs (both
## added later in the tree). One shared texture per zone; each sprite is
## pulsed in _process.
func _build_portals() -> void:
	if portals.is_empty():
		return
	var tex := _make_portal_texture()
	var center := Vector2(0.5, 0.5) * float(tile_size)
	for p in portals:
		var t: Array = (p as Dictionary).get("tile", [])
		if t.size() != 2:
			continue
		var sp := Sprite2D.new()
		sp.texture = tex
		sp.centered = true
		sp.position = Vector2(int(t[0]), int(t[1])) * float(tile_size) + center
		_portal_sprites.append(sp)
		add_child(sp)


## A soft, glowing warp ring: a dark rim (reads on light ground) around a
## bright core (reads on dark ground), with a faint halo. Generated at runtime
## so it needs no per-biome art and pops on grass, dirt, water or sand alike.
func _make_portal_texture() -> ImageTexture:
	var n := 24
	var img := Image.create_empty(n, n, false, Image.FORMAT_RGBA8)
	var c := Vector2(n - 1.0, n - 1.0) * 0.5
	var ink := Color(0.07, 0.07, 0.11)
	var bright := Color(0.88, 0.98, 1.0)
	var glow := Color(0.4, 0.72, 1.0)
	for y in n:
		for x in n:
			var d := (Vector2(x, y) + Vector2(0.5, 0.5) - c).length() / (n * 0.5)
			var a := 0.0
			var col := bright
			if d < 1.0:  # soft halo
				a = maxf(a, (1.0 - d) * 0.22)
				col = glow
			var rim := absf(d - 0.78)  # thin dark rim (contrast on light tiles)
			if rim < 0.10:
				a = maxf(a, (1.0 - rim / 0.10) * 0.9)
				col = ink
			var ring := absf(d - 0.58)  # bright portal ring
			if ring < 0.16:
				a = maxf(a, 1.0 - ring / 0.16)
				col = bright.lerp(glow, ring / 0.16)
			if d < 0.34:  # bright core
				a = maxf(a, 0.55 + 0.45 * (1.0 - d / 0.34))
				col = bright.lerp(glow, d / 0.34)
			if a > 0.01:
				img.set_pixel(x, y, Color(col.r, col.g, col.b, clampf(a, 0.0, 1.0)))
	return ImageTexture.create_from_image(img)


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
	_anim_timer.wait_time = 1.0 / ANIM_FPS  # 60 Hz tick clock (1 tick = 1 fps frame)
	_anim_timer.autostart = true
	add_child(_anim_timer)
	_anim_timer.timeout.connect(advance_animation)
	advance_animation(0)  # render the t=0 ripple pattern (a mixed A/B start)


## Pure integer ripple phase for one animated tile: true = frame B (id + 8),
## false = frame A. `tick` is the global animation counter (wraps at
## 2 * ANIM_TICKS_PER_FRAME). Static so the phase math is testable without a
## scene — and so other code can query a tile's frame deterministically.
static func anim_frame_b(tx: int, ty: int, tick: int) -> bool:
	var period := 2 * ANIM_TICKS_PER_FRAME
	var off := ((tx + ty) * ANIM_RIPPLE_STEP) % period
	return ((tick + off) % period) >= ANIM_TICKS_PER_FRAME


## Advance the tile-animation clock by `steps` ticks (default 1 — the 60 Hz
## Timer's step; a no-arg call keeps existing callers working) and re-render
## only the tiles whose frame actually changed. Each tile's frame holds for
## ANIM_TICKS_PER_FRAME ticks; the per-tile phase offset (see anim_frame_b)
## makes the flips sweep diagonally across the zone instead of flipping
## in unison. Also exposed so tests and debug tooling can step frames
## deterministically without real time.
func advance_animation(steps: int = 1) -> void:
	if _base_layer == null or _anim_frames.is_empty():
		return
	var period := 2 * ANIM_TICKS_PER_FRAME
	_anim_tick = wrapi(_anim_tick + int(steps), 0, period)
	for entry in _anim_frames:
		var cell := entry[0] as Vector2i
		var want := 2 if anim_frame_b(cell.x, cell.y, _anim_tick) else 1
		if int(entry[3]) != want:
			entry[3] = want
			_base_layer.set_cell(cell, 0, entry[want])


## Gently pulse the portal markers (scale + alpha) so exits catch the eye.
## No-ops when the zone has no portals; Time-based so it needs no Timer.
func _process(_delta: float) -> void:
	if _portal_sprites.is_empty():
		return
	var ph := float(Time.get_ticks_msec() % 2000) / 2000.0 * TAU
	var k := 0.5 - 0.5 * cos(ph)  # 0 -> 1 -> 0, one smooth pulse every 2 s
	for sp in _portal_sprites:
		var sprite := sp as Sprite2D
		sprite.scale = Vector2(0.9 + 0.22 * k, 0.9 + 0.22 * k)
		sprite.modulate.a = 0.72 + 0.28 * k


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
	if solid_pos.has(Vector2i(tx, ty)):
		return true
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
