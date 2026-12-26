## Player — the controllable overworld avatar (manual tile-grid movement, no physics).
##
## Movement rules (M1):
##  - 8-directional, one tile per step.
##  - Diagonal steps are blocked if either axis is blocked (no corner-cutting).
##  - Walk is 4 tiles/sec; holding SHIFT runs at 8 tiles/sec (speed is sampled
##    when the step starts).
##  - A new step only begins once the previous one has finished; while a
##    direction is held, steps chain automatically.
##  - Emits `stepped(tile)` once per completed step (after arrival).
class_name Player
extends Node2D

signal stepped(tile: Vector2i)

const WALK_SPEED := 4.0
const RUN_SPEED := 8.0
const SPRITE_PATH := "res://assets/chars/player.png"
const FRAME_W := 16  # sprite frames are 16 wide x 32 tall, 4x2 grid
const FRAME_H := 32
## Overworld camera zoom. An integer keeps 16px tiles crisp under nearest-
## neighbour filtering; 3 is the smallest integer whose scaled zone
## (512x384 -> 1536x1152) covers the 1280x720 viewport in both axes, so the
## map always fills the screen and the camera follows the player + clamps.
const CAMERA_ZOOM := 3.0

var zone: Zone
var facing := Vector2i(0, 1)
var enabled := false
var camera: Camera2D  # follows the player; clamped to the zone in main.gd

var _sprite: Sprite2D
var _moving := false
var _from := Vector2.ZERO
var _to := Vector2.ZERO
var _progress := 0.0
var _step_speed := WALK_SPEED
var _held: Dictionary = {}  # Key -> Vector2i direction


## Link to the zone the player moves in. Call before `set_tile`.
func setup(z: Zone) -> void:
	zone = z


func _ready() -> void:
	_sprite = Sprite2D.new()
	if ResourceLoader.exists(SPRITE_PATH):
		_sprite.texture = load(SPRITE_PATH)
		_sprite.region_enabled = true
	_sprite.region_rect = Rect2(0, 0, FRAME_W, FRAME_H)
	_sprite.centered = true
	# FireRed-style anchoring: a 16x32 sprite centred on the tile would
	# straddle it; offset up 8px so the feet sit at the tile's bottom edge
	# and the body overlaps the tile behind (depth reads top-to-bottom).
	_sprite.offset = Vector2(0, -8)
	_sprite.z_index = Zone.CHARACTER_Z_INDEX  # reads on top of background props
	add_child(_sprite)

	# Overworld camera. Child of the player so it follows the avatar
	# (anchor DRAG = default). Zoom is an integer so 16px tiles stay crisp
	# under nearest-neighbour; limits are set per-zone by main.gd so the map
	# fills the whole 1280x720 window and the camera clamps at the edges.
	camera = Camera2D.new()
	camera.zoom = Vector2(CAMERA_ZOOM, CAMERA_ZOOM)
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 6.0
	camera.make_current()
	add_child(camera)


## The tile the player currently stands on (or last arrived at).
func tile() -> Vector2i:
	if zone == null:
		return Vector2i.ZERO
	# Position sits at tile centers (tile + 0.5) * tile_size, so floori is exact.
	return Vector2i(
		clampi(floori(position.x / float(zone.tile_size)), 0, zone.width - 1),
		clampi(floori(position.y / float(zone.tile_size)), 0, zone.height - 1)
	)


## Teleport to a tile without animating (zone entry). Resets facing to down.
func set_tile(t: Vector2i) -> void:
	_moving = false
	_held.clear()
	facing = Vector2i(0, 1)
	_set_frame()
	position = _center(t)


## Attempt one step in `dir` (a normalized Vector2i direction).
## Returns true if the step started; false if blocked/out of bounds/moving.
func try_move(dir: Vector2i) -> bool:
	if zone == null or _moving or dir == Vector2i.ZERO:
		return false
	facing = dir
	_set_frame()
	var cur := tile()
	var nxt := cur + dir
	if nxt.x < 0 or nxt.y < 0 or nxt.x >= zone.width or nxt.y >= zone.height:
		return false
	if dir.x != 0 and dir.y != 0:
		# No corner-cutting: both axis neighbours must be walkable.
		if zone.is_solid(cur.x + dir.x, cur.y) or zone.is_solid(cur.x, cur.y + dir.y):
			return false
	elif zone.is_solid(nxt.x, nxt.y):
		return false
	_from = position
	_to = _center(nxt)
	_progress = 0.0
	_step_speed = RUN_SPEED if Input.is_physical_key_pressed(KEY_SHIFT) else WALK_SPEED
	_moving = true
	return true


func _process(delta: float) -> void:
	if not _moving:
		return
	_progress += delta * _step_speed
	if _progress < 1.0:
		position = _from.lerp(_to, clampf(_progress, 0.0, 1.0))
		return
	_moving = false
	position = _to
	var t := tile()
	stepped.emit(t)
	# Chain: if a direction is still held, start the next step immediately.
	try_move(_composite_dir())


func _unhandled_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k == null:
		return
	var dir := _dir_for(k.keycode)
	if dir == Vector2i.ZERO:
		return
	if k.pressed and not k.echo:
		_held[k.keycode] = dir
		if enabled and not _moving:
			try_move(_composite_dir())
	elif not k.pressed:
		_held.erase(k.keycode)


## Sum of all currently held directions, clamped to a unit 8-dir vector.
func _composite_dir() -> Vector2i:
	var s := Vector2i.ZERO
	for v in _held.values():
		s += (v as Vector2i)
	return Vector2i(clampi(s.x, -1, 1), clampi(s.y, -1, 1))


func _dir_for(key: Key) -> Vector2i:
	match key:
		KEY_LEFT, KEY_A:
			return Vector2i(-1, 0)
		KEY_RIGHT, KEY_D:
			return Vector2i(1, 0)
		KEY_UP, KEY_W:
			return Vector2i(0, -1)
		KEY_DOWN, KEY_S:
			return Vector2i(0, 1)
	return Vector2i.ZERO


# Frame order (see assets/chars/player.png, 4x2 grid):
# 0 down, 1 down-right, 2 right, 3 up-right,
# 4 up, 5 up-left, 6 left, 7 down-left.
func _set_frame() -> void:
	if _sprite == null:
		return
	var f := 0
	if facing == Vector2i(0, 1):
		f = 0
	elif facing == Vector2i(1, 1):
		f = 1
	elif facing == Vector2i(1, 0):
		f = 2
	elif facing == Vector2i(1, -1):
		f = 3
	elif facing == Vector2i(0, -1):
		f = 4
	elif facing == Vector2i(-1, -1):
		f = 5
	elif facing == Vector2i(-1, 0):
		f = 6
	elif facing == Vector2i(-1, 1):
		f = 7
	_sprite.region_rect = Rect2((f % 4) * FRAME_W, (f / 4) * FRAME_H, FRAME_W, FRAME_H)


func _center(t: Vector2i) -> Vector2:
	var ts := zone.tile_size if zone != null else 16
	return Vector2((t.x + 0.5) * ts, (t.y + 0.5) * ts)
