## Title — W1 title screen (game entry point).
##
## Bare Node + this script (same pattern as Main.tscn / main.gd): a
## full-viewport background image, a centered "Terra Tails" title, and a
## gently blinking "Press E or Click to Start" prompt. E (or Enter / Space)
## or a left click fades through the W0 Transition helper and swaps to the
## main scene.
extends Node

const MAIN_SCENE := "res://scenes/main/Main.tscn"
const IMAGE_PATH := "res://assets/ui/title.png"

# House palette (source of truth: tools/sprite_post.py): snow for the title,
# spark for the prompt, ink for the outline — the same ink the Transition
# fade runs through, so title screen, fade and overworld share one accent.
const COLOR_TITLE := Color("#F2F4F8")
const COLOR_INK := Color("#14161F")
const COLOR_PROMPT := Color("#F2C14E")

var _prompt: Label
var _transition = null  # W0 fade (Transition), created lazily (see Main)
var _starting := false  # guard against double-start while the fade is in flight


func _ready() -> void:
	_build_background()
	_build_labels()


func _build_background() -> void:
	var bg := TextureRect.new()
	bg.texture = load(IMAGE_PATH)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)


func _build_labels() -> void:
	var title := Label.new()
	title.text = "Terra Tails"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.set_anchors_preset(Control.PRESET_TOP_WIDE)
	title.offset_top = 160.0
	title.offset_bottom = 300.0
	title.add_theme_font_size_override("font_size", 88)
	title.add_theme_color_override("font_color", COLOR_TITLE)
	title.add_theme_color_override("font_outline_color", COLOR_INK)
	title.add_theme_constant_override("outline_size", 10)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(title)

	_prompt = Label.new()
	_prompt.text = "Press E or Click to Start"
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	# Top-anchored like the title. The band sits over the open water in the
	# lower-middle of the backdrop — clean, high-contrast blue — so the gold
	# prompt reads clearly against it. (The old 330..390 band landed on the
	# cluttered horizon/town and was hard to read; PRESET_FULL_RECT + a
	# positive offset_bottom pushed it past the 720px viewport and made it
	# invisible — same bug the title had.)
	_prompt.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_prompt.offset_top = 450.0
	_prompt.offset_bottom = 510.0
	_prompt.add_theme_font_size_override("font_size", 30)
	_prompt.add_theme_color_override("font_color", COLOR_PROMPT)
	_prompt.add_theme_color_override("font_outline_color", COLOR_INK)
	_prompt.add_theme_constant_override("outline_size", 6)
	_prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_prompt)

	# Gentle blink/pulse on the prompt.
	var tween := create_tween()
	tween.set_loops(INF)
	tween.tween_property(_prompt, "modulate:a", 0.45, 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(_prompt, "modulate:a", 1.0, 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _input(event: InputEvent) -> void:
	if _starting:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_E, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
				_start_game()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		# A left click anywhere on the title starts the game too (all title
		# controls are MOUSE_FILTER_IGNORE, so this always reaches us).
		_start_game()


## Start: fade to ink via the W0 Transition helper, then swap to the main
## scene. Mirrors main.gd's _swap_zone: if the fade never completes (headless,
## tween killed), force the swap so we can never be stuck on a black screen.
func _start_game() -> void:
	_starting = true
	var done := [false]
	var do_swap := func():
		if done[0]:
			return
		done[0] = true
		get_tree().change_scene_to_file(MAIN_SCENE)
	var t := _transition_node()
	if t == null or not t.has_method("start"):
		push_warning("Title: transition unavailable; swapping directly")
		do_swap.call()
		return
	t.start(do_swap)
	# Safety net: force the swap if the fade never finishes.
	await get_tree().create_timer(2.0).timeout
	if not done[0]:
		push_warning("Title: transition did not finish; forcing scene change")
		do_swap.call()


## Lazily create the transition layer (mirrors Main._transition_node).
func _transition_node() -> Node:
	if _transition != null and is_instance_valid(_transition):
		return _transition
	var t := Transition.new()
	add_child(t)
	_transition = t
	return t
