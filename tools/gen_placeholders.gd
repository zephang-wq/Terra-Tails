## gen_placeholders.gd — one-shot placeholder sprite generator.
##
## Run with:  godot --headless --path <project> --script tools/gen_placeholders.gd
##
## Generates one deterministic 64x64 transparent PNG per species at
##   res://assets/sprites/creatures/<species_id>.png
## from the species "color" hex in data/species.json:
##   - rounded-rectangle body in the species color
##   - 2px darker outline
##   - two 4x4 white eye pixels
##   - transparent background
## No randomness: output is a pure function of the color hex.
extends SceneTree


const SIZE := 64
const OUT_DIR := "res://assets/sprites/creatures/"
const SPECIES_PATH := "res://data/species.json"

# Body rect (inclusive pixel bounds) and corner radius.
const X0 := 10
const X1 := 53
const Y0 := 14
const Y1 := 59
const RADIUS := 10
const OUTLINE := 2


func _initialize() -> void:
	var species := _load_species()
	if species.is_empty():
		push_error("gen_placeholders: could not load any species from data/species.json")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	var ok := true
	for s in species:
		var id := str(s.get("id", ""))
		var color := _parse_hex(str(s.get("color", "#ffffff")))
		if id.is_empty():
			continue
		var img := _make_placeholder(color)
		var path := OUT_DIR + id + ".png"
		var err := img.save_png(path)
		if err != OK:
			push_error("gen_placeholders: failed saving %s (err %d)" % [path, err])
			ok = false
			continue
		# Verify the written file: load it back and check dimensions.
		var verify := Image.load_png_from_file(ProjectSettings.globalize_path(path))
		if verify == null:
			push_error("gen_placeholders: verify load failed for %s" % path)
			ok = false
			continue
		var dims := "%dx%d" % [verify.get_width(), verify.get_height()]
		if verify.get_width() != SIZE or verify.get_height() != SIZE:
			push_error("gen_placeholders: %s is %s, expected %dx%d" % [path, dims, SIZE, SIZE])
			ok = false
		print("gen_placeholders: wrote %s (%s)" % [path, dims])
	quit(0 if ok else 1)


## Build the 64x64 placeholder image from a base color.
func _make_placeholder(base: Color) -> Image:
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	var dark := Color(base.r * 0.55, base.g * 0.55, base.b * 0.55, 1.0)
	for y in SIZE:
		for x in SIZE:
			if not _body(x, y):
				continue # transparent
			if _body(x, y, OUTLINE):
				img.set_pixel(x, y, base) # inner fill
			else:
				img.set_pixel(x, y, dark) # 2px outline ring
	# Two 4x4 white eyes (deterministic positions).
	_paint_4x4(img, 18, 26, Color.WHITE)
	_paint_4x4(img, 42, 26, Color.WHITE)
	return img


## Inside the body rounded rect, inset by `inset` pixels (for the outline ring).
func _body(x: int, y: int, inset: int = 0) -> bool:
	var x0 := X0 + inset
	var x1 := X1 - inset
	var y0 := Y0 + inset
	var y1 := Y1 - inset
	if x < x0 or x > x1 or y < y0 or y > y1:
		return false
	var r := RADIUS - inset
	if r <= 0:
		return true
	# Corner checks: exclude pixels outside the corner circles.
	for corner in [
		Vector2(x0 + r, y0 + r), # top-left
		Vector2(x1 - r, y0 + r), # top-right
		Vector2(x0 + r, y1 - r), # bottom-left
		Vector2(x1 - r, y1 - r), # bottom-right
	]:
		var dx := absf(float(x) - corner.x)
		var dy := absf(float(y) - corner.y)
		if dx > r and dy > r:
			if (dx - r) * (dx - r) + (dy - r) * (dy - r) > r * r:
				return false
	return true


func _paint_4x4(img: Image, px: int, py: int, color: Color) -> void:
	for dy in 4:
		for dx in 4:
			img.set_pixel(px + dx, py + dy, color)


func _parse_hex(h: String) -> Color:
	h = h.trim_prefix("#")
	if h.length() == 6:
		return Color8(
			int(h.substr(0, 2), 16),
			int(h.substr(2, 2), 16),
			int(h.substr(4, 2), 16)
		)
	return Color.WHITE


func _load_species() -> Array:
	var f := FileAccess.open(SPECIES_PATH, FileAccess.READ)
	if f == null:
		return []
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return []
	return (parsed as Dictionary).get("species", [])
