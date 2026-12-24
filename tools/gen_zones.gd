## gen_zones — deterministic generator for the M1 zone JSON data files.
##
## Builds the tile grids for Portmery (town hub) and Seawall Route (beach
## with tall-grass encounters) and writes them to res://data/zones/.
##
## Run headless:
##   godot --headless --path . --script tools/gen_zones.gd
##
## Tile ids match the 4x2 sheets produced by tools/gen_tiles.gd:
##   portmery: 0 ground, 1 path, 2 sand, 3 sea, 4 roof, 5 house wall,
##             6 tree, 7 pier plank
##   seawall:  0 sand, 1 tall grass (encounter), 2 sea, 3 seawall block,
##             4 dune, 5 rock, 6 house wall, 7 driftwood
extends SceneTree


func _initialize() -> void:
	_ensure_dir("res://data/zones/")
	_write("res://data/zones/portmery.json", _build_portmery())
	_write("res://data/zones/seawall_route.json", _build_seawall())
	print("gen_zones: wrote portmery.json and seawall_route.json")
	quit()


# ---------------------------------------------------------------------------
# Grid helpers (grid[ty][tx] = tile id)
# ---------------------------------------------------------------------------

func _blank(width: int, height: int, fill: int) -> Array:
	var g: Array = []
	for ty in height:
		var row: Array = []
		for tx in width:
			row.append(fill)
		g.append(row)
	return g


func _rect(g: Array, x0: int, y0: int, x1: int, y1: int, id: int) -> void:
	for ty in range(y0, y1 + 1):
		for tx in range(x0, x1 + 1):
			g[ty][tx] = id


func _cell(g: Array, tx: int, ty: int, id: int) -> void:
	g[ty][tx] = id


# ---------------------------------------------------------------------------
# Portmery — coastal town hub (32 x 24)
#   - tree border, three houses up top, main path, beach at the bottom
#   - sea + pier on the lower right
#   - portal bottom-left -> Seawall Route
# ---------------------------------------------------------------------------

func _build_portmery() -> Dictionary:
	const W := 32
	const H := 24
	var g := _blank(W, H, 0) # ground

	# Tree border.
	_rect(g, 0, 0, W - 1, 0, 6)
	_rect(g, 0, 1, W - 1, 1, 6)
	_rect(g, 0, 2, 0, H - 1, 6)
	_rect(g, W - 1, 2, W - 1, H - 1, 6)

	# Houses: two roof rows + one wall row, each 6 tiles wide.
	for hx in [3, 14, 25]:
		_rect(g, hx, 3, hx + 5, 4, 4) # roof
		_rect(g, hx, 5, hx + 5, 5, 5) # house wall

	# Main path: horizontal across, vertical corridor to the beach.
	_rect(g, 2, 9, W - 3, 9, 1)
	_rect(g, 15, 6, 16, 14, 1)

	# Beach (sand) below the path, down to the waterline.
	_rect(g, 1, 15, W - 3, 17, 2)
	_rect(g, 1, 18, 19, H - 1, 2)

	# Sea on the lower right.
	_rect(g, 20, 18, W - 2, H - 1, 3)

	# Pier planks reaching into the sea.
	_rect(g, 10, 16, 11, 21, 7)

	return {
		"id": "portmery",
		"name": "Portmery",
		"tileset": "res://assets/tiles/portmery.png",
		"width": W,
		"height": H,
		"tile_size": 16,
		"grid": g,
		"solid": [3, 4, 5, 6],
		"encounter": [],
		"spawn": [16, 12],
		"portals": [
			{
				"tile": [2, 22],
				"dest_zone": "seawall_route",
				"dest_tile": [4, 23],
			},
		],
		"npcs": [
			{
				"speaker": "Mara",
				"sprite": "res://assets/chars/npc_mara.png",
				"tile": [13, 7],
				"dialogue": [
					"Hi! Welcome to Portmery. The harbor's quiet today.",
					"Take the path west to Seawall Route — the tall grass there is full of wild creatures.",
				],
			},
			{
				"speaker": "Pell",
				"sprite": "res://assets/chars/npc_pell.png",
				"tile": [20, 7],
				"action": "shop",
				"dialogue": [
					"I trade odd bits by the pier. Tidepool shells, mostly.",
					"If you see a Tidepinch foraging in the seawall grass, don't spook it. It's worth a whole crate of shells.",
				],
			},
			{
				"speaker": "Tess",
				"sprite": "res://assets/chars/npc_tess.png",
				"tile": [9, 12],
				"dialogue": [
					"I'm Tess! I train with a Cinderpup — you should ask Mara about hers.",
					"Psst — holding Shift makes you run super fast. Try it on the beach!",
				],
			},
		],
	}


# ---------------------------------------------------------------------------
# Seawall Route — beach under the sea wall (32 x 24)
#   - seawall + dune strip at the top, kiosk on the wall line
#   - sand with scattered tall-grass patches (encounter tiles)
#   - sea on the right, rocks + driftwood as obstacles
#   - portal bottom-left -> Portmery
# ---------------------------------------------------------------------------

func _build_seawall() -> Dictionary:
	const W := 32
	const H := 24
	var g := _blank(W, H, 0) # sand

	# Seawall (solid) + dune strip.
	_rect(g, 0, 0, W - 1, 1, 3)
	_rect(g, 0, 2, W - 1, 2, 4)
	_rect(g, 14, 2, 17, 2, 6) # kiosk on the dune line

	# Sea on the right.
	_rect(g, 26, 3, W - 1, 21, 2)

	# Tall-grass patches (encounter tiles).
	_rect(g, 4, 5, 7, 7, 1)
	_rect(g, 10, 10, 14, 12, 1)
	_rect(g, 18, 16, 22, 18, 1)
	_rect(g, 6, 17, 9, 19, 1)

	# Rocks (solid).
	_cell(g, 24, 5, 5)
	_cell(g, 23, 12, 5)
	_cell(g, 16, 20, 5)
	_cell(g, 3, 20, 5)

	# Driftwood (solid).
	_cell(g, 20, 3, 7)
	_cell(g, 8, 21, 7)
	_cell(g, 25, 19, 7)

	return {
		"id": "seawall_route",
		"name": "Seawall Route",
		"tileset": "res://assets/tiles/seawall.png",
		"width": W,
		"height": H,
		"tile_size": 16,
		"grid": g,
		"solid": [2, 3, 5, 6, 7],
		"encounter": [1],
		"spawn": [4, 23],
		"portals": [
			{
				"tile": [2, 23],
				"dest_zone": "portmery",
				"dest_tile": [4, 22],
			},
		],
		"npcs": [
			{
				"speaker": "Mara",
				"sprite": "res://assets/chars/npc_mara.png",
				"tile": [10, 4],
				"dialogue": [
					"I watch the tideline here all day. Don't worry — the grassy patches are the only spots creatures hide.",
					"Step into the tall grass and you'll meet one. If you lose, you'll wake up back in Portmery with your creatures healed.",
				],
			},
		],
	}


# ---------------------------------------------------------------------------
# Output
# ---------------------------------------------------------------------------

func _ensure_dir(dir_path: String) -> void:
	if not DirAccess.dir_exists_absolute(dir_path):
		DirAccess.make_dir_recursive_absolute(dir_path)


func _write(path: String, data: Dictionary) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		push_error("gen_zones: cannot write %s (err %d)" % [path, FileAccess.get_open_error()])
		return
	f.store_string(JSON.stringify(data, "\t"))
	f.close()
