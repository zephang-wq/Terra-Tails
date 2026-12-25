## gen_zones — deterministic generator for the zone JSON data files.
##
## Builds the tile grids for the M-2 vertical-slice world:
##   Portmery (town hub)
##   Seawall Route (beach with tall-grass encounters)
##   Crestgate Quarry (Rock gym — Garrick)
##   Brinemouth Docks (Water gym — Nessa)
##   Gridhall (Electric gym — Maren)
##   Saltgrass Marsh (marsh route)
##   Saltgrass Hollow (Ghost gym — Widow Vell)
## and writes them to res://data/zones/.
##
## Run headless:
##   godot --headless --path . --script tools/gen_zones.gd
##
## Tile ids match the 8x2 sheets produced by tools/gen_tiles.gd:
##   portmery:  0 ground, 1 path, 2 sand, 3 sea, 4 roof, 5 house wall,
##              6 tree, 7 pier plank
##   seawall:   0 sand, 1 tall grass (encounter), 2 sea, 3 seawall block,
##              4 dune, 5 rock, 6 house wall, 7 driftwood
##   quarry:    0 grit, 1 path, 2 rock wall, 3 blast dune, 4 blast pit,
##              5 timber beam, 6 weeds (encounter), 7 supply crates
##   docks:     0 sand, 1 sea, 2 pier plank, 3 driftwood crate,
##              4 seawall block, 5 dune, 6 moored boat, 7 reeds (encounter)
##   gridhall:  0 concrete, 1 iron panel, 2 steel wall, 3 live conduit,
##              4 power pylon, 5 hazard stripe, 6 weeds (encounter), 7 crates
##   marsh:     0 mud, 1 tall grass (encounter), 2 pine wall, 3 silt bank,
##              4 pool, 5 reeds, 6 driftwood, 7 rock
##   hollow:    0 hush floor, 1 pine wall, 2 chime cluster, 3 settling mist,
##              4 tall grass (encounter), 5 rock, 6 wisp light, 7 silt bank
extends SceneTree


func _initialize() -> void:
	_ensure_dir("res://data/zones/")
	_write("res://data/zones/portmery.json", _build_portmery())
	_write("res://data/zones/seawall_route.json", _build_seawall())
	_write("res://data/zones/crestgate_quarry.json", _build_quarry())
	_write("res://data/zones/brinemouth_docks.json", _build_docks())
	_write("res://data/zones/gridhall.json", _build_gridhall())
	_write("res://data/zones/saltgrass_marsh.json", _build_marsh())
	_write("res://data/zones/saltgrass_hollow.json", _build_hollow())
	print(
		"gen_zones: wrote portmery, seawall_route, crestgate_quarry, "
		+ "brinemouth_docks, gridhall, saltgrass_marsh, saltgrass_hollow"
	)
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
			{
				"tile": [24, 12],
				"dest_zone": "crestgate_quarry",
				"dest_tile": [4, 12],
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
# Crestgate Quarry — Rock gym, Garrick (32 x 24)
#   - rock-wall border, scattered blast dunes / pits / timber beams
#   - weeds (encounter) patches, supply crates
#   - gym clearing at centre; back portal -> Seawall, forward -> Brinemouth
# ---------------------------------------------------------------------------

func _build_quarry() -> Dictionary:
	const W := 32
	const H := 24
	var g := _blank(W, H, 0) # grit

	# Rock-wall border (solid).
	_rect(g, 0, 0, W - 1, 1, 2)
	_rect(g, 0, 2, 0, H - 1, 2)
	_rect(g, W - 1, 2, W - 1, H - 1, 2)

	# Blast dunes (walkable terrain).
	_rect(g, 3, 4, 6, 5, 3)
	_rect(g, 24, 16, 28, 17, 3)
	_rect(g, 18, 18, 21, 19, 3)

	# Blast pits (solid).
	_cell(g, 8, 6, 4)
	_cell(g, 22, 8, 4)
	_cell(g, 12, 20, 4)
	_cell(g, 27, 14, 4)

	# Timber beams (solid).
	_cell(g, 5, 14, 5)
	_cell(g, 10, 16, 5)
	_cell(g, 20, 5, 5)
	_cell(g, 26, 10, 5)
	_cell(g, 15, 19, 5)

	# Weeds — encounter tiles.
	_rect(g, 6, 8, 9, 10, 6)
	_rect(g, 22, 4, 25, 6, 6)
	_rect(g, 24, 19, 27, 21, 6)
	_rect(g, 4, 18, 7, 20, 6)

	# Supply crates (solid).
	_cell(g, 28, 22, 7)
	_cell(g, 29, 22, 7)
	_cell(g, 28, 21, 7)
	_cell(g, 2, 22, 7)
	_cell(g, 3, 22, 7)

	# Gym clearing (override to open grit).
	_rect(g, 10, 7, 16, 11, 0)

	return {
		"id": "crestgate_quarry",
		"name": "Crestgate Quarry",
		"tileset": "res://assets/tiles/quarry.png",
		"width": W,
		"height": H,
		"tile_size": 16,
		"grid": g,
		"solid": [2, 4, 5, 7],
		"encounter": [6],
		"spawn": [4, 12],
		"portals": [
			{
				"tile": [2, 12],
				"dest_zone": "seawall_route",
				"dest_tile": [4, 23],
			},
			{
				"tile": [30, 12],
				"dest_zone": "brinemouth_docks",
				"dest_tile": [4, 12],
				"requires": ["crestgate_quarry"],
			},
		],
		"npcs": [
			{
				"speaker": "Garrick",
				"sprite": "res://assets/chars/npc_garrick.png",
				"tile": [13, 9],
				"action": "battle",
				"dialogue": [
					"You? You want to claim the Crestgate badge?",
					"Then show me your creatures can take a punch. This quarry has been chipping rock for ten thousand years — don't let the dust fool you.",
				],
				"battle": {
					"name": "Gym Leader Garrick",
					"badge": "crestgate_quarry",
					"team": [
						["quarrylith", 8],
						["boulderhorn", 9],
						["boulderback", 10],
					],
				},
			},
		],
	}


# ---------------------------------------------------------------------------
# Brinemouth Docks — Water gym, Nessa (32 x 24)
#   - seawall-block border, sea on the right, piers reaching out
#   - driftwood crates, moored boats, dune terrain, reeds (encounter)
#   - back portal -> Quarry, forward -> Gridhall
# ---------------------------------------------------------------------------

func _build_docks() -> Dictionary:
	const W := 32
	const H := 24
	var g := _blank(W, H, 0) # sand

	# Seawall-block border (solid).
	_rect(g, 0, 0, W - 1, 1, 4)
	_rect(g, 0, 2, 0, H - 1, 4)
	_rect(g, W - 1, 2, W - 1, H - 1, 4)

	# Sea (solid) on the right, leaving col 30 open for the forward portal.
	_rect(g, 24, 3, 29, 20, 1)

	# Pier planks (walkable) reaching into the sea.
	_rect(g, 18, 8, 25, 9, 2)
	_rect(g, 20, 14, 26, 15, 2)
	_rect(g, 22, 5, 25, 6, 2)

	# Dune terrain (walkable).
	_rect(g, 3, 4, 6, 5, 5)
	_rect(g, 8, 18, 12, 19, 5)
	_rect(g, 26, 21, 28, 22, 5)

	# Driftwood crates (solid).
	_cell(g, 4, 10, 3)
	_cell(g, 7, 14, 3)
	_cell(g, 14, 6, 3)
	_cell(g, 16, 16, 3)
	_cell(g, 22, 20, 3)

	# Moored boats (solid) — in the sea area.
	_cell(g, 26, 11, 6)
	_cell(g, 25, 17, 6)
	_cell(g, 27, 19, 6)

	# Reeds — encounter tiles.
	_rect(g, 5, 7, 8, 9, 7)
	_rect(g, 10, 12, 13, 14, 7)
	_rect(g, 15, 18, 18, 20, 7)
	_rect(g, 3, 16, 5, 18, 7)

	# Gym clearing (override to open sand).
	_rect(g, 10, 7, 16, 11, 0)

	return {
		"id": "brinemouth_docks",
		"name": "Brinemouth Docks",
		"tileset": "res://assets/tiles/docks.png",
		"width": W,
		"height": H,
		"tile_size": 16,
		"grid": g,
		"solid": [1, 3, 4, 6],
		"encounter": [7],
		"spawn": [4, 12],
		"portals": [
			{
				"tile": [2, 12],
				"dest_zone": "crestgate_quarry",
				"dest_tile": [4, 12],
			},
			{
				"tile": [30, 12],
				"dest_zone": "gridhall",
				"dest_tile": [4, 12],
				"requires": ["brinemouth_docks"],
			},
		],
		"npcs": [
			{
				"speaker": "Nessa",
				"sprite": "res://assets/chars/npc_nessa.png",
				"tile": [13, 9],
				"action": "battle",
				"dialogue": [
					"Oh, a challenger? The tide is turning in your favour — I can feel it in the salt.",
					"But the deep does not forgive. Show me you can swim with the current, not against it.",
				],
				"battle": {
					"name": "Gym Leader Nessa",
					"badge": "brinemouth_docks",
					"team": [
						["kelpfin", 11],
						["reefmaw", 12],
						["trenchmaw", 13],
					],
				},
			},
		],
	}


# ---------------------------------------------------------------------------
# Gridhall — Electric gym, Maren (32 x 24)
#   - steel-wall border, iron-panel floors, live conduits, pylons
#   - hazard-stripe frame around the gym clearing, weeds (encounter), crates
#   - back portal -> Docks, forward -> Saltgrass Marsh
# ---------------------------------------------------------------------------

func _build_gridhall() -> Dictionary:
	const W := 32
	const H := 24
	var g := _blank(W, H, 0) # concrete

	# Steel-wall border (solid).
	_rect(g, 0, 0, W - 1, 1, 2)
	_rect(g, 0, 2, 0, H - 1, 2)
	_rect(g, W - 1, 2, W - 1, H - 1, 2)

	# Iron-panel floor sections (walkable).
	_rect(g, 4, 4, 10, 6, 1)
	_rect(g, 20, 14, 26, 16, 1)
	_rect(g, 8, 18, 14, 20, 1)

	# Live conduits (solid) — vertical and horizontal runs.
	_rect(g, 6, 8, 6, 12, 3)
	_rect(g, 22, 10, 22, 16, 3)
	_rect(g, 14, 14, 18, 14, 3)

	# Power pylons (solid).
	_cell(g, 4, 16, 4)
	_cell(g, 26, 6, 4)
	_cell(g, 28, 18, 4)
	_cell(g, 10, 22, 4)

	# Hazard stripes (solid) — framing the gym clearing.
	_rect(g, 10, 6, 16, 6, 5)
	_rect(g, 10, 12, 16, 12, 5)
	_rect(g, 9, 8, 9, 11, 5)
	_rect(g, 17, 8, 17, 11, 5)

	# Weeds — encounter tiles.
	_rect(g, 4, 8, 6, 10, 6)
	_rect(g, 24, 8, 27, 10, 6)
	_rect(g, 24, 20, 27, 22, 6)
	_rect(g, 4, 20, 6, 22, 6)

	# Crates (solid).
	_cell(g, 28, 22, 7)
	_cell(g, 29, 22, 7)
	_cell(g, 28, 21, 7)
	_cell(g, 2, 22, 7)
	_cell(g, 3, 22, 7)

	# Gym clearing (override to open concrete).
	_rect(g, 10, 7, 16, 11, 0)

	return {
		"id": "gridhall",
		"name": "Gridhall",
		"tileset": "res://assets/tiles/gridhall.png",
		"width": W,
		"height": H,
		"tile_size": 16,
		"grid": g,
		"solid": [2, 3, 4, 5, 7],
		"encounter": [6],
		"spawn": [4, 12],
		"portals": [
			{
				"tile": [2, 12],
				"dest_zone": "brinemouth_docks",
				"dest_tile": [4, 12],
			},
			{
				"tile": [30, 12],
				"dest_zone": "saltgrass_marsh",
				"dest_tile": [4, 12],
				"requires": ["gridhall"],
			},
		],
		"npcs": [
			{
				"speaker": "Maren",
				"sprite": "res://assets/chars/npc_maren.png",
				"tile": [13, 9],
				"action": "battle",
				"dialogue": [
					"Welcome to Gridhall. The voltage here does not discriminate.",
					"If your creatures can handle a shockwave, you are welcome to try. The conduits will make sure they feel the difference.",
				],
				"battle": {
					"name": "Gym Leader Maren",
					"badge": "gridhall",
					"team": [
						["sparkmoth", 14],
						["voltrix", 15],
						["flamegolem", 16],
					],
				},
			},
		],
	}


# ---------------------------------------------------------------------------
# Saltgrass Marsh — marsh route (32 x 24)
#   - pine-wall border, silt banks, pools, reeds, driftwood, rock
#   - tall grass (encounter) scattered
#   - back portal -> Gridhall, forward -> Saltgrass Hollow
# ---------------------------------------------------------------------------

func _build_marsh() -> Dictionary:
	const W := 32
	const H := 24
	var g := _blank(W, H, 0) # mud

	# Pine-wall border (solid).
	_rect(g, 0, 0, W - 1, 1, 2)
	_rect(g, 0, 2, 0, H - 1, 2)
	_rect(g, W - 1, 2, W - 1, H - 1, 2)

	# Silt banks (walkable terrain).
	_rect(g, 3, 4, 6, 5, 3)
	_rect(g, 22, 16, 26, 18, 3)

	# Pools (solid).
	_cell(g, 8, 7, 4)
	_cell(g, 20, 9, 4)
	_cell(g, 12, 18, 4)

	# Reeds (walkable).
	_rect(g, 10, 4, 14, 6, 5)
	_rect(g, 16, 14, 20, 16, 5)

	# Driftwood (walkable).
	_cell(g, 4, 14, 6)
	_cell(g, 18, 6, 6)
	_cell(g, 26, 20, 6)

	# Rock (solid).
	_cell(g, 6, 10, 7)
	_cell(g, 24, 12, 7)
	_cell(g, 14, 20, 7)

	# Tall grass — encounter tiles.
	_rect(g, 5, 8, 8, 10, 1)
	_rect(g, 12, 12, 15, 14, 1)
	_rect(g, 22, 18, 25, 20, 1)
	_rect(g, 4, 18, 6, 20, 1)

	return {
		"id": "saltgrass_marsh",
		"name": "Saltgrass Marsh",
		"tileset": "res://assets/tiles/marsh.png",
		"width": W,
		"height": H,
		"tile_size": 16,
		"grid": g,
		"solid": [2, 4, 7],
		"encounter": [1],
		"spawn": [4, 12],
		"portals": [
			{
				"tile": [2, 12],
				"dest_zone": "gridhall",
				"dest_tile": [4, 12],
			},
			{
				"tile": [30, 12],
				"dest_zone": "saltgrass_hollow",
				"dest_tile": [4, 12],
			},
		],
		"npcs": [
			{
				"speaker": "Old Fen",
				"sprite": "res://assets/chars/npc_pell.png",
				"tile": [14, 15],
				"dialogue": [
					"Mind the pools out here — they swallow the unwary.",
					"The tall grass whispers. Most of the time it is just wind, but the old ones say the Hollow listens.",
				],
			},
		],
	}


# ---------------------------------------------------------------------------
# Saltgrass Hollow — Ghost gym, Widow Vell (32 x 24)
#   - pine-wall border, chime clusters, settling mist, wisp lights
#   - tall grass (encounter), rock, silt banks
#   - gym clearing at centre; back portal -> Marsh, no forward (end of slice)
# ---------------------------------------------------------------------------

func _build_hollow() -> Dictionary:
	const W := 32
	const H := 24
	var g := _blank(W, H, 0) # hush floor

	# Pine-wall border (solid).
	_rect(g, 0, 0, W - 1, 1, 1)
	_rect(g, 0, 2, 0, H - 1, 1)
	_rect(g, W - 1, 2, W - 1, H - 1, 1)

	# Chime clusters (solid).
	_cell(g, 5, 6, 2)
	_cell(g, 12, 4, 2)
	_cell(g, 20, 8, 2)
	_cell(g, 26, 14, 2)

	# Settling mist (walkable).
	_rect(g, 8, 10, 12, 12, 3)
	_rect(g, 18, 16, 22, 18, 3)

	# Tall grass — encounter tiles.
	_rect(g, 4, 8, 7, 10, 4)
	_rect(g, 14, 14, 17, 16, 4)
	_rect(g, 24, 6, 27, 8, 4)
	_rect(g, 22, 20, 25, 22, 4)

	# Rock (solid).
	_cell(g, 10, 18, 5)
	_cell(g, 28, 10, 5)
	_cell(g, 6, 20, 5)

	# Wisp lights (solid).
	_cell(g, 16, 6, 6)
	_cell(g, 24, 16, 6)
	_cell(g, 8, 14, 6)

	# Silt banks (walkable).
	_rect(g, 4, 16, 7, 18, 7)
	_rect(g, 26, 20, 28, 22, 7)

	# Gym clearing (override to open hush floor).
	_rect(g, 10, 7, 16, 11, 0)

	return {
		"id": "saltgrass_hollow",
		"name": "Saltgrass Hollow",
		"tileset": "res://assets/tiles/hollow.png",
		"width": W,
		"height": H,
		"tile_size": 16,
		"grid": g,
		"solid": [1, 2, 5, 6],
		"encounter": [4],
		"spawn": [4, 12],
		"portals": [
			{
				"tile": [2, 12],
				"dest_zone": "saltgrass_marsh",
				"dest_tile": [4, 12],
			},
		],
		"npcs": [
			{
				"speaker": "Widow Vell",
				"sprite": "res://assets/chars/npc_vell.png",
				"tile": [13, 9],
				"action": "battle",
				"dialogue": [
					"You have come a long way to find the Hollow. I can hear your heart from here.",
					"The chimes will sing for you. If you survive, you may keep the badge. If you do not… well, the Hollow keeps what it takes.",
				],
				"battle": {
					"name": "Gym Leader Widow Vell",
					"badge": "saltgrass_hollow",
					"team": [
						["hollowkit", 17],
						["hollowphant", 18],
						["oraclesprite", 19],
					],
				},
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
