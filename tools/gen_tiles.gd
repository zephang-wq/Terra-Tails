## gen_tiles.gd — one-shot placeholder tile + character sprite generator.
##
## Run with:  godot --headless --path <project> --script tools/gen_tiles.gd
##
## Generates (deterministic, palette-locked per docs/STYLE.md):
##   res://assets/tiles/portmery.png   8x2 grid of 16x16 tiles (128x32)
##   res://assets/tiles/seawall.png    8x2 grid of 16x16 tiles (128x32)
##   res://assets/chars/player.png     4x2 grid of 16x16 frames, 8 directions
##   res://assets/chars/npc_mara.png   ditto
##   res://assets/chars/npc_pell.png   ditto
##   res://assets/chars/npc_tess.png   ditto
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
		[CHAR_OUT + "player.png", _make_char(TIDE, SLATE)],
		[CHAR_OUT + "npc_mara.png", _make_char(RUST, SLATE)],
		[CHAR_OUT + "npc_pell.png", _make_char(GHOST, SNOW)],
		[CHAR_OUT + "npc_tess.png", _make_char(SPARK, SLATE)],
	]:
		var path: String = f[0]
		var img: Image = f[1]
		var expected_w := COLS * T if path.begins_with(OUT) else 4 * T
		var expected_h := ROWS * T if path.begins_with(OUT) else 2 * T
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

## Portmery atlas: 0 ground, 1 path, 2 sand, 3 sea, 4 roof, 5 house wall,
## 6 tree, 7 pier plank.
func _make_portmery() -> Image:
	var img := Image.create(COLS * T, ROWS * T, false, Image.FORMAT_RGBA8)
	_place(img, 0, _tile_ground())
	_place(img, 1, _tile_path())
	_place(img, 2, _tile_sand())
	_place(img, 3, _tile_sea())
	_place(img, 4, _tile_roof())
	_place(img, 5, _tile_house_wall())
	_place(img, 6, _tile_tree())
	_place(img, 7, _tile_pier())
	return img


## Seawall atlas: 0 sand, 1 tall grass, 2 sea, 3 seawall block, 4 dune,
## 5 rock, 6 house wall, 7 driftwood.
func _make_seawall() -> Image:
	var img := Image.create(COLS * T, ROWS * T, false, Image.FORMAT_RGBA8)
	_place(img, 0, _tile_sand())
	_place(img, 1, _tile_tall_grass())
	_place(img, 2, _tile_sea())
	_place(img, 3, _tile_seawall())
	_place(img, 4, _tile_dune())
	_place(img, 5, _tile_rock())
	_place(img, 6, _tile_house_wall())
	_place(img, 7, _tile_driftwood())
	return img


func _place(sheet: Image, index: int, tile: Image) -> void:
	var ox := (index % COLS) * T
	var oy := (index / COLS) * T
	for y in T:
		for x in T:
			sheet.set_pixel(ox + x, oy + y, tile.get_pixel(x, y))


func _tile_ground() -> Image:
	var img := _fill(SHELL)
	for y in T:
		for x in T:
			var h := _hash(x, y, 1)
			if h % 9 == 0:
				img.set_pixel(x, y, DUNE)
			elif h % 13 == 0:
				img.set_pixel(x, y, CONCRETE)
	return img


func _tile_path() -> Image:
	var img := _fill(CONCRETE)
	for x in T:
		img.set_pixel(x, 4, CHALK)
		img.set_pixel(x, 11, CHALK)
	for y in T:
		for x in T:
			if _hash(x, y, 2) % 11 == 0:
				img.set_pixel(x, y, MIST)
			elif _hash(x, y, 3) % 17 == 0:
				img.set_pixel(x, y, DUNE)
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


func _tile_roof() -> Image:
	var img := _fill(SLATE)
	for x in T:
		img.set_pixel(x, 0, SNOW)
		img.set_pixel(x, 4, STEEL)
		img.set_pixel(x, 8, STEEL)
		img.set_pixel(x, 12, STEEL)
	for y in T:
		for x in T:
			if _hash(x, y, 6) % 15 == 0:
				img.set_pixel(x, y, ALLOY)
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


func _tile_tree() -> Image:
	var img := _fill(MOSS)
	for y in T:
		for x in T:
			var h := _hash(x, y, 8)
			if h % 5 == 0 and x + y < 16:
				img.set_pixel(x, y, MEADOW)
			elif h % 7 == 0 and x + y >= 12:
				img.set_pixel(x, y, PINE)
	# Trunk band.
	for x in range(6, 10):
		for y in range(12, T):
			img.set_pixel(x, y, DUNE)
	for x in range(7, 9):
		img.set_pixel(x, 13, SHELL)
		img.set_pixel(x, 14, SHELL)
	return img


func _tile_pier() -> Image:
	var img := _fill(IRON)
	for y in T:
		for x in [3, 7, 11, 15]:
			img.set_pixel(x, y, STEEL)
	for y in T:
		for x in T:
			if _hash(x, y, 9) % 23 == 0:
				img.set_pixel(x, y, ALLOY)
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


# ---------- characters ----------

## 4x2 atlas of 16x16 frames, 8 directions, 2px ink outline per STYLE.md.
func _make_char(shirt: Color, hair: Color) -> Image:
	var img := Image.create(4 * T, 2 * T, false, Image.FORMAT_RGBA8)
	var dir_order := [
		"down", "down-right", "right", "up-right",
		"up", "up-left", "left", "down-left",
	]
	for i in dir_order.size():
		var fx := (i % 4) * T
		var fy := (i / 4) * T
		_paint_frame(img, fx, fy, dir_order[i], shirt, hair)
	return img


func _paint_frame(img: Image, ox: int, oy: int, dir: String, shirt: Color, hair: Color) -> void:
	# 2px ink outline box, then inner shape (top-left lighting: highlight
	# edge stays top/left by using SHELL face + light shirt base).
	_rect(img, ox + 3, oy + 1, ox + 12, oy + 14, INK)
	# Hair (top 2 rows of the head).
	_rect(img, ox + 4, oy + 2, ox + 11, oy + 3, hair)
	# Face.
	_rect(img, ox + 4, oy + 4, ox + 11, oy + 6, SHELL)
	# Torso.
	_rect(img, ox + 4, oy + 7, ox + 11, oy + 11, shirt)
	# Legs.
	_rect(img, ox + 5, oy + 12, ox + 6, oy + 13, IRON)
	_rect(img, ox + 9, oy + 12, ox + 10, oy + 13, IRON)
	match dir:
		"down":
			_px(img, ox + 5, oy + 5, INK)
			_px(img, ox + 10, oy + 5, INK)
		"down-right":
			_px(img, ox + 8, oy + 5, INK)
			_px(img, ox + 10, oy + 5, INK)
		"right":
			_px(img, ox + 9, oy + 5, INK)
			_px(img, ox + 10, oy + 5, INK)
		"up":
			_rect(img, ox + 4, oy + 4, ox + 11, oy + 6, hair) # back of head
		"up-right":
			_rect(img, ox + 4, oy + 4, ox + 11, oy + 6, hair)
			_px(img, ox + 10, oy + 5, INK)
		"up-left":
			_rect(img, ox + 4, oy + 4, ox + 11, oy + 6, hair)
			_px(img, ox + 5, oy + 5, INK)
		"left":
			_px(img, ox + 5, oy + 5, INK)
			_px(img, ox + 6, oy + 5, INK)
		"down-left":
			_px(img, ox + 5, oy + 5, INK)
			_px(img, ox + 7, oy + 5, INK)


# ---------- helpers ----------

func _fill(c: Color) -> Image:
	var img := Image.create(T, T, false, Image.FORMAT_RGBA8)
	img.fill(c)
	return img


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
