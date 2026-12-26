## Shop — the town item-shop panel (CanvasLayer).
##
## Modeled on DialogueBox: full-window shop listing every item for sale
## (from GameData) with its price and the amount owned. Browse with
## W/S/Up/Down, buy with E/Enter/Space/Z, close with Q/Escape. Purchases
## debit gold via GameState.spend() and stack into the bag via add_item().
##
## Emits `closed` when the player leaves; the owning Main gates player
## input while `is_open()`.
class_name Shop
extends CanvasLayer

signal closed

const BUY_KEYS := [KEY_E, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_Z]
const CLOSE_KEYS := [KEY_Q, KEY_ESCAPE]
const NAV_UP_KEYS := [KEY_W, KEY_UP]
const NAV_DOWN_KEYS := [KEY_S, KEY_DOWN]

const PANEL_POS := Vector2(80, 100)
const PANEL_SIZE := Vector2(1120, 500)
const PANEL_TEX := "res://assets/ui/panel.png"
const CURSOR_TEX := "res://assets/ui/cursor.png"
const ICONS_DIR := "res://assets/ui/icons/"
const ROW_X := 18.0
const ROW_Y := 70.0
const ROW_H := 64.0

var _panel: Panel
var _speaker_label: Label
var _gold_coin: TextureRect
var _gold_label: Label
var _msg: Label
var _rows: Array = []   # [{ "marker": TextureRect, "icon": Control, "name": Label, "price": Label, "owned": Label }]
var _ids: Array = []    # item ids in display order

var _root: Control
var _open := false
var _index := 0


func _ready() -> void:
	layer = 10

	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)

	_panel = Panel.new()
	_panel.position = PANEL_POS
	_panel.size = PANEL_SIZE
	var style := StyleBoxTexture.new()
	style.texture = load(PANEL_TEX)
	# Godot 4.8: nine-slice borders live on the texture margins (border_* is gone).
	style.set_texture_margin_all(3)
	_panel.add_theme_stylebox_override("panel", style)
	_root.add_child(_panel)

	_speaker_label = Label.new()
	_speaker_label.position = Vector2(18, 14)
	_speaker_label.add_theme_font_size_override("font_size", 20)
	_speaker_label.add_theme_color_override("font_color", Color(0.98, 0.87, 0.45))
	_panel.add_child(_speaker_label)

	_gold_coin = TextureRect.new()
	_gold_coin.texture = load(ICONS_DIR + "coin.png")
	_gold_coin.position = Vector2(PANEL_SIZE.x - 318 + 4, 18)
	_gold_coin.size = Vector2(16, 16)
	_panel.add_child(_gold_coin)

	_gold_label = Label.new()
	_gold_label.position = Vector2(PANEL_SIZE.x - 318, 16)
	_gold_label.size = Vector2(300, 24)
	_gold_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_gold_label.add_theme_font_size_override("font_size", 18)
	_gold_label.add_theme_color_override("font_color", Color(0.95, 0.96, 1.0))
	_panel.add_child(_gold_label)

	_msg = Label.new()
	_msg.position = Vector2(18, PANEL_SIZE.y - 66)
	_msg.visible = false
	_msg.add_theme_font_size_override("font_size", 18)
	_msg.add_theme_color_override("font_color", Color(0.95, 0.96, 1.0))
	_panel.add_child(_msg)

	var hint := Label.new()
	hint.position = Vector2(18, PANEL_SIZE.y - 34)
	hint.text = "W/S: browse    E: buy    Q: leave"
	hint.add_theme_font_size_override("font_size", 15)
	hint.add_theme_color_override("font_color", Color(0.75, 0.8, 0.9, 0.9))
	_panel.add_child(hint)

	# The panel stays hidden until begin() opens the shop; close() hides it again.
	_root.visible = false


## Whether the shop panel is currently open.
func is_open() -> bool:
	return _open


## Open the shop for `speaker`. Item list comes from GameData (balls and
## heals, in data order). Emits `closed` immediately when there is nothing
## to sell, mirroring DialogueBox.begin().
func begin(speaker: String) -> void:
	_speaker_label.text = speaker + "'s Shop"
	_msg.text = ""
	_msg.visible = false
	_clear_rows()

	# Dict keys preserve JSON order (balls by tier, then heals) — deterministic.
	_ids = GameData.items.keys()
	for id in _ids:
		var it: Dictionary = GameData.items[id]
		_rows.append(_make_row(str(id), str(it.get("name", "?")), int(it.get("price", 0))))

	_index = 0
	_open = _ids.size() > 0
	_root.visible = _open
	if _open:
		_refresh()
	else:
		closed.emit()


## Leave the shop. Emits `closed` (once).
func close() -> void:
	if not _open:
		return
	_open = false
	_root.visible = false
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if not _open:
		return
	var k := event as InputEventKey
	if k == null or not k.pressed or k.echo:
		return
	var handled := false
	if k.keycode in NAV_UP_KEYS:
		_move(-1)
		handled = true
	elif k.keycode in NAV_DOWN_KEYS:
		_move(1)
		handled = true
	elif k.keycode in BUY_KEYS:
		_buy()
		handled = true
	elif k.keycode in CLOSE_KEYS:
		close()
		handled = true
	if handled:
		# The key is ours while the shop is open: stop it propagating so
		# Main's face+press interact can't retrigger in the same frame
		# (closing on E/Q must not immediately reopen the shop or start a
		# dialogue).
		get_viewport().set_input_as_handled()


func _move(delta: int) -> void:
	if _rows.is_empty():
		return
	_index = wrapi(_index + delta, 0, _rows.size())
	_refresh()


func _buy() -> void:
	var id := str(_ids[_index])
	var it: Dictionary = GameData.get_item(id)
	var price := int(it.get("price", 0))
	var name := str(it.get("name", id))
	if not GameState.has_enough_gold(price):
		_msg.text = "Not enough gold for the " + name + "."
	else:
		GameState.spend(price)
		GameState.add_item(id, 1)
		_msg.text = "Bought " + name + "! (-" + str(price) + " g)"
	_msg.visible = true
	_refresh()


## Gold line + owned counts + the selection highlight.
func _refresh() -> void:
	_gold_label.text = "Gold: " + str(GameState.gold)
	for i in _rows.size():
		var r: Dictionary = _rows[i]
		var owned := int(GameState.bag.get(str(_ids[i]), 0))
		var selected := i == _index
		var hot := Color(0.98, 0.87, 0.45)
		var base := Color(0.95, 0.96, 1.0)
		(r["owned"] as Label).text = "x" + str(owned)
		(r["marker"] as TextureRect).visible = selected
		(r["name"] as Label).add_theme_color_override("font_color", hot if selected else base)
		(r["price"] as Label).add_theme_color_override("font_color", hot if selected else base)
		(r["owned"] as Label).add_theme_color_override("font_color", base)


func _make_row(_id: String, name: String, price: int) -> Dictionary:
	var box := HBoxContainer.new()
	box.position = Vector2(ROW_X, ROW_Y + float(_rows.size()) * ROW_H)
	box.size = Vector2(PANEL_SIZE.x - 2 * ROW_X, ROW_H - 12)
	_panel.add_child(box)

	var marker := TextureRect.new()
	marker.texture = load(CURSOR_TEX)
	marker.custom_minimum_size = Vector2(24, 0)
	marker.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	marker.size = Vector2(16, 16)
	marker.visible = false
	var icon := _make_item_icon(_id)
	var name_label := Label.new()
	name_label.text = name
	name_label.add_theme_font_size_override("font_size", 20)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var price_label := Label.new()
	price_label.text = str(price) + " g"
	price_label.add_theme_font_size_override("font_size", 18)
	var owned_label := Label.new()
	owned_label.add_theme_font_size_override("font_size", 18)

	box.add_child(marker)
	box.add_child(icon)
	box.add_child(name_label)
	box.add_child(spacer)
	box.add_child(price_label)
	box.add_child(owned_label)
	return { "marker": marker, "icon": icon, "name": name_label, "price": price_label, "owned": owned_label }


## The row's item icon (balls/balms all have kit icons). Falls back to an
## empty 24px slot so column alignment holds if an icon file is missing.
func _make_item_icon(id: String) -> Control:
	var path := ICONS_DIR + id + ".png"
	if ResourceLoader.exists(path):
		var tex := TextureRect.new()
		tex.texture = load(path)
		tex.custom_minimum_size = Vector2(24, 0)
		tex.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		tex.size = Vector2(16, 16)
		return tex
	var slot := Control.new()
	slot.custom_minimum_size = Vector2(24, 0)
	return slot


func _clear_rows() -> void:
	for r in _rows:
		for key in (r as Dictionary).keys():
			((r as Dictionary)[key] as Node).queue_free()
	_rows.clear()
