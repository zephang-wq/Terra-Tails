## DialogueBox — Black-style bottom dialogue panel (CanvasLayer).
##
## Shows lines one at a time; advance with E, Enter, Space, Z, or a left
## click anywhere on the panel. Emits `closed` once the final line is
## dismissed. While open, the panel swallows nothing — but the owning Main
## gates player input on `is_open()`.
class_name DialogueBox
extends CanvasLayer

signal closed

const ADVANCE_KEYS := [KEY_E, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_Z]
const PANEL_TEX := "res://assets/ui/panel.png"
const CURSOR_TEX := "res://assets/ui/cursor.png"

var _panel: Panel
var _name: Label
var _text: Label
var _arrow: TextureRect
var _tween: Tween

var _root: Control
var _open := false
var _lines: Array[String] = []
var _index := 0


func _ready() -> void:
	layer = 10

	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)

	_panel = Panel.new()
	_panel.position = Vector2(80, 470)
	_panel.size = Vector2(1120, 220)
	var style := StyleBoxTexture.new()
	style.texture = load(PANEL_TEX)
	# Godot 4.8: nine-slice borders live on the texture margins (border_* is gone).
	style.set_texture_margin_all(3)
	_panel.add_theme_stylebox_override("panel", style)
	# A left click anywhere on the panel advances the dialogue. gui_input
	# bubbles up from the labels to the panel, so one handler covers all of it.
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel.gui_input.connect(_on_panel_input)
	_root.add_child(_panel)

	var vbox := VBoxContainer.new()
	vbox.position = Vector2(18, 14)
	vbox.size = Vector2(1084, 192)
	vbox.add_theme_constant_override("separation", 6)
	_panel.add_child(vbox)

	_name = Label.new()
	_name.add_theme_font_size_override("font_size", 20)
	_name.add_theme_color_override("font_color", Color(0.98, 0.87, 0.45))
	vbox.add_child(_name)

	_text = Label.new()
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.add_theme_font_size_override("font_size", 22)
	_text.add_theme_color_override("font_color", Color(0.95, 0.96, 1.0))
	vbox.add_child(_text)

	# Cursor sprite (right-pointing arrow) rotated 90° CW = "continue" marker.
	_arrow = TextureRect.new()
	_arrow.texture = load(CURSOR_TEX)
	_arrow.size = Vector2(16, 16)
	_arrow.rotation = PI / 2.0
	_arrow.size_flags_horizontal = Control.SIZE_SHRINK_END
	_arrow.visible = false
	vbox.add_child(_arrow)

	# The panel stays hidden until begin() opens a dialogue; closing hides it again.
	_root.visible = false


## Whether a dialogue is currently showing.
func is_open() -> bool:
	return _open


## Present `lines` (one at a time). An empty `speaker` hides the name line.
## With zero lines, closes immediately (emits `closed`).
## Named `begin` because `show()` collides with CanvasLayer.show().
func begin(speaker: String, lines: Array[String]) -> void:
	# Rebuild element-by-element into a fresh typed array; a bare
	# `.duplicate()`/assignment from an untyped source is rejected by
	# Godot 4.8 when the target is Array[String].
	var copy: Array[String] = []
	for l in lines:
		copy.append(str(l))
	_lines = copy
	_index = 0
	_name.visible = not speaker.is_empty()
	_name.text = speaker
	_open = _lines.size() > 0
	_root.visible = _open
	if _open:
		_text.text = str(_lines[0])
		_start_blink()
		_arrow.visible = true
	else:
		_arrow.visible = false
		closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if not _open:
		return
	var k := event as InputEventKey
	if k == null or not k.pressed or k.echo:
		return
	if k.keycode in ADVANCE_KEYS:
		_advance()
		# The key is ours while the panel is open: stop it propagating so
		# Main's face+press interact can't retrigger in the same frame
		# (closing on the last line must not immediately reopen dialogue).
		get_viewport().set_input_as_handled()


## Mouse: left-click the panel to advance (same path as the E/Enter/Space/Z keys).
func _on_panel_input(event: InputEvent) -> void:
	if not _open:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_advance()
		get_viewport().set_input_as_handled()


func _advance() -> void:
	_index += 1
	if _index >= _lines.size():
		_open = false
		_arrow.visible = false
		_root.visible = false
		_stop_blink()
		closed.emit()
	else:
		_text.text = str(_lines[_index])


func _start_blink() -> void:
	_stop_blink()
	_arrow.modulate.a = 1.0
	_tween = create_tween()
	_tween.set_loops()
	_tween.tween_property(_arrow, "modulate:a", 0.25, 0.4)
	_tween.tween_property(_arrow, "modulate:a", 1.0, 0.4)


func _stop_blink() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = null
