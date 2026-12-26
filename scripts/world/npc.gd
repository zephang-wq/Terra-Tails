## Npc — a static overworld character with a fixed dialogue set.
##
## Character sprites are a 4x2 grid of 16x32 frames
## (down, down-right, right, up-right / up, up-left, left, down-left;
## frame i at cell (i%4, i/4)). NPCs always face down (frame 0).
## The owning Zone positions the Npc from its tile + the zone's tile size.
class_name Npc
extends Node2D

var speaker := ""
var tile := Vector2i.ZERO
var lines: Array[String] = []
var action := ""  # e.g. "shop" — what stepping on this NPC does ("" = dialogue)
var battle := {}  # {"name": String, "team": [[species_id, level], ...]} for action == "battle"


## Configure from zone data. Call before adding to the tree.
func configure(
	sp: String,
	sprite_path: String,
	t: Vector2i,
	dialog: Array[String],
	act := "",
	bat: Dictionary = {}
) -> void:
	speaker = sp
	tile = t
	lines = dialog
	action = act
	battle = bat
	set_meta("sprite_path", sprite_path)


func _ready() -> void:
	var sp := Sprite2D.new()
	var path := str(get_meta("sprite_path", ""))
	if not path.is_empty() and ResourceLoader.exists(path):
		sp.texture = load(path)
		sp.region_enabled = true
		sp.region_rect = Rect2(0, 0, 16, 32)  # frame 0: down, 16x32
	else:
		push_error("Npc '%s': missing sprite '%s'" % [speaker, path])
	sp.centered = true
	sp.offset = Vector2(0, -8)  # feet at tile bottom (FireRed look)
	sp.z_index = Zone.CHARACTER_Z_INDEX  # reads on top of background props
	add_child(sp)
