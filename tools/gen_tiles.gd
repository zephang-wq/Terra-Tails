## gen_tiles.gd — one-shot placeholder tile + character sprite generator.
##
## Run with:  godot --headless --path <project> --script tools/gen_tiles.gd
##
## Generates (deterministic, palette-locked per docs/STYLE.md):
##   res://assets/tiles/portmery.png   8x2 grid of 16x16 tiles (128x32)
##   res://assets/tiles/seawall.png    8x2 grid of 16x16 tiles (128x32)
##   res://assets/tiles/quarry.png     Crestgate Quarry biome sheet
##   res://assets/tiles/docks.png      Brinemouth Docks biome sheet
##   res://assets/tiles/gridhall.png   Gridhall biome sheet
##   res://assets/tiles/marsh.png      Saltgrass Marsh biome sheet
##   res://assets/tiles/hollow.png     Saltgrass Hollow biome sheet
##   res://assets/chars/player.png     4x2 grid of 16x32 frames, 8 directions
##   res://assets/chars/npc_*.png      ditto (mara, pell, tess,
##                                     garrick, nessa, maren, vell)
##   res://assets/chars/npc_bramble.png ditto (Verdmere grass leader)
##   res://assets/chars/npc_doran.png   ditto (Brawlgate fighting leader)
##
## Frame order (shared with scripts/world/player_body.gd):
##   0 down, 1 down-right, 2 right, 3 up-right, 4 up, 5 up-left, 6 left, 7 down-left
extends SceneTree


const T := 16
const COLS := 8
const ROWS := 2
const OUT := "res://assets/tiles/"
const CHAR_OUT := "res://assets/chars/"

# --- 24-color palette (docs/STYLE.md), resolved at runtime ---
var INK: Color
var SLATE: Color
var CONCRETE: Color
var MIST: Color
var CHALK: Color
var SNOW: Color
var ABYSS: Color
var TIDE: Color
var LAGOON: Color
var FOAM: Color
var DUNE: Color
var SAND: Color
var SHELL: Color
var PINE: Color
var MOSS: Color
var MEADOW: Color
var SPROUT: Color
var STEEL: Color
var IRON: Color
var ALLOY: Color
var RUST: Color
var FIRE: Color
var SPARK: Color
var GHOST: Color


func _init_palette() -> void:
	INK = Color.html("14161F")
	SLATE = Color.html("2A2D3E")
	CONCRETE = Color.html("6B7280")
	MIST = Color.html("9AA3B2")
	CHALK = Color.html("D7DDE6")
	SNOW = Color.html("F2F4F8")
	ABYSS = Color.html("123A5C")
	TIDE = Color.html("2A6F97")
	LAGOON = Color.html("53A3B8")
	FOAM = Color.html("BFE3E0")
	DUNE = Color.html("C9A86A")
	SAND = Color.html("E3C98F")
	SHELL = Color.html("F0DDB0")
	PINE = Color.html("2F5D3A")
	MOSS = Color.html("4A7C48")
	MEADOW = Color.html("7FAE60")
	SPROUT = Color.html("A8C97E")
	STEEL = Color.html("3D4451")
	IRON = Color.html("5C6675")
	ALLOY = Color.html("8B95A5")
	RUST = Color.html("A4552F")
	FIRE = Color.html("E2574C")
	SPARK = Color.html("F2C14E")
	GHOST = Color.html("7A6C9E")


func _initialize() -> void:
	_init_palette()
	var ok := true
	for f in [
		[OUT + "portmery.png", _make_portmery()],
		[OUT + "seawall.png", _make_seawall()],
		[OUT + "quarry.png", _make_quarry()],
		[OUT + "docks.png", _make_docks()],
		[OUT + "gridhall.png", _make_gridhall()],
		[OUT + "marsh.png", _make_marsh()],
		[OUT + "hollow.png", _make_hollow()],
		# _make_char(shirt, hair, pants, hat_color, hat_on) -- each character
		# gets a distinct outfit (shirt / hair / pants / optional cap) so the
		# rival, gym leaders and champion read differently at a glance.
		[CHAR_OUT + "player.png", _make_char(TIDE, SLATE, PINE, CHALK, true)],
		[CHAR_OUT + "npc_mara.png", _make_char(FIRE, SNOW, SLATE, INK, false)],
		[CHAR_OUT + "npc_pell.png", _make_char(SNOW, CHALK, STEEL, INK, false)],
		[CHAR_OUT + "npc_tess.png", _make_char(SPARK, RUST, SLATE, INK, false)],
		[CHAR_OUT + "npc_garrick.png", _make_char(DUNE, GHOST, STEEL, CONCRETE, true)],
		[CHAR_OUT + "npc_nessa.png", _make_char(TIDE, SNOW, ABYSS, INK, false)],
		[CHAR_OUT + "npc_maren.png", _make_char(MEADOW, CHALK, PINE, SNOW, true)],
		[CHAR_OUT + "npc_vell.png", _make_char(GHOST, SNOW, SLATE, INK, false)],
		[CHAR_OUT + "npc_bramble.png", _make_char(MOSS, RUST, DUNE, INK, false)],
		[CHAR_OUT + "npc_doran.png", _make_char(IRON, GHOST, SLATE, RUST, true)],
		[CHAR_OUT + "npc_oria.png", _make_char(FOAM, SNOW, TIDE, INK, false)],
		[CHAR_OUT + "npc_veyra.png", _make_char(STEEL, CHALK, ABYSS, GHOST, true)],
	]:
		var path: String = f[0]
		var img: Image = f[1]
		var expected_w := COLS * T if path.begins_with(OUT) else 4 * T
		# Characters are 4 columns x 2 rows of 16x32 frames -> 64x64 sheet.
		var expected_h := ROWS * T if path.begins_with(OUT) else 4 * T
		if img.get_width() != expected_w or img.get_height() != expected_h:
			push_error("gen_tiles: %s is %dx%d, expected %dx%d" % [path, img.get_width(), img.get_height(), expected_w, expected_h])
			ok = false
			continue
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
		var err := img.save_png(path)
		if err != OK:
			push_error("gen_tiles: failed saving %s (err %d)" % [path, err])
			ok = false
			continue
		if not FileAccess.file_exists(path):
			push_error("gen_tiles: file missing after save: %s" % path)
			ok = false
			continue
		print("gen_tiles: wrote %s (%dx%d)" % [path, img.get_width(), img.get_height()])
	quit(0 if ok else 1)


# ---------- tile sheets ----------

## Portmery atlas: row 0 = 0 plaza, 1 grass, 2 sand, 3 sea, 4 pier deck,
## 5 path, 6 building floor, 7 hedge; row 1 = 8 frame-2 of 0 (copy),
## 9-11 frame-2 of 1-3, 12 pier deck edge (south face), 13 pier deck edge
## (east face), 14-15 copies of 6-7.
## Most grids are dumped 1:1 from the shipped W1 asset (commit 3fc5777); the
## sea tiles (3 + frame-2 11) were re-touched to add a dark top rim + ripples.
func _make_portmery() -> Image:
	var img := Image.create(COLS * T, ROWS * T, false, Image.FORMAT_RGBA8)
	_place(img, 0, _grid([
		"cccscccscccscccs",
		"cmmsccwscccscccs",
		"ccwscmcsmccsmccs",
		"sssssssssssswsss",
		"cccscccsccmscccs",
		"cmcscccscccscccs",
		"cccsccmscccscccs",
		"ssswssssssssSsss",
		"cccscccsSccscccs",
		"cccsmccwcScscccs",
		"ccmscccscccscccs",
		"sssssssssssSssws",
		"cccscccsccSscccs",
		"cccmcccscwcscScs",
		"cccsccSscccsccSs",
		"ssssssssssssssss",
	]))
	_place(img, 1, _grid([
		"MMMMMMMMMMMMMMMM",
		"MrMMMrMoMMrMMroM",
		"MMrrMMMMrMMMoMMM",
		"oMrMoMrMMMMrMMMM",
		"MMrMMMMrMMMMMoMM",
		"MMMMrMMMMrMMMMMM",
		"MMMMMoMMMrMMrMMM",
		"MrMMMMMMMroMMMMo",
		"MMMMMMMMMrMMMMMM",
		"MMoMMMMMoMMoMMMM",
		"MMMMMMMMMMMMMPMM",
		"MMMMMMMMMPMMMMMM",
		"MMMMMMMPMMMPMMMP",
		"MMMMMMMMPMMMMMPM",
		"MMMMMMMMMMPMPPMM",
		"MMMMMMMMMMMMMMMM",
	]))
	_place(img, 2, _grid([
		"nnnnnnnnnnnnnnnn",
		"nhnnhnnnnhnnnnnn",
		"nnhnnnnhnnnnnnnn",
		"nnnnnhnnnnnnnnnn",
		"nnnhnnnnhnnnnnnn",
		"nnnnnnhnnnnnnnnn",
		"nhnhhhnnnnhnnnnn",
		"nnnnnnnnhhhnnnnn",
		"nnhnnnnnnnnnnnnn",
		"nnnnnnnnndnnnnnn",
		"nnnnnnnnnnndnnnn",
		"nnnnnnnnnnnnndnd",
		"nnnnnnnndnnnnndn",
		"nnnnnnnnnndndnnn",
		"nnnnnnndnnnnndnn",
		"nnnnnnnnnnndnndn",
	]))
	_place(img, 3, _grid([
		"AAAAAAAAAAAAAAAA",
		"AAAlllllllllllAA",
		"tttttttttttttttt",
		"tttttttttffffttt",
		"tttttttttttttttt",
		"ttlllllllllllltt",
		"tttttttttttttttt",
		"tttttttttttttttt",
		"ttttfffftttttttt",
		"tttttttttttttttt",
		"ttlllllllllllltt",
		"tttttttttttttttt",
		"tttttttttttttttt",
		"ttttttttttfffftt",
		"tttttttttttttttt",
		"tttttttttttttttt",
	]))
	_place(img, 4, _grid([
		"dddRnnnRdddRnnnn",
		"dddRnnnRdddRnnnn",
		"dndRnnnRdndRnnnn",
		"dddRnhnRdddRnnnn",
		"dddRnnnRdddRndnn",
		"dndRnnnRdndRnnnn",
		"dddRnnnRdddRnnnn",
		"dddRndnRdddRnhnn",
		"dddRnhnRdddRnndn",
		"dndRnnnRdndRnnnn",
		"dddRnnnRdddRnnnn",
		"dddRnnnRdddRnhnn",
		"dddRnhnRdddRnndn",
		"dndRnndRdndRnnnn",
		"dddRnnnRddddnnnn",
		"dddRnnnRdddRnnnn",
	]))
	_place(img, 5, _grid([
		"dddddddddddddddd",
		"ddddndddddddddnd",
		"dnddddcdddnddddd",
		"dddddddndddddddd",
		"dddhddhdddddnddc",
		"dcdddddddddhdddd",
		"ddnddddddnddddhd",
		"dddddndddddddndd",
		"ddddddddhddndddd",
		"ddddcddddddddhdd",
		"dnddddddddndcddd",
		"ddcdddnddddddddh",
		"dddddhdcddddddnd",
		"dddndddddhdddddd",
		"ddhdddddndcdnddd",
		"dddddddddddddddd",
	]))
	_place(img, 6, _grid([
		"kkkskkkskkkskkks",
		"kwwswkkskkwskkks",
		"kwkskwkskwkskkks",
		"ssssssssssssssss",
		"kkkskkkswkkskkks",
		"kkkskkwskkkskkks",
		"kwkskkkwkkkskkks",
		"ssssssssssssssss",
		"kkkskkkskkkskkkm",
		"kkwskkkskmkskmks",
		"kkkskkkskkkmkkms",
		"ssssssssssssssss",
		"kkkskkksmkkskmks",
		"kkkskkkskkmskkms",
		"kkkskkkskmksmkks",
		"sssssssssssmssss",
	]))
	_place(img, 7, _grid([
		"PPPPPPPPPPPPPPPP",
		"PoMPoPMPoPPPPPPP",
		"PPoPPMPoPPMPPMPP",
		"PMPPPoPPMPPoPPPP",
		"PPPoPPPPPoPPPPPP",
		"PoPPPPPPPPPPoPPP",
		"PPPPMPoPPPoPPPPP",
		"PPPPPPPPPMPPPPPP",
		"PPPMPPPPPPPPMPPP",
		"PPPPPPPPPsPPPPPP",
		"PPPPPMPPPPPsPPPs",
		"PPPPPPPPsPPPPssP",
		"PPPPPPPPPPsPPPPP",
		"PPPPPPPPPsPPsPss",
		"PPPPPPPPPPssPsPP",
		"PPPPPPPPsPPPsPPP",
	]))
	# Row 1: id 8 = plaza frame-2 (identical to id 0); 9/10/11 = grass/sand/sea
	# frame-2 variants; 12-15 = exact copies of 4-7.
	_place(img, 8, _grid([
		"cccscccscccscccs",
		"cmmsccwscccscccs",
		"ccwscmcsmccsmccs",
		"sssssssssssswsss",
		"cccscccsccmscccs",
		"cmcscccscccscccs",
		"cccsccmscccscccs",
		"ssswssssssssSsss",
		"cccscccsSccscccs",
		"cccsmccwcScscccs",
		"ccmscccscccscccs",
		"sssssssssssSssws",
		"cccscccsccSscccs",
		"cccmcccscwcscScs",
		"cccsccSscccsccSs",
		"ssssssssssssssss",
	]))
	_place(img, 9, _grid([
		"MMMMMMMMMMMMMMMM",
		"MMrMrMMMMMMMMMMM",
		"MMMMrorMoMMrMMMM",
		"MrMMrMMMMrMMMoMM",
		"MMMMMMMMMMMMrMMo",
		"MMrMMrMMMMrrMMMM",
		"MoMMMMMMrMMoMMrM",
		"MMMrMMMoMMMrMMoM",
		"MMMMMMoMMMMMMrMM",
		"MMMMMMMMMMMMMMMM",
		"MMMoMMMMMoMMMMMM",
		"MMMMMMMMMMMMoMPM",
		"MMMMMMMMMMMMMMMM",
		"MMMMMMMMMMPMMPMM",
		"MMMMMMPMMPMMPMMP",
		"MMMMMMMMPMMPMMPM",
	]))
	_place(img, 10, _grid([
		"nnnnnnnnnnnnnnnn",
		"nnhnnnnhnnnnnnnn",
		"nnnnhnnnnnnnnnnn",
		"nhnnnnnnnnhnnnnn",
		"nnnnnhhhnnnnnnnn",
		"nnnnnhnnhnnhnnnn",
		"nnnhnnnnnnnnnnnn",
		"nnnnnnnnnhnnnnnn",
		"nhnnnnhnnnnnnnnn",
		"nnnnnnnnnhhhndnn",
		"nnnnnnnnnnnnnnnd",
		"nnnnnnnndnnnnnnn",
		"nnnnnnnnnndndnnn",
		"nnnnnnnndnnnnndn",
		"nnnnnnnnndndndnd",
		"nnnnnnnnnnnndnnn",
	]))
	_place(img, 11, _grid([
		"AAAAAAAAAAAAAAAA",
		"AAAlllllllllllAA",
		"tttttttttttttttt",
		"tttffffttttttttt",
		"tttttttttttttttt",
		"ttlllllllllllltt",
		"tttttttttttttttt",
		"tttttttttttttttt",
		"ttttttttfffftttt",
		"tttttttttttttttt",
		"ttttttttlllllltt",
		"tttttttttttttttt",
		"tttttttttttttttt",
		"ttfffftttttttttt",
		"tttttttttttttttt",
		"ttttttttlllllltt",
	]))
	_place(img, 12, _tile_pier_edge_bottom())
	_place(img, 13, _tile_pier_edge_right())
	_place(img, 14, _grid([
		"kkkskkkskkkskkks",
		"kwwswkkskkwskkks",
		"kwkskwkskwkskkks",
		"ssssssssssssssss",
		"kkkskkkswkkskkks",
		"kkkskkwskkkskkks",
		"kwkskkkwkkkskkks",
		"ssssssssssssssss",
		"kkkskkkskkkskkkm",
		"kkwskkkskmkskmks",
		"kkkskkkskkkmkkms",
		"ssssssssssssssss",
		"kkkskkksmkkskmks",
		"kkkskkkskkmskkms",
		"kkkskkkskmksmkks",
		"sssssssssssmssss",
	]))
	_place(img, 15, _grid([
		"PPPPPPPPPPPPPPPP",
		"PoMPoPMPoPPPPPPP",
		"PPoPPMPoPPMPPMPP",
		"PMPPPoPPMPPoPPPP",
		"PPPoPPPPPoPPPPPP",
		"PoPPPPPPPPPPoPPP",
		"PPPPMPoPPPoPPPPP",
		"PPPPPPPPPMPPPPPP",
		"PPPMPPPPPPPPMPPP",
		"PPPPPPPPPsPPPPPP",
		"PPPPPMPPPPPsPPPs",
		"PPPPPPPPsPPPPssP",
		"PPPPPPPPPPsPPPPP",
		"PPPPPPPPPsPPsPss",
		"PPPPPPPPPPssPsPP",
		"PPPPPPPPsPPPsPPP",
	]))
	return img


## Seawall atlas: 0 sand, 1 deep sand (encounter), 2 sea, 3 seawall block,
## 4 dune, 5 rock, 6 house wall, 7 driftwood.
func _make_seawall() -> Image:
	var img := Image.create(COLS * T, ROWS * T, false, Image.FORMAT_RGBA8)
	_place(img, 0, _tile_sand())
	_place(img, 1, _tile_deep_sand())
	_place(img, 2, _tile_sea())
	_place(img, 3, _tile_seawall())
	_place(img, 4, _tile_dune())
	_place(img, 5, _tile_rock())
	_place(img, 6, _tile_house_wall())
	_place(img, 7, _tile_driftwood())
	return img


## Crestgate Quarry atlas: 0 grit floor, 1 concrete path, 2 rock wall,
## 3 blast dune, 4 blast pit, 5 timber beam, 6 weeds, 7 supply crates.
func _make_quarry() -> Image:
	var img := Image.create(COLS * T, ROWS * T, false, Image.FORMAT_RGBA8)
	_place(img, 0, _tile_grit())
	_place(img, 1, _tile_path())
	_place(img, 2, _tile_rock())
	_place(img, 3, _tile_dune())
	_place(img, 4, _tile_pit())
	_place(img, 5, _tile_beam())
	_place(img, 6, _tile_tall_grass())
	_place(img, 7, _tile_crates())
	return img


## Brinemouth Docks atlas: 0 sand, 1 sea, 2 pier plank, 3 driftwood crate,
## 4 seawall block, 5 dune, 6 moored boat, 7 deep sand (encounter), 8 pier deck edge.
func _make_docks() -> Image:
	var img := Image.create(COLS * T, ROWS * T, false, Image.FORMAT_RGBA8)
	_place(img, 0, _tile_sand())
	_place(img, 1, _tile_sea())
	_place(img, 2, _tile_pier())
	_place(img, 3, _tile_driftwood())
	_place(img, 4, _tile_seawall())
	_place(img, 5, _tile_dune())
	_place(img, 6, _tile_boat())
	_place(img, 7, _tile_deep_sand())
	_place(img, 8, _tile_pier_edge_right())
	return img


## Gridhall atlas: 0 concrete floor, 1 iron panel, 2 steel wall,
## 3 live conduit, 4 power pylon, 5 hazard stripe, 6 weeds, 7 crates.
func _make_gridhall() -> Image:
	var img := Image.create(COLS * T, ROWS * T, false, Image.FORMAT_RGBA8)
	_place(img, 0, _tile_path())
	_place(img, 1, _tile_iron())
	_place(img, 2, _tile_seawall())
	_place(img, 3, _tile_conduit())
	_place(img, 4, _tile_pylon())
	_place(img, 5, _tile_hazard())
	_place(img, 6, _tile_tall_grass())
	_place(img, 7, _tile_crates())
	return img


## Saltgrass Marsh atlas:
##   row 0 (base grid): 0 mud, 1 tall grass, 2 pine wall, 3 silt bank,
##   4 pool, 5 reeds, 6 driftwood, 7 rock.
##   row 1 (foreground): 8 empty, 9 tree, 10 bush, 11 reeds, 12 shrub,
##   13 rock, 14 driftwood, 15 flower.
## The foreground row is decoration only (drawn above the player); blank
## foreground cells use the fully transparent tile 8 (never -1, which the
## fit-sheet test rejects).
func _make_marsh() -> Image:
	var img := Image.create(COLS * T, ROWS * T, false, Image.FORMAT_RGBA8)
	_place(img, 0, _tile_mud())
	_place(img, 1, _tile_tall_grass())
	_place(img, 2, _tile_house_wall())
	_place(img, 3, _tile_dune())
	_place(img, 4, _tile_sea())
	_place(img, 5, _tile_reed())
	_place(img, 6, _tile_driftwood())
	_place(img, 7, _tile_rock())
	_place(img, 8, _veg_empty())
	_place(img, 9, _veg_tree())
	_place(img, 10, _veg_bush())
	_place(img, 11, _veg_reeds())
	_place(img, 12, _veg_shrub())
	_place(img, 13, _veg_rock())
	_place(img, 14, _veg_driftwood())
	_place(img, 15, _veg_flower())
	return img


## Saltgrass Hollow atlas: 0 hush floor, 1 pine wall, 2 chime cluster,
## 3 settling mist, 4 tall grass, 5 rock, 6 wisp light, 7 silt bank.
func _make_hollow() -> Image:
	var img := Image.create(COLS * T, ROWS * T, false, Image.FORMAT_RGBA8)
	_place(img, 0, _tile_hollow_floor())
	_place(img, 1, _tile_house_wall())
	_place(img, 2, _tile_chime())
	_place(img, 3, _tile_mist())
	_place(img, 4, _tile_tall_grass())
	_place(img, 5, _tile_rock())
	_place(img, 6, _tile_wisp())
	_place(img, 7, _tile_dune())
	return img


func _place(sheet: Image, index: int, tile: Image) -> void:
	var ox := (index % COLS) * T
	var oy := (index / COLS) * T
	for y in T:
		for x in T:
			sheet.set_pixel(ox + x, oy + y, tile.get_pixel(x, y))


## Tan, log-segmented trail (FireRed dirt-path look): darker top/bottom lips,
## a light lit top, vertical seam joints, plus a little grit.
func _tile_path() -> Image:
	var img := _fill(SAND)
	for x in T:
		img.set_pixel(x, 0, DUNE)
		img.set_pixel(x, 1, DUNE)
		img.set_pixel(x, 5, SHELL)
		img.set_pixel(x, 6, SHELL)
		img.set_pixel(x, 14, DUNE)
		img.set_pixel(x, 15, DUNE)
	for y in T:
		for x in [2, 7, 12, 15]:
			img.set_pixel(x, y, DUNE)
	for y in T:
		for x in T:
			if _hash(x, y, 2) % 13 == 0:
				img.set_pixel(x, y, DUNE)
			elif _hash(x, y, 3) % 23 == 0:
				img.set_pixel(x, y, SHELL)
	return img


func _tile_sand() -> Image:
	var img := _fill(SAND)
	for y in T:
		for x in T:
			var h := _hash(x, y, 4)
			if h % 7 == 0:
				img.set_pixel(x, y, SHELL)
			elif h % 13 == 0:
				img.set_pixel(x, y, DUNE)
	return img


## Deep sand: a darker, wind-carved patch used as the encounter tile in
## sandy biomes (seawall, docks). DUNE base with a lit top edge, SAND and
## SHELL drift, and a few dark INK pebble/shadow specks — light from top-left.
func _tile_deep_sand() -> Image:
	var img := _fill(DUNE)
	for x in T:
		img.set_pixel(x, 0, SAND)
		img.set_pixel(x, 1, SAND)
	for y in T:
		for x in T:
			var h := _hash(x, y, 13)
			if h % 7 == 0:
				img.set_pixel(x, y, SAND)
			elif h % 11 == 0:
				img.set_pixel(x, y, SHELL)
			elif h % 23 == 0:
				img.set_pixel(x, y, INK)
	return img


func _tile_sea() -> Image:
	var img := _fill(TIDE)
	for x in T:
		img.set_pixel(x, 0, LAGOON)
		img.set_pixel(x, 1, LAGOON)
		img.set_pixel(x, 2, FOAM)
		img.set_pixel(x, 8, LAGOON)
		img.set_pixel(x, 10, FOAM)
	for y in T:
		for x in T:
			var h := _hash(x, y, 5)
			if h % 6 == 0:
				img.set_pixel(x, y, ABYSS)
			elif h % 19 == 0:
				img.set_pixel(x, y, FOAM)
	return img


func _tile_house_wall() -> Image:
	var img := _fill(CONCRETE)
	for x in T:
		img.set_pixel(x, 0, CHALK)
		img.set_pixel(x, 1, CHALK)
	# Window: 4x4 slate with alloy frame at (5,5).
	for dy in 5:
		for dx in 5:
			img.set_pixel(4 + dx, 4 + dy, ALLOY)
	for dy in 4:
		for dx in 4:
			img.set_pixel(5 + dx, 5 + dy, SLATE)
	for y in T:
		for x in T:
			if _hash(x, y, 7) % 19 == 0:
				img.set_pixel(x, y, DUNE)
	return img


## Pier deck: horizontal wooden planks — DUNE/SAND base with RUST seams
## and grain, per-plank tone variation, nails, top-left light.
func _tile_pier() -> Image:
	var img := _fill(DUNE)
	for plank in 4:
		var top := plank * 4
		var body: Color = [DUNE, SAND, DUNE, SAND][plank]
		for y in range(top + 1, top + 4):
			for x in T:
				img.set_pixel(x, y, body)
		# seam shadow above the plank
		for x in T:
			img.set_pixel(x, top, RUST)
		# lit lip on the left (light from top-left)
		img.set_pixel(0, top + 1, SHELL)
		img.set_pixel(1, top + 1, SHELL)
		img.set_pixel(2, top + 1, SAND)
		# grain streaks
		for x in T:
			var h := _hash(x, plank, 21)
			if h % 7 == 0:
				img.set_pixel(x, top + 1, RUST)
				img.set_pixel(x, top + 2, RUST)
			elif h % 11 == 0:
				img.set_pixel(x, top + 3, RUST)
		# nails at both plank ends
		var nail := ALLOY if _hash(plank, 7, 22) % 2 == 0 else IRON
		img.set_pixel(2, top + 2, nail)
		img.set_pixel(13, top + 2, nail)
	return img


## Pier deck edge, south side: deck top, lit lip, then the dark plank face
## with vertical grain and nail heads — gives the pier a front in 2.5D.
func _tile_pier_edge_bottom() -> Image:
	var img := _fill(DUNE)
	# deck top: one plank
	for y in range(1, 4):
		for x in T:
			img.set_pixel(x, y, SAND)
	for x in T:
		img.set_pixel(x, 0, RUST)
	img.set_pixel(0, 1, SHELL)
	img.set_pixel(1, 1, SHELL)
	for x in T:
		if _hash(x, 31, 23) % 7 == 0:
			img.set_pixel(x, 2, RUST)
	img.set_pixel(2, 2, ALLOY)
	img.set_pixel(13, 2, ALLOY)
	# lit lip then shadow line
	for x in T:
		img.set_pixel(x, 4, SHELL)
		img.set_pixel(x, 5, RUST)
	# plank face (darker), vertical grain + nails
	for y in range(6, 16):
		for x in T:
			if _hash(x, y, 24) % 5 == 0:
				img.set_pixel(x, y, RUST)
			elif _hash(x, y, 25) % 13 == 0:
				img.set_pixel(x, y, IRON)
	for x in T:
		img.set_pixel(x, 15, RUST)
	img.set_pixel(3, 9, ALLOY)
	img.set_pixel(9, 9, ALLOY)
	img.set_pixel(12, 13, ALLOY)
	return img


## Pier deck edge, east side: deck top, lit lip, then the dark plank face
## with horizontal grain streaks and nail heads.
func _tile_pier_edge_right() -> Image:
	var img := _fill(DUNE)
	# deck top: one plank
	for x in range(1, 4):
		for y in T:
			img.set_pixel(x, y, SAND)
	for y in T:
		img.set_pixel(0, y, RUST)
	img.set_pixel(1, 0, SHELL)
	img.set_pixel(1, 1, SHELL)
	for y in T:
		if _hash(y, 31, 23) % 7 == 0:
			img.set_pixel(2, y, RUST)
	img.set_pixel(2, 2, ALLOY)
	img.set_pixel(2, 13, ALLOY)
	# lit lip then shadow line
	for y in T:
		img.set_pixel(4, y, SHELL)
		img.set_pixel(5, y, RUST)
	# plank face (darker), horizontal grain + nails
	for y in T:
		for x in range(6, 16):
			if _hash(x, y, 24) % 5 == 0:
				img.set_pixel(x, y, RUST)
			elif _hash(x, y, 25) % 13 == 0:
				img.set_pixel(x, y, IRON)
	for y in T:
		img.set_pixel(15, y, RUST)
	img.set_pixel(9, 3, ALLOY)
	img.set_pixel(9, 9, ALLOY)
	img.set_pixel(13, 12, ALLOY)
	return img


func _tile_tall_grass() -> Image:
	var img := _fill(MOSS)
	for x in range(1, T, 2):
		var tip := 3 + (x % 5)
		img.set_pixel(x, tip, SPROUT)
		img.set_pixel(x, tip + 1, SPROUT)
		img.set_pixel(x, tip + 2, MEADOW)
	for y in T:
		for x in T:
			var h := _hash(x, y, 10)
			if h % 4 == 0:
				img.set_pixel(x, y, MEADOW)
			if y >= 13 and h % 2 == 0:
				img.set_pixel(x, y, PINE)
			if y == 15 and h % 3 == 0:
				img.set_pixel(x, y, DUNE)
	return img


func _tile_seawall() -> Image:
	var img := _fill(IRON)
	for x in T:
		img.set_pixel(x, 0, CHALK)
		img.set_pixel(x, 1, CHALK)
		img.set_pixel(x, 14, STEEL)
		img.set_pixel(x, 15, STEEL)
	for y in range(2, 14):
		img.set_pixel(0, y, ALLOY)
		img.set_pixel(1, y, ALLOY)
	for y in T:
		for x in T:
			if _hash(x, y, 11) % 17 == 0:
				img.set_pixel(x, y, CONCRETE)
	return img


func _tile_dune() -> Image:
	var img := _fill(SHELL)
	for y in T:
		for x in T:
			var h := _hash(x, y, 12)
			if y >= 11 and h % 3 == 0:
				img.set_pixel(x, y, DUNE)
			elif h % 8 == 0:
				img.set_pixel(x, y, SAND)
			elif h % 23 == 0:
				img.set_pixel(x, y, SNOW)
	return img


func _tile_rock() -> Image:
	var img := _fill(CONCRETE)
	for y in T:
		for x in T:
			if y < 4 and x < 8:
				img.set_pixel(x, y, ALLOY)
			elif y >= 12:
				img.set_pixel(x, y, STEEL)
			elif _hash(x, y, 13) % 11 == 0:
				img.set_pixel(x, y, MIST)
	return img


func _tile_driftwood() -> Image:
	var img := _fill(DUNE)
	for y in T:
		for x in T:
			if x < 2 or x > 13:
				img.set_pixel(x, y, STEEL)
			elif _hash(x, y, 14) % 9 == 0:
				img.set_pixel(x, y, RUST)
			elif y in [4, 8, 12] and _hash(x, y, 15) % 2 == 0:
				img.set_pixel(x, y, IRON)
	return img


# ---------- biome tiles (M-2 zone buildout) ----------

func _tile_grit() -> Image:
	var img := _fill(SHELL)
	for y in T:
		for x in T:
			var h := _hash(x, y, 16)
			if h % 7 == 0:
				img.set_pixel(x, y, DUNE)
			elif h % 13 == 0:
				img.set_pixel(x, y, CONCRETE)
			elif h % 29 == 0:
				img.set_pixel(x, y, MIST)
	return img


func _tile_iron() -> Image:
	var img := _fill(IRON)
	for y in T:
		for x in [3, 7, 11, 15]:
			img.set_pixel(x, y, STEEL)
	for y in T:
		for x in T:
			if _hash(x, y, 17) % 23 == 0:
				img.set_pixel(x, y, ALLOY)
	return img


func _tile_pit() -> Image:
	var img := _fill(ABYSS)
	for y in T:
		for x in T:
			var h := _hash(x, y, 18)
			if y < 2:
				img.set_pixel(x, y, CONCRETE)
			elif h % 11 == 0:
				img.set_pixel(x, y, STEEL)
			elif h % 23 == 0:
				img.set_pixel(x, y, INK)
	return img


func _tile_beam() -> Image:
	var img := _fill(DUNE)
	for y in [4, 5, 10, 11]:
		for x in T:
			img.set_pixel(x, y, RUST)
	for y in T:
		for x in T:
			if x in [2, 13]:
				img.set_pixel(x, y, IRON)
			elif _hash(x, y, 19) % 19 == 0:
				img.set_pixel(x, y, STEEL)
	return img


func _tile_crates() -> Image:
	var img := _fill(IRON)
	_rect(img, 2, 2, 13, 13, RUST)
	_rect(img, 4, 4, 11, 11, DUNE)
	_px(img, 8, 8, IRON)
	for y in T:
		for x in T:
			if _hash(x, y, 20) % 29 == 0:
				img.set_pixel(x, y, STEEL)
	return img


func _tile_boat() -> Image:
	var img := _fill(TIDE)
	_rect(img, 3, 4, 12, 12, RUST)
	_rect(img, 4, 5, 11, 11, DUNE)
	_rect(img, 6, 6, 9, 10, CHALK)
	for x in T:
		img.set_pixel(x, 14, LAGOON)
		img.set_pixel(x, 15, FOAM)
	for x in range(4, 12):
		img.set_pixel(x, 2, ALLOY)
	_px(img, 8, 1, INK)
	return img


func _tile_conduit() -> Image:
	var img := _fill(STEEL)
	for y in [6, 7, 8, 9]:
		for x in T:
			img.set_pixel(x, y, IRON)
	for x in range(2, 14, 3):
		img.set_pixel(x, 6, SPARK)
		img.set_pixel(x, 9, SPARK)
	for y in T:
		for x in T:
			if _hash(x, y, 21) % 23 == 0:
				img.set_pixel(x, y, ALLOY)
	return img


func _tile_pylon() -> Image:
	var img := _fill(CONCRETE)
	_rect(img, 7, 3, 8, 14, STEEL)
	_rect(img, 4, 3, 11, 3, ALLOY)
	_px(img, 4, 2, SPARK)
	_px(img, 11, 2, SPARK)
	_px(img, 7, 1, SPARK)
	for y in T:
		for x in T:
			if _hash(x, y, 22) % 19 == 0:
				img.set_pixel(x, y, MIST)
	return img


func _tile_hazard() -> Image:
	var img := _fill(IRON)
	for y in T:
		for x in T:
			if (x + y) % 6 in [0, 1]:
				img.set_pixel(x, y, SPARK)
			elif (x + y) % 6 in [3, 4]:
				img.set_pixel(x, y, STEEL)
	return img


func _tile_mud() -> Image:
	var img := _fill(MOSS)
	for y in T:
		for x in T:
			var h := _hash(x, y, 23)
			if h % 7 == 0:
				img.set_pixel(x, y, PINE)        # dark soil shadow
			elif h % 13 == 0:
				img.set_pixel(x, y, MEADOW)      # lighter meadow patch
			elif h % 29 == 0:
				img.set_pixel(x, y, DUNE)        # mud
			elif h % 31 == 0:
				img.set_pixel(x, y, SNOW)        # salt crystal
			elif h % 37 == 0:
				img.set_pixel(x, y, CHALK)       # salt glint
	# A couple of small wet pools give the ground a marshy sheen.
	img.set_pixel(3, 5, TIDE)
	img.set_pixel(4, 5, LAGOON)
	img.set_pixel(11, 11, TIDE)
	img.set_pixel(12, 11, LAGOON)
	return img


func _tile_reed() -> Image:
	var img := _fill(MEADOW)
	# Marshy ground texture first, then the reeds on top so they stay crisp.
	for y in T:
		for x in T:
			var h := _hash(x, y, 24)
			if h % 5 == 0 and y >= 11:
				img.set_pixel(x, y, PINE)
			elif h % 23 == 0 and y >= 12:
				img.set_pixel(x, y, SNOW)        # salt fleck
			elif h % 29 == 0:
				img.set_pixel(x, y, DUNE)        # mud
	# Slender reeds topped with cattail heads.
	for x in [2, 5, 8, 11, 14]:
		var top: int = 2 + (x % 4)
		img.set_pixel(x, top, DUNE)
		img.set_pixel(x, top + 1, RUST)
		for y in range(top + 2, 15):
			img.set_pixel(x, y, SPROUT if y == top + 2 else (MOSS if y % 2 == 0 else PINE))
	return img


# ---------------------------------------------------------------------------
# Saltgrass Marsh — foreground vegetation (row 1, ids 8-15).
# All transparent where blank (Color.TRANSPARENT) so they composite over the
# base grid; palette-exact; 16x16. These are decoration only.
# ---------------------------------------------------------------------------

## Fully transparent cell — the marsh's "no decoration" foreground id (8).
func _veg_empty() -> Image:
	var img := Image.create(T, T, false, Image.FORMAT_RGBA8)
	img.fill(Color.TRANSPARENT)
	return img


func _veg_tree() -> Image:
	var img := _veg_empty()
	_rect(img, 3, 1, 12, 9, PINE)                # rounded canopy
	_px(img, 3, 1, Color.TRANSPARENT)
	_px(img, 12, 1, Color.TRANSPARENT)
	_px(img, 3, 9, Color.TRANSPARENT)
	_px(img, 12, 9, Color.TRANSPARENT)
	_rect(img, 4, 2, 11, 8, MOSS)
	_px(img, 5, 3, MEADOW)
	_px(img, 6, 3, MEADOW)
	_px(img, 6, 4, SPROUT)
	_px(img, 7, 4, SPROUT)
	_rect(img, 7, 9, 8, 14, RUST)                # trunk
	_px(img, 7, 11, IRON)
	_px(img, 7, 13, IRON)
	_px(img, 6, 14, PINE)                        # base shadow
	_px(img, 9, 14, PINE)
	return img


func _veg_bush() -> Image:
	var img := _veg_empty()
	_rect(img, 3, 8, 12, 14, PINE)
	_px(img, 3, 8, Color.TRANSPARENT)
	_px(img, 12, 8, Color.TRANSPARENT)
	_rect(img, 4, 9, 11, 13, MOSS)
	_px(img, 5, 10, MEADOW)
	_px(img, 6, 10, MEADOW)
	_px(img, 7, 9, MEADOW)
	_px(img, 6, 11, SPROUT)
	_px(img, 8, 11, SPROUT)
	_px(img, 5, 12, FIRE)                        # berries
	_px(img, 9, 12, FIRE)
	return img


func _veg_reeds() -> Image:
	var img := _veg_empty()
	for x in [3, 6, 9, 12]:
		var top: int = 2 + (x % 4)
		_px(img, x, top, SPROUT)                 # seed head
		_px(img, x, top + 1, MEADOW)
		_px(img, x, top + 2, MOSS)
		for y in range(top + 3, 15):
			_px(img, x, y, MOSS if y % 2 == 0 else PINE)
	_rect(img, 2, 14, 13, 15, PINE)             # base clump
	_px(img, 2, 15, Color.TRANSPARENT)
	_px(img, 13, 15, Color.TRANSPARENT)
	_px(img, 3, 14, MOSS)
	_px(img, 10, 14, MOSS)
	return img


func _veg_shrub() -> Image:
	var img := _veg_empty()
	for bx in [2, 4, 6, 8, 10, 12, 14]:
		var h: int = 5 + ((bx as int) + _hash(bx, 3, 70)) % 4
		for dy in range(h):
			var y := 15 - dy
			var c := MOSS
			if dy >= h - 2:
				c = MEADOW
			if dy == h - 1:
				c = SPROUT                        # light tip
			_px(img, bx, y, c)
	_px(img, 3, 15, PINE)
	_px(img, 13, 15, PINE)
	return img


func _veg_rock() -> Image:
	var img := _veg_empty()
	_rect(img, 3, 8, 12, 13, SLATE)
	_px(img, 3, 8, Color.TRANSPARENT)
	_px(img, 12, 8, Color.TRANSPARENT)
	_px(img, 3, 13, Color.TRANSPARENT)
	_px(img, 12, 13, Color.TRANSPARENT)
	_rect(img, 4, 9, 11, 12, CONCRETE)
	_px(img, 5, 9, MIST)
	_px(img, 6, 9, MIST)
	_px(img, 7, 9, SNOW)
	_px(img, 8, 10, MOSS)                        # moss on the rock
	_px(img, 9, 11, MOSS)
	return img


func _veg_driftwood() -> Image:
	var img := _veg_empty()
	_rect(img, 1, 11, 14, 12, DUNE)              # fallen branch
	_px(img, 1, 11, Color.TRANSPARENT)
	_px(img, 14, 12, Color.TRANSPARENT)
	_px(img, 2, 11, SHELL)
	_px(img, 3, 11, SHELL)
	_px(img, 6, 12, RUST)
	_px(img, 9, 12, RUST)
	_px(img, 12, 12, RUST)
	_px(img, 11, 10, DUNE)                       # broken stub
	_px(img, 12, 10, DUNE)
	_px(img, 12, 9, PINE)                        # sprout
	return img


func _veg_flower() -> Image:
	var img := _veg_empty()
	_px(img, 6, 12, MOSS)                        # stems
	_px(img, 6, 13, PINE)
	_px(img, 9, 11, MOSS)
	_px(img, 9, 12, PINE)
	_px(img, 5, 9, GHOST)                        # purple bloom
	_px(img, 6, 9, GHOST)
	_px(img, 7, 9, GHOST)
	_px(img, 6, 8, FIRE)
	_px(img, 6, 10, FIRE)
	_px(img, 8, 8, SPARK)                        # yellow bloom
	_px(img, 9, 8, SPARK)
	_px(img, 10, 8, SPARK)
	_px(img, 9, 9, SPARK)
	return img


func _tile_hollow_floor() -> Image:
	var img := _fill(SLATE)
	for y in T:
		for x in T:
			var h := _hash(x, y, 26)
			if h % 11 == 0:
				img.set_pixel(x, y, CONCRETE)
			elif h % 17 == 0:
				img.set_pixel(x, y, INK)
			elif h % 41 == 0:
				img.set_pixel(x, y, GHOST)
	return img


func _tile_chime() -> Image:
	var img := _fill(MIST)
	_rect(img, 5, 2, 6, 9, ALLOY)
	_rect(img, 9, 2, 10, 11, ALLOY)
	_px(img, 5, 10, CHALK)
	_px(img, 6, 10, CHALK)
	_px(img, 9, 12, CHALK)
	_px(img, 10, 12, CHALK)
	for y in T:
		for x in T:
			if _hash(x, y, 27) % 23 == 0:
				img.set_pixel(x, y, SNOW)
	return img


func _tile_mist() -> Image:
	var img := _fill(MIST)
	for y in T:
		for x in T:
			var h := _hash(x, y, 28)
			if y in [5, 6, 9, 10] and h % 2 == 0:
				img.set_pixel(x, y, CHALK)
			elif h % 19 == 0:
				img.set_pixel(x, y, SNOW)
			elif h % 29 == 0:
				img.set_pixel(x, y, MIST)
	return img


func _tile_wisp() -> Image:
	var img := _fill(INK)
	for y in T:
		for x in T:
			if _hash(x, y, 29) % 17 == 0:
				img.set_pixel(x, y, GHOST)
			elif _hash(x, y, 30) % 29 == 0:
				img.set_pixel(x, y, CHALK)
	for y in range(6, 11):
		for x in range(6, 11):
			if abs(x - 7) + abs(y - 8) <= 2:
				img.set_pixel(x, y, GHOST)
	_px(img, 7, 8, CHALK)
	return img


# ---------- characters ----------

## 4x2 atlas of 16x32 frames, 8 directions. A tall FireRed-style figure with a
## distinct per-character outfit (shirt / hair / pants / optional cap), a thin
## ink silhouette so it reads against any terrain.
func _make_char(shirt: Color, hair: Color, pants: Color, hat: Color, hat_on: bool) -> Image:
	var FH := 32  # frame height (width stays T = 16)
	var img := Image.create(4 * T, 2 * FH, false, Image.FORMAT_RGBA8)
	var dir_order := [
		"down", "down-right", "right", "up-right",
		"up", "up-left", "left", "down-left",
	]
	for i in dir_order.size():
		var fx := (i % 4) * T
		var fy := (i / 4) * FH
		_paint_frame(img, fx, fy, dir_order[i], shirt, hair, pants, hat, hat_on)
	return img


func _paint_frame(
	img: Image, ox: int, oy: int, dir: String,
	shirt: Color, hair: Color, pants: Color, hat: Color, hat_on: bool
) -> void:
	var face_top := 4 if hat_on else 5   # rows of the head the face occupies
	var eye_y := 6 if hat_on else 7
	# --- Head ---
	if hat_on:
		_rect(img, ox + 4, oy, ox + 11, oy + 2, hat)     # cap crown
		_rect(img, ox + 3, oy + 3, ox + 12, oy + 3, hat)  # cap brim
		_rect(img, ox + 4, oy + face_top, ox + 11, oy + 9, SHELL)
	else:
		_rect(img, ox + 4, oy, ox + 11, oy + face_top - 1, hair)  # hair
		_rect(img, ox + 4, oy + face_top, ox + 11, oy + 9, SHELL) # face
	# Ink silhouette around the head (defines it against the background).
	_rect(img, ox + 3, oy, ox + 3, oy + 9, INK)
	_rect(img, ox + 12, oy, ox + 12, oy + 9, INK)
	_rect(img, ox + 3, oy + 10, ox + 12, oy + 10, INK)  # neck / collar line
	# --- Torso (shirt: arms + body) ---
	_rect(img, ox + 3, oy + 11, ox + 12, oy + 19, shirt)
	# Belt.
	_rect(img, ox + 4, oy + 20, ox + 11, oy + 20, IRON)
	# --- Legs (pants) ---
	_rect(img, ox + 5, oy + 21, ox + 6, oy + 29, pants)
	_rect(img, ox + 9, oy + 21, ox + 10, oy + 29, pants)
	# --- Shoes ---
	_rect(img, ox + 4, oy + 30, ox + 6, oy + 31, STEEL)
	_rect(img, ox + 9, oy + 30, ox + 11, oy + 31, STEEL)
	# --- Eyes / back-of-head by direction ---
	match dir:
		"down":
			_px(img, ox + 6, oy + eye_y, INK)
			_px(img, ox + 9, oy + eye_y, INK)
		"down-right":
			_px(img, ox + 8, oy + eye_y, INK)
			_px(img, ox + 10, oy + eye_y, INK)
		"right":
			_px(img, ox + 9, oy + eye_y, INK)
			_px(img, ox + 10, oy + eye_y, INK)
		"up":
			_rect(img, ox + 4, oy + face_top, ox + 11, oy + 9, hair)
		"up-right":
			_rect(img, ox + 4, oy + face_top, ox + 11, oy + 9, hair)
			_px(img, ox + 10, oy + eye_y, INK)
		"up-left":
			_rect(img, ox + 4, oy + face_top, ox + 11, oy + 9, hair)
			_px(img, ox + 5, oy + eye_y, INK)
		"left":
			_px(img, ox + 5, oy + eye_y, INK)
			_px(img, ox + 6, oy + eye_y, INK)
		"down-left":
			_px(img, ox + 5, oy + eye_y, INK)
			_px(img, ox + 7, oy + eye_y, INK)


# ---------- helpers ----------

func _fill(c: Color) -> Image:
	var img := Image.create(T, T, false, Image.FORMAT_RGBA8)
	img.fill(c)
	return img


## Builds a 16x16 tile from an exact 16-row character grid (one char per
## pixel, mapped by _grid_color). Used by _make_portmery() to reproduce
## the shipped W1 asset cell-for-cell.
func _grid(rows: Array) -> Image:
	var img := Image.create(T, T, false, Image.FORMAT_RGBA8)
	for y in T:
		var row: String = rows[y]
		for x in T:
			img.set_pixel(x, y, _grid_color(row[x]))
	return img


## One grid character -> palette color.
func _grid_color(ch: String) -> Color:
	match ch:
		"i": return INK
		"s": return SLATE
		"c": return CONCRETE
		"m": return MIST
		"k": return CHALK
		"w": return SNOW
		"A": return ABYSS
		"t": return TIDE
		"l": return LAGOON
		"f": return FOAM
		"d": return DUNE
		"n": return SAND
		"h": return SHELL
		"P": return PINE
		"o": return MOSS
		"M": return MEADOW
		"r": return SPROUT
		"S": return STEEL
		"R": return RUST
		_:
			push_error("gen_tiles: unknown grid char '%s'" % ch)
			return INK


func _rect(img: Image, x0: int, y0: int, x1: int, y1: int, c: Color) -> void:
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			img.set_pixel(x, y, c)


func _px(img: Image, x: int, y: int, c: Color) -> void:
	img.set_pixel(x, y, c)


## Deterministic 2D hash in [0, 2^30).
func _hash(x: int, y: int, salt: int) -> int:
	var h := x * 73856093
	h ^= y * 19349663
	h ^= salt * 83492791
	return h & 0x3FFFFFFF
