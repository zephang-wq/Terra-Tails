## gen_zones — deterministic generator for the zone JSON data files.
##
## Builds the tile grids for the M-2 vertical-slice world:
##   Portmery (town hub)
##   Seawall Route (beach with deep-sand encounters)
##   Crestgate Quarry (Rock gym — Garrick)
##   Brinemouth Docks (Water gym — Nessa)
##   Gridhall (Electric gym — Maren)
##   Saltgrass Marsh (marsh route)
##   Saltgrass Hollow (Ghost gym — Widow Vell)
##   Verdmere Grove (Grass gym — Bramble)
##   Brawlgate Den (Fighting gym — Doran)
##   Lucid Spire (Psychic gym — Oria)
##   Wyrmkeep Peak (Dragon gym — Veyra)
##   Tidewright Sanctum (villain boss — The Tidewright)
##   Champion Hall (Elite Four and Champion Valerius)
## and writes them to res://data/zones/.
##
## Run headless:
##   godot --headless --path . --script tools/gen_zones.gd
##
## Tile ids match the 8x2 sheets produced by tools/gen_tiles.gd:
##   portmery:  0 plaza, 1 grass (anim), 2 sand (anim), 3 sea (anim), 4 pier,
##              5 path, 6 building floor, 7 hedge; row 1 (8-15) = anim frames / filler
##   seawall:   0 sand, 1 deep sand (encounter), 2 sea, 3 seawall block,
##              4 dune, 5 rock, 6 house wall, 7 driftwood
##   quarry:    0 grit, 1 path, 2 rock wall, 3 blast dune, 4 blast pit,
##              5 timber beam, 6 weeds (encounter), 7 supply crates
##   docks:     0 sand, 1 sea, 2 pier plank, 3 driftwood crate,
##              4 seawall block, 5 dune, 6 moored boat, 7 deep sand (encounter)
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
	_write("res://data/zones/verdmere_grove.json", _build_verdmere_grove())
	_write("res://data/zones/brawlgate_den.json", _build_brawlgate_den())
	_write("res://data/zones/lucid_spire.json", _build_lucid_spire())
	_write("res://data/zones/wyrmkeep_peak.json", _build_wyrmkeep_peak())
	_write("res://data/zones/tidewright_sanctum.json", _build_tidewright_sanctum())
	_write("res://data/zones/champion_hall.json", _build_champion_hall())
	print(
		"gen_zones: wrote portmery, seawall_route, crestgate_quarry, "
		+ "brinemouth_docks, gridhall, saltgrass_marsh, saltgrass_hollow, "
		+ "verdmere_grove, brawlgate_den, lucid_spire, wyrmkeep_peak, "
		+ "tidewright_sanctum, champion_hall"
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
#   - hedge border, three building floors up top, central plaza, path corridors
#   - beach + sea on the lower right, pier planks reaching out to sea
#   - portal bottom-left -> Seawall Route
# ---------------------------------------------------------------------------

func _build_portmery() -> Dictionary:
	const W := 32
	const H := 24
	var g := _blank(W, H, 1) # meadow base

	# Hedge border (top strip, left and right edges).
	_rect(g, 0, 0, W - 1, 1, 7)
	_rect(g, 0, 2, 0, H - 1, 7)
	_rect(g, W - 1, 2, W - 1, H - 1, 7)

	# Buildings: solid floor rectangles.
	_rect(g, 3, 4, 8, 6, 6)
	_rect(g, 14, 4, 19, 6, 6)
	_rect(g, 24, 4, 29, 6, 6)

	# Central plaza — natural meadow grass (id 1), the same calm ground as the
	# rest of the town, replacing the old busy cobblestone.
	_rect(g, 9, 9, 22, 15, 1)

	# Terrain first, so the roads painted below stay on top of the sand:
	# beach (sand) filling the lower town, up to the waterline.
	_rect(g, 1, 15, W - 2, H - 1, 2)
	# Sea in the lower-right; the waterline runs up the right edge.
	_rect(g, 20, 18, W - 2, H - 1, 3)

	# Connected road network (all id 5 path), drawn last so it reads on top of
	# grass and sand: a main road in front of the three houses, a left road down
	# to the Seawall portal, and the middle road through the plaza to the pier —
	# so every house door and the exit share one route.
	_rect(g, 2, 7, 29, 8, 5)    # main road (horizontal) in front of the houses
	_rect(g, 2, 7, 3, 22, 5)   # left road down to the portal [2,22]
	_rect(g, 15, 7, 16, 9, 5)  # middle road: main road -> plaza
	_rect(g, 15, 15, 16, 18, 5) # middle road: plaza -> beach/pier

	# Pier reaching from the beach out into the sea. Wooden deck on top, with
	# the sea-facing south face (id 12) and east face (id 13) as the pier rim,
	# so it reads as a raised wooden pier, not flat planks.
	_rect(g, 15, 19, 23, 19, 4)   # deck (top row)
	_cell(g, 24, 19, 13)          # east face (right edge)
	_rect(g, 15, 20, 24, 20, 12)  # south face (bottom edge, incl. corner)
	# Dock end: the sand tile at [19,18] sits right at the waterline next to
	# the deck — it should read as wood (the pier reaching the sea), not beach.
	_cell(g, 19, 18, 4)           # deck tile at the dock end (overwrites sand)

	return {
		"id": "portmery",
		"name": "Portmery",
		"props": [
			# Three buildings on the solid building floors (base row 6). The 96px
			# sprites overhang the 6-wide floors by ~1 tile each side — the eaves
			# read as overhang, and _build_props marks the base span solid.
			{"sprite": "res://assets/tiles/props/house.png", "tile": [5, 6], "center": true},
			{"sprite": "res://assets/tiles/props/shop.png", "tile": [16, 6], "center": true},
			{"sprite": "res://assets/tiles/props/cottage.png", "tile": [26, 6], "center": true},
			# Hedge trees in the gaps between the (now taller) house roofs, so
			# canopies don't overlap the gables; base on the solid hedge row.
			{"sprite": "res://assets/tiles/props/tree.png", "tile": [10, 2], "center": true, "solid_w": 1},
			{"sprite": "res://assets/tiles/props/tree.png", "tile": [22, 2], "center": true, "solid_w": 1},
			{"sprite": "res://assets/tiles/props/tree.png", "tile": [0, 4], "center": true, "solid_w": 1},
			{"sprite": "res://assets/tiles/props/tree.png", "tile": [0, 12], "center": true, "solid_w": 1},
			{"sprite": "res://assets/tiles/props/tree.png", "tile": [0, 20], "center": true, "solid_w": 1},
			{"sprite": "res://assets/tiles/props/tree.png", "tile": [31, 4], "center": true, "solid_w": 1},
			{"sprite": "res://assets/tiles/props/tree.png", "tile": [31, 12], "center": true, "solid_w": 1},
			# Beach props at the water's edge: a barrel and a crate of supplies
			# left on the sand below the pier, spread apart (5 cols) so they
			# read as two separate bits of driftwood cargo. Row 21-22, cols
			# 1-19 are the sand strip before the sea at col 20.
			{"sprite": "res://assets/tiles/props/barrel.png", "tile": [14, 21]},
			{"sprite": "res://assets/tiles/props/crate.png", "tile": [19, 22]},
			# FireRed-style red flower clusters on the grass (id 1). 24px-wide
			# sprites, bottom-anchored and centered on their tile (4px overhang
			# each side reads as a leafy tuft). solid_w: 1 marks only the anchor
			# tile solid (same as the trees) — the overhang stays walkable.
			# Positions verified grass (id 1), clear of the building footprints
			# (the 96px house sprites anchored on row 6 overhang ~1 tile per side
			# and rise ~6 tiles, so row-2 spots under cols 2-9 / 13-19 / 22-29
			# land ON the houses — [7,2] and [25,2] moved to [9,3]/[21,3] in the
			# open gaps between buildings), clear of NPCs/spawn/portal.
			{"sprite": "res://assets/tiles/props/flower.png", "tile": [9, 3],  "center": true, "solid_w": 1},
			{"sprite": "res://assets/tiles/props/flower.png", "tile": [21, 3], "center": true, "solid_w": 1},
			{"sprite": "res://assets/tiles/props/flower.png", "tile": [10, 4], "center": true, "solid_w": 1},
			{"sprite": "res://assets/tiles/props/flower.png", "tile": [21, 5], "center": true, "solid_w": 1},
			{"sprite": "res://assets/tiles/props/flower.png", "tile": [11, 10], "center": true, "solid_w": 1},
			{"sprite": "res://assets/tiles/props/flower.png", "tile": [19, 11], "center": true, "solid_w": 1},
			{"sprite": "res://assets/tiles/props/flower.png", "tile": [16, 10], "center": true, "solid_w": 1},
			{"sprite": "res://assets/tiles/props/flower.png", "tile": [10, 13], "center": true, "solid_w": 1},
			{"sprite": "res://assets/tiles/props/flower.png", "tile": [20, 14], "center": true, "solid_w": 1},
			{"sprite": "res://assets/tiles/props/flower.png", "tile": [26, 13], "center": true, "solid_w": 1},
			# White picket fences marking the front-yard line in front of each
			# house: a run along the grass strip (row 9) between the main road
			# (rows 7-8) and the plaza, one per building. Pointed pickets and
			# all-white rails (picket_fence.png) — distinct from the round-topped
			# tan-railed fence.png prop. Anchor tiles verified grass (id 1), off
			# the roads (cols 2-3, 15-16 on row 9), spawn [16,12], portal [2,22]
			# and all flowers; solid_w: 1 marks only the anchor solid so the
			# front road stays fully walkable.
			{"sprite": "res://assets/tiles/props/picket_fence.png", "tile": [6, 9], "center": true, "solid_w": 1},
			{"sprite": "res://assets/tiles/props/picket_fence.png", "tile": [17, 9], "center": true, "solid_w": 1},
			{"sprite": "res://assets/tiles/props/picket_fence.png", "tile": [27, 9], "center": true, "solid_w": 1},
		],
		"tileset": "res://assets/tiles/portmery.png",
		"width": W,
		"height": H,
		"tile_size": 16,
		"grid": g,
		"solid": [3, 6, 7],
		"encounter": [],
		"spawn": [16, 12],
		"backdrop": "res://assets/battle/portmery.png",
		"animated": [1, 2, 3],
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
				"tile": [5, 8],
				"dialogue": [
					"Hi! Welcome to Portmery. The harbor's quiet today.",
					"Take the path west to Seawall Route — the deep sand there is full of wild creatures.",
				],
			},
			{
				"speaker": "Pell",
				"sprite": "res://assets/chars/npc_pell.png",
				"tile": [16, 8],
				"action": "shop",
				"dialogue": [
					"I trade odd bits by the pier. Tidepool shells, mostly.",
					"If you see a Tidepinch foraging in the deep sand by the seawall, don't spook it. It's worth a whole crate of shells.",
				],
			},
			{
				"speaker": "Tess",
				"sprite": "res://assets/chars/npc_tess.png",
				"tile": [26, 8],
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
#   - sand with scattered deep-sand patches (encounter tiles)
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

	# Deep-sand patches (encounter tiles).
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
		"backdrop": "res://assets/battle/seawall.png",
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
					"I watch the tideline here all day. Don't worry — the deep sand is the only spot creatures hide.",
					"Step into the deep sand and you'll meet one. If you lose, you'll wake up back in Portmery with your creatures healed.",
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
		"backdrop": "res://assets/battle/quarry.png",
		"portals": [
			{
				"tile": [2, 12],
				"dest_zone": "seawall_route",
				"dest_tile": [22, 12],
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
#   - driftwood crates, moored boats, dune terrain, deep sand (encounter)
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

	# Pier planks (walkable) reaching into the sea; the sea-facing right rim
	# of each segment is painted as the pier's vertical edge (id 8), so the
	# piers read as wooden structures, not flat metal.
	_rect(g, 18, 8, 24, 9, 2)
	_rect(g, 20, 14, 25, 15, 2)
	_rect(g, 22, 5, 24, 6, 2)
	_rect(g, 25, 8, 25, 9, 8)    # east face, segment 1
	_rect(g, 26, 14, 26, 15, 8)  # east face, segment 2
	_rect(g, 25, 5, 25, 6, 8)    # east face, segment 3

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
		"props": [
			# Pier props: a crate or barrel on each pier segment (goods staged
			# along the dock), plus a crate on the open sand east of the gym
			# clearing. _build_props marks their base tiles solid.
			{"sprite": "res://assets/tiles/props/crate.png", "tile": [23, 9]},
			{"sprite": "res://assets/tiles/props/barrel.png", "tile": [23, 5]},
			{"sprite": "res://assets/tiles/props/barrel.png", "tile": [24, 14]},
			{"sprite": "res://assets/tiles/props/crate.png", "tile": [17, 11]},
		],
		"tileset": "res://assets/tiles/docks.png",
		"width": W,
		"height": H,
		"tile_size": 16,
		"grid": g,
		"solid": [1, 3, 4, 6],
		"encounter": [7],
		"spawn": [4, 12],
		"backdrop": "res://assets/battle/docks.png",
		"portals": [
			{
				"tile": [2, 12],
				"dest_zone": "crestgate_quarry",
				"dest_tile": [28, 12],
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
		"backdrop": "res://assets/battle/gridhall.png",
		"portals": [
			{
				"tile": [2, 12],
				"dest_zone": "brinemouth_docks",
				"dest_tile": [28, 12],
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

	# Foreground vegetation — row 1 of the marsh atlas (ids 8-15). Decorative
	# only: drawn above the player (z=10) and NOT part of `grid`, so it never
	# affects walkability, encounters or portals. Blank cells are the fully
	# transparent tile 8 (never -1, which the fit-sheet test rejects).
	#   9 tree, 10 bush, 11 reed cluster, 12 shrub, 13 rock, 14 driftwood,
	#   15 flower.
	var fg := _blank(W, H, 8) # transparent "no decoration"
	# Corner trees frame the wetland.
	_cell(fg, 2, 2, 9)
	_cell(fg, 29, 2, 9)
	_cell(fg, 2, 21, 9)
	_cell(fg, 29, 21, 9)
	# Edge bushes.
	_cell(fg, 3, 6, 10)
	_cell(fg, 28, 6, 10)
	_cell(fg, 3, 18, 10)
	_cell(fg, 28, 18, 10)
	# Reed clusters hugging the pools and open water.
	_cell(fg, 7, 6, 11)
	_cell(fg, 9, 8, 11)
	_cell(fg, 19, 8, 11)
	_cell(fg, 21, 10, 11)
	_cell(fg, 11, 17, 11)
	_cell(fg, 13, 19, 11)
	# Shrub / grass tufts scattered across the mud.
	_cell(fg, 5, 11, 12)
	_cell(fg, 10, 13, 12)
	_cell(fg, 15, 7, 12)
	_cell(fg, 22, 15, 12)
	_cell(fg, 26, 13, 12)
	_cell(fg, 6, 20, 12)
	_cell(fg, 12, 21, 12)
	_cell(fg, 18, 20, 12)
	_cell(fg, 24, 21, 12)
	# Decorative rocks (distinct from the solid base rocks).
	_cell(fg, 11, 3, 13)
	_cell(fg, 20, 18, 13)
	_cell(fg, 8, 18, 13)
	# Fallen driftwood.
	_cell(fg, 13, 2, 14)
	_cell(fg, 22, 2, 14)
	_cell(fg, 5, 15, 14)
	_cell(fg, 26, 15, 14)
	# Flower beds brighten the clearing.
	_cell(fg, 9, 5, 15)
	_cell(fg, 14, 10, 15)
	_cell(fg, 19, 6, 15)
	_cell(fg, 25, 7, 15)
	_cell(fg, 7, 14, 15)
	_cell(fg, 12, 8, 15)
	_cell(fg, 16, 19, 15)
	_cell(fg, 21, 11, 15)

	return {
		"id": "saltgrass_marsh",
		"name": "Saltgrass Marsh",
		"props": [
			# Pine-wall border trees (base on the solid pine-wall id 2). Kept off
			# the existing foreground corner trees [2,2]/[29,2]/[2,21]/[29,21]
			# and the portal tiles [2,12]/[30,12].
			{"sprite": "res://assets/tiles/props/tree.png", "tile": [5, 2], "center": true, "solid_w": 1},
			{"sprite": "res://assets/tiles/props/tree.png", "tile": [9, 2], "center": true, "solid_w": 1},
			{"sprite": "res://assets/tiles/props/tree.png", "tile": [13, 2], "center": true, "solid_w": 1},
			{"sprite": "res://assets/tiles/props/tree.png", "tile": [17, 2], "center": true, "solid_w": 1},
			{"sprite": "res://assets/tiles/props/tree.png", "tile": [21, 2], "center": true, "solid_w": 1},
			{"sprite": "res://assets/tiles/props/tree.png", "tile": [25, 2], "center": true, "solid_w": 1},
			{"sprite": "res://assets/tiles/props/tree.png", "tile": [0, 4], "center": true, "solid_w": 1},
			{"sprite": "res://assets/tiles/props/tree.png", "tile": [0, 8], "center": true, "solid_w": 1},
			{"sprite": "res://assets/tiles/props/tree.png", "tile": [0, 16], "center": true, "solid_w": 1},
			{"sprite": "res://assets/tiles/props/tree.png", "tile": [0, 20], "center": true, "solid_w": 1},
			{"sprite": "res://assets/tiles/props/tree.png", "tile": [31, 4], "center": true, "solid_w": 1},
			{"sprite": "res://assets/tiles/props/tree.png", "tile": [31, 8], "center": true, "solid_w": 1},
			{"sprite": "res://assets/tiles/props/tree.png", "tile": [31, 16], "center": true, "solid_w": 1},
			{"sprite": "res://assets/tiles/props/tree.png", "tile": [31, 20], "center": true, "solid_w": 1},
			# Apple trees in the open mud clearings — the marsh's only broadleaf
			# trees (apple_tree.png: rounded crown, red fruit) against the
			# conical pine wall. Anchors verified walkable mud (id 0), clear of
			# solid pools (id 4) / rocks (id 7) / silt (id 3), the tall-grass
			# encounter rects, spawn [4,12], portals [2,12]/[30,12], Old Fen
			# [14,15] and every border tree (>=7 tiles away).
			{"sprite": "res://assets/tiles/props/apple_tree.png", "tile": [17, 10], "center": true, "solid_w": 1},
			{"sprite": "res://assets/tiles/props/apple_tree.png", "tile": [9, 17], "center": true, "solid_w": 1},
			{"sprite": "res://assets/tiles/props/apple_tree.png", "tile": [26, 9], "center": true, "solid_w": 1},
		],
		"tileset": "res://assets/tiles/marsh.png",
		"width": W,
		"height": H,
		"tile_size": 16,
		"grid": g,
		"solid": [2, 4, 7],
		"encounter": [1],
		"foreground": fg,
		"spawn": [4, 12],
		"backdrop": "res://assets/battle/marsh.png",
		"portals": [
			{
				"tile": [2, 12],
				"dest_zone": "gridhall",
				"dest_tile": [28, 12],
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
		"props": [
			# Forest wall framing the Hollow (base on the solid pine-wall id 1).
			# Kept off the portal tiles [2,12]/[30,12] and the gym clearing.
			{"sprite": "res://assets/tiles/props/tree.png", "tile": [1, 2], "center": true, "solid_w": 1},
			{"sprite": "res://assets/tiles/props/tree.png", "tile": [5, 2], "center": true, "solid_w": 1},
			{"sprite": "res://assets/tiles/props/tree.png", "tile": [9, 2], "center": true, "solid_w": 1},
			{"sprite": "res://assets/tiles/props/tree.png", "tile": [13, 2], "center": true, "solid_w": 1},
			{"sprite": "res://assets/tiles/props/tree.png", "tile": [17, 2], "center": true, "solid_w": 1},
			{"sprite": "res://assets/tiles/props/tree.png", "tile": [21, 2], "center": true, "solid_w": 1},
			{"sprite": "res://assets/tiles/props/tree.png", "tile": [25, 2], "center": true, "solid_w": 1},
			{"sprite": "res://assets/tiles/props/tree.png", "tile": [29, 2], "center": true, "solid_w": 1},
			{"sprite": "res://assets/tiles/props/tree.png", "tile": [0, 4], "center": true, "solid_w": 1},
			{"sprite": "res://assets/tiles/props/tree.png", "tile": [0, 8], "center": true, "solid_w": 1},
			{"sprite": "res://assets/tiles/props/tree.png", "tile": [0, 16], "center": true, "solid_w": 1},
			{"sprite": "res://assets/tiles/props/tree.png", "tile": [0, 20], "center": true, "solid_w": 1},
			{"sprite": "res://assets/tiles/props/tree.png", "tile": [31, 4], "center": true, "solid_w": 1},
			{"sprite": "res://assets/tiles/props/tree.png", "tile": [31, 8], "center": true, "solid_w": 1},
			{"sprite": "res://assets/tiles/props/tree.png", "tile": [31, 16], "center": true, "solid_w": 1},
			{"sprite": "res://assets/tiles/props/tree.png", "tile": [31, 20], "center": true, "solid_w": 1},
		],
		"tileset": "res://assets/tiles/hollow.png",
		"width": W,
		"height": H,
		"tile_size": 16,
		"grid": g,
		"solid": [1, 2, 5, 6],
		"encounter": [4],
		"spawn": [4, 12],
		"backdrop": "res://assets/battle/hollow.png",
		"portals": [
			{
				"tile": [2, 12],
				"dest_zone": "saltgrass_marsh",
				"dest_tile": [28, 12],
			},
			{
				"tile": [30, 12],
				"dest_zone": "verdmere_grove",
				"dest_tile": [4, 12],
				"requires": ["saltgrass_hollow"],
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
# Verdmere Grove — Grass gym, Bramble (32 x 24)
#   - reed-wood border, mossy banks and dead thicket (solid), marsh weeds
#   - gym clearing at centre; back portal -> Hollow, forward -> Brawlgate
# ---------------------------------------------------------------------------

func _build_verdmere_grove() -> Dictionary:
	const W := 32
	const H := 24
	var g := _blank(W, H, 0) # mossy floor

	# Reed-wood border (solid).
	_rect(g, 0, 0, W - 1, 1, 2)
	_rect(g, 0, 2, 0, H - 1, 2)
	_rect(g, W - 1, 2, W - 1, H - 1, 2)

	# Mossy banks (solid).
	_cell(g, 6, 5, 4)
	_cell(g, 9, 6, 4)
	_cell(g, 25, 17, 4)
	_cell(g, 27, 18, 4)
	_cell(g, 20, 20, 4)

	# Dead thicket (solid).
	_cell(g, 4, 16, 7)
	_cell(g, 5, 17, 7)
	_cell(g, 12, 19, 7)
	_cell(g, 24, 5, 7)
	_cell(g, 29, 21, 7)

	# Marsh weeds — encounter tiles.
	_rect(g, 6, 8, 9, 10, 1)
	_rect(g, 22, 4, 25, 6, 1)
	_rect(g, 23, 19, 26, 21, 1)
	_rect(g, 4, 17, 7, 19, 1)

	# Gym clearing (override to open mossy floor).
	_rect(g, 10, 7, 16, 11, 0)

	return {
		"id": "verdmere_grove",
		"name": "Verdmere Grove",
		"tileset": "res://assets/tiles/marsh.png",
		"width": W,
		"height": H,
		"tile_size": 16,
		"grid": g,
		"solid": [2, 4, 7],
		"encounter": [1],
		"spawn": [4, 12],
		"backdrop": "res://assets/battle/verdmere_grove.png",
		"portals": [
			{
				"tile": [2, 12],
				"dest_zone": "saltgrass_hollow",
				"dest_tile": [28, 12],
			},
			{
				"tile": [30, 12],
				"dest_zone": "brawlgate_den",
				"dest_tile": [4, 12],
				"requires": ["verdmere_grove"],
			},
		],
		"npcs": [
			{
				"speaker": "Bramble",
				"sprite": "res://assets/chars/npc_bramble.png",
				"tile": [13, 9],
				"action": "battle",
				"dialogue": [
					"The grove grows where it is fed. I have fed mine for thirty years, and I do not share.",
					"Bring me a battle worth rooting for, and the Verdmere badge is yours. Bring me less, and the roots take you in.",
				],
				"battle": {
					"name": "Gym Leader Bramble",
					"badge": "verdmere_grove",
					"team": [
						["budlet", 21],
						["marshwisp", 22],
						["reedstallion", 23],
					],
				},
			},
		],
	}


# ---------------------------------------------------------------------------
# Brawlgate Den — Fighting gym, Doran (32 x 24)
#   - timber-beam border, training dunes, heavy pits, spar posts
#   - gym clearing at centre; back portal -> Grove, forward -> Lucid Spire
# ---------------------------------------------------------------------------

func _build_brawlgate_den() -> Dictionary:
	const W := 32
	const H := 24
	var g := _blank(W, H, 0) # packed earth

	# Timber-beam border (solid).
	_rect(g, 0, 0, W - 1, 1, 5)
	_rect(g, 0, 2, 0, H - 1, 5)
	_rect(g, W - 1, 2, W - 1, H - 1, 5)

	# Training dunes (solid).
	_rect(g, 3, 4, 6, 5, 2)
	_rect(g, 24, 16, 28, 17, 2)
	_rect(g, 18, 18, 21, 19, 2)

	# Heavy pits (solid).
	_cell(g, 8, 6, 4)
	_cell(g, 22, 8, 4)
	_cell(g, 12, 20, 4)
	_cell(g, 27, 14, 4)

	# Spar posts (solid).
	_cell(g, 5, 14, 7)
	_cell(g, 10, 16, 7)
	_cell(g, 20, 5, 7)
	_cell(g, 26, 10, 7)
	_cell(g, 15, 19, 7)

	# Spar-ring weeds — encounter tiles.
	_rect(g, 6, 8, 9, 10, 6)
	_rect(g, 22, 4, 25, 6, 6)
	_rect(g, 24, 19, 27, 21, 6)
	_rect(g, 4, 18, 7, 20, 6)

	# Gym clearing (override to open packed earth).
	_rect(g, 10, 7, 16, 11, 0)

	return {
		"id": "brawlgate_den",
		"name": "Brawlgate Den",
		"tileset": "res://assets/tiles/quarry.png",
		"width": W,
		"height": H,
		"tile_size": 16,
		"grid": g,
		"solid": [2, 4, 5, 7],
		"encounter": [6],
		"spawn": [4, 12],
		"backdrop": "res://assets/battle/brawlgate_den.png",
		"portals": [
			{
				"tile": [2, 12],
				"dest_zone": "verdmere_grove",
				"dest_tile": [28, 12],
			},
			{
				"tile": [30, 12],
				"dest_zone": "lucid_spire",
				"dest_tile": [4, 12],
				"requires": ["brawlgate_den"],
			},
		],
		"npcs": [
			{
				"speaker": "Doran",
				"sprite": "res://assets/chars/npc_doran.png",
				"tile": [13, 9],
				"action": "battle",
				"dialogue": [
					"Talk is free. Knuckles are earned. Show me which one you came with.",
					"Every fighter in this den learned the same lesson the hard way: the second round is where you find out who you really are.",
				],
				"battle": {
					"name": "Gym Leader Doran",
					"badge": "brawlgate_den",
					"team": [
						["fistpup", 24],
						["warbrute", 25],
						["brawlgate", 26],
					],
				},
			},
		],
	}


# ---------------------------------------------------------------------------
# Lucid Spire — Psychic gym, Oria (32 x 24)
#   - gridstone border, drift plates, anchor blocks, thought-lattices
#   - gym clearing at centre; back portal -> Den, forward -> Wyrmkeep Peak
# ---------------------------------------------------------------------------

func _build_lucid_spire() -> Dictionary:
	const W := 32
	const H := 24
	var g := _blank(W, H, 0) # polished gridstone

	# Gridstone border (solid).
	_rect(g, 0, 0, W - 1, 1, 2)
	_rect(g, 0, 2, 0, H - 1, 2)
	_rect(g, W - 1, 2, W - 1, H - 1, 2)

	# Drift plates (solid).
	_rect(g, 3, 4, 6, 5, 4)
	_rect(g, 24, 16, 28, 17, 4)
	_rect(g, 18, 18, 21, 19, 4)

	# Anchor blocks (solid).
	_cell(g, 8, 6, 5)
	_cell(g, 22, 8, 5)
	_cell(g, 12, 20, 5)
	_cell(g, 27, 14, 5)

	# Thought-lattices (solid).
	_cell(g, 5, 14, 7)
	_cell(g, 10, 16, 7)
	_cell(g, 20, 5, 7)
	_cell(g, 26, 10, 7)
	_cell(g, 15, 19, 7)

	# Mind-field weeds — encounter tiles.
	_rect(g, 6, 8, 9, 10, 6)
	_rect(g, 22, 4, 25, 6, 6)
	_rect(g, 24, 19, 27, 21, 6)
	_rect(g, 4, 18, 7, 20, 6)

	# Gym clearing (override to open gridstone).
	_rect(g, 10, 7, 16, 11, 0)

	return {
		"id": "lucid_spire",
		"name": "Lucid Spire",
		"tileset": "res://assets/tiles/gridhall.png",
		"width": W,
		"height": H,
		"tile_size": 16,
		"grid": g,
		"solid": [2, 4, 5, 7],
		"encounter": [6],
		"spawn": [4, 12],
		"backdrop": "res://assets/battle/lucid_spire.png",
		"portals": [
			{
				"tile": [2, 12],
				"dest_zone": "brawlgate_den",
				"dest_tile": [28, 12],
			},
			{
				"tile": [30, 12],
				"dest_zone": "wyrmkeep_peak",
				"dest_tile": [4, 12],
				"requires": ["lucid_spire"],
			},
		],
		"npcs": [
			{
				"speaker": "Oria",
				"sprite": "res://assets/chars/npc_oria.png",
				"tile": [13, 9],
				"action": "battle",
				"dialogue": [
					"I have read a thousand minds in this spire. Yours is the first that surprises me. Continue.",
					"Do not fight what you see. Fight what you understand — that is where the Lucid badge lives.",
				],
				"battle": {
					"name": "Gym Leader Oria",
					"badge": "lucid_spire",
					"team": [
						["mindsprite", 27],
						["mindstone", 28],
						["psychelot", 29],
					],
				},
			},
		],
	}


# ---------------------------------------------------------------------------
# Wyrmkeep Peak — Dragon gym, Veyra (32 x 24)
#   - hush-glass border, ridge shards, wisp anchors, wind combs
#   - gym clearing at centre; back portal -> Spire, forward -> Sanctum
# ---------------------------------------------------------------------------

func _build_wyrmkeep_peak() -> Dictionary:
	const W := 32
	const H := 24
	var g := _blank(W, H, 0) # wind-scoured glass

	# Hush-glass border (solid).
	_rect(g, 0, 0, W - 1, 1, 1)
	_rect(g, 0, 2, 0, H - 1, 1)
	_rect(g, W - 1, 2, W - 1, H - 1, 1)

	# Ridge shards (solid).
	_rect(g, 3, 4, 6, 5, 2)
	_rect(g, 24, 16, 28, 17, 2)
	_rect(g, 18, 18, 21, 19, 2)

	# Wisp anchors (solid).
	_cell(g, 8, 6, 5)
	_cell(g, 22, 8, 5)
	_cell(g, 12, 20, 5)
	_cell(g, 27, 14, 5)

	# Wind combs (solid).
	_cell(g, 5, 14, 6)
	_cell(g, 10, 16, 6)
	_cell(g, 20, 5, 6)
	_cell(g, 26, 10, 6)
	_cell(g, 15, 19, 6)

	# Storm-wake weeds — encounter tiles.
	_rect(g, 6, 8, 9, 10, 4)
	_rect(g, 22, 4, 25, 6, 4)
	_rect(g, 24, 19, 27, 21, 4)
	_rect(g, 4, 18, 7, 20, 4)

	# Gym clearing (override to open glass floor).
	_rect(g, 10, 7, 16, 11, 0)

	return {
		"id": "wyrmkeep_peak",
		"name": "Wyrmkeep Peak",
		"tileset": "res://assets/tiles/hollow.png",
		"width": W,
		"height": H,
		"tile_size": 16,
		"grid": g,
		"solid": [1, 2, 5, 6],
		"encounter": [4],
		"spawn": [4, 12],
		"backdrop": "res://assets/battle/wyrmkeep_peak.png",
		"portals": [
			{
				"tile": [2, 12],
				"dest_zone": "lucid_spire",
				"dest_tile": [28, 12],
			},
			{
				"tile": [30, 12],
				"dest_zone": "tidewright_sanctum",
				"dest_tile": [4, 12],
				"requires": ["wyrmkeep_peak"],
			},
		],
		"npcs": [
			{
				"speaker": "Veyra",
				"sprite": "res://assets/chars/npc_veyra.png",
				"tile": [13, 9],
				"action": "battle",
				"dialogue": [
					"The peak keeps its own counsel. I have climbed it once; I do not expect you to understand it twice.",
					"Fly with me, or do not fly at all. Halfwing creatures have no place on the Wyrmkeep.",
				],
				"battle": {
					"name": "Gym Leader Veyra",
					"badge": "wyrmkeep_peak",
					"team": [
						["wyrmkit", 30],
						["skybellow", 31],
						["skywyrm", 32],
					],
				},
			},
		],
	}


# ---------------------------------------------------------------------------
# Tidewright Sanctum — villain boss, The Tidewright (32 x 24)
#   - seawall border, drowned piers, anchor chains, brine pools
#   - arena at centre; back portal -> Peak, forward -> Champion Hall
# ---------------------------------------------------------------------------

func _build_tidewright_sanctum() -> Dictionary:
	const W := 32
	const H := 24
	var g := _blank(W, H, 0) # drowned stone

	# Seawall border (solid).
	_rect(g, 0, 0, W - 1, 1, 3)
	_rect(g, 0, 2, 0, H - 1, 3)
	_rect(g, W - 1, 2, W - 1, H - 1, 3)

	# Drowned piers (solid).
	_rect(g, 3, 4, 6, 5, 2)
	_rect(g, 24, 16, 28, 17, 2)
	_rect(g, 18, 18, 21, 19, 2)

	# Anchor chains (solid).
	_cell(g, 8, 6, 5)
	_cell(g, 22, 8, 5)
	_cell(g, 12, 20, 5)
	_cell(g, 27, 14, 5)

	# Brine pools (solid).
	_cell(g, 5, 14, 6)
	_cell(g, 10, 16, 6)
	_cell(g, 20, 5, 6)
	_cell(g, 26, 10, 6)
	_cell(g, 15, 19, 6)

	# Undertow weeds — encounter tiles.
	_rect(g, 6, 8, 9, 10, 1)
	_rect(g, 22, 4, 25, 6, 1)
	_rect(g, 24, 19, 27, 21, 1)
	_rect(g, 4, 18, 7, 20, 1)

	# Arena (override to open drowned stone).
	_rect(g, 10, 7, 16, 11, 0)

	return {
		"id": "tidewright_sanctum",
		"name": "Tidewright Sanctum",
		"tileset": "res://assets/tiles/seawall.png",
		"width": W,
		"height": H,
		"tile_size": 16,
		"grid": g,
		"solid": [2, 3, 5, 6, 7],
		"encounter": [1],
		"spawn": [4, 12],
		"portals": [
			{
				"tile": [2, 12],
				"dest_zone": "wyrmkeep_peak",
				"dest_tile": [28, 12],
			},
			{
				"tile": [30, 12],
				"dest_zone": "champion_hall",
				"dest_tile": [4, 12],
				"requires": ["tidewright_sanctum"],
			},
		],
		"npcs": [
			{
				"speaker": "The Tidewright",
				"sprite": "res://assets/chars/npc_vell.png",
				"tile": [13, 9],
				"action": "battle",
				"dialogue": [
					"So the Undertow's tide carried you all the way to me. The sea always collects what is owed.",
					"Brine, trench, shield — you will drown in the deep, and Crestport will forget the sky. This ends under my water.",
				],
				"battle": {
					"name": "The Tidewright",
					"badge": "tidewright_sanctum",
					"team": [
						["tidepinch", 34],
						["brinemite", 35],
						["trenchmaw", 36],
						["brineshield", 38],
					],
				},
			},
		],
	}


# ---------------------------------------------------------------------------
# Champion Hall — Elite Four and Champion Valerius (32 x 24)
#   - portmery stone border, pillars, banners, trophy plinths
#   - five re-fightable battles; terminus, back portal only (ungated)
# ---------------------------------------------------------------------------

func _build_champion_hall() -> Dictionary:
	const W := 32
	const H := 24
	var g := _blank(W, H, 0) # hall stone

	# Portmery stone border (solid).
	_rect(g, 0, 0, W - 1, 1, 3)
	_rect(g, 0, 2, 0, H - 1, 3)
	_rect(g, W - 1, 2, W - 1, H - 1, 3)

	# Pillars (solid).
	_cell(g, 6, 5, 4)
	_cell(g, 25, 5, 4)
	_cell(g, 6, 18, 4)
	_cell(g, 25, 18, 4)
	_cell(g, 4, 10, 4)
	_cell(g, 27, 10, 4)

	# Banners (solid).
	_cell(g, 10, 4, 5)
	_cell(g, 16, 4, 5)
	_cell(g, 21, 4, 5)
	_cell(g, 10, 20, 5)
	_cell(g, 16, 20, 5)
	_cell(g, 21, 20, 5)

	# Trophy plinths (solid).
	_cell(g, 8, 13, 6)
	_cell(g, 23, 13, 6)
	_cell(g, 13, 16, 6)
	_cell(g, 18, 16, 6)

	# Battle floor (override to open hall stone).
	_rect(g, 8, 7, 23, 15, 0)

	return {
		"id": "champion_hall",
		"name": "Champion Hall",
		"tileset": "res://assets/tiles/portmery.png",
		"width": W,
		"height": H,
		"tile_size": 16,
		"grid": g,
		"solid": [3, 4, 5, 6],
		"encounter": [],
		"spawn": [4, 12],
		"portals": [
			{
				"tile": [2, 12],
				"dest_zone": "tidewright_sanctum",
				"dest_tile": [28, 12],
			},
		],
		"npcs": [
			{
				"speaker": "Orrin",
				"sprite": "res://assets/chars/npc_nessa.png",
				"tile": [10, 8],
				"action": "battle",
				"dialogue": [
					"Rock does not rage, it simply outlasts. Let us see what you outlast.",
				],
				"battle": {
					"name": "Elite Four Orrin",
					"team": [
						["quarrylith", 38],
						["duneclaw", 39],
						["boulderhorn", 41],
					],
				},
			},
			{
				"speaker": "Sable",
				"sprite": "res://assets/chars/npc_maren.png",
				"tile": [16, 8],
				"action": "battle",
				"dialogue": [
					"The dark is patient. I suspect you are not. We shall find out who was.",
				],
				"battle": {
					"name": "Elite Four Sable",
					"team": [
						["gloomkit", 39],
						["saltvenom", 40],
						["umbrahowl", 42],
					],
				},
			},
			{
				"speaker": "Piper",
				"sprite": "res://assets/chars/npc_pell.png",
				"tile": [10, 13],
				"action": "battle",
				"dialogue": [
					"The wind remembers every bird that ever doubted itself. Fly well.",
				],
				"battle": {
					"name": "Elite Four Piper",
					"team": [
						["peckling", 39],
						["galewings", 40],
						["galecrest", 42],
					],
				},
			},
			{
				"speaker": "Yara",
				"sprite": "res://assets/chars/npc_nessa.png",
				"tile": [16, 13],
				"action": "battle",
				"dialogue": [
					"The tide has been waiting for you longer than you have been waiting for it.",
				],
				"battle": {
					"name": "Elite Four Yara",
					"team": [
						["kelpfin", 39],
						["reefmaw", 40],
						["trenchmaw", 42],
					],
				},
			},
			{
				"speaker": "Valerius",
				"sprite": "res://assets/chars/npc_vell.png",
				"tile": [13, 15],
				"action": "battle",
				"dialogue": [
					"Four gates, one champion. You have earned every step that brought you to this floor.",
					"Give me your all — I will give you a memory worth keeping. Go.",
				],
				"battle": {
					"name": "Champion Valerius",
					"team": [
						["cinderpup", 44],
						["galecrest", 45],
						["psychelot", 45],
						["drakewing", 46],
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
