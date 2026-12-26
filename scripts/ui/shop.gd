## Shop — the town item-shop panel (CanvasLayer).
##
## Modeled on DialogueBox: full-window shop listing every item for sale
## (from GameData) with its price and the amount owned. Browse with
## W/S/Up/Down or by hovering a row, buy with E/Enter/Space/Z or by
## clicking a row, close with Q/Escape. Purchases debit gold via
## GameState.spend() and stack into the bag via add_item().
##
## UI is "Black-style" per docs/STYLE.md §7: a flat slate panel with a crisp
## 2-px ink border, bright-fill text with a dark ink outline (the same
## readability convention as the title screen and the map-name HUD), a clear
## selection highlight, and a dimmed "can't afford" state — all within the
## fixed 24-color palette.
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
const CURSOR_TEX := "res://assets/ui/cursor.png"
const ICONS_DIR := "res://assets/ui/icons/"
const ROW_X := 18.0
const ROW_Y := 70.0
const ROW_H := 64.0

# --- House palette (docs/STYLE.md §2, the 24-color palette) ---
const C_INK := Color("#14161F")     # ink      — outlines, text ink, deepest shadow
const C_SLATE := Color("#2A2D3E")   # slate    — panel fill
const C_STEEL := Color("#3D4451")   # steel    — selection highlight (one step up)
const C_SNOW := Color("#F2F4F8")    # snow     — bright base text
const C_SPARK := Color("#F2C14E")   # spark    — gold / selected / price
const C_CHALK := Color("#D7DDE6")   # chalk    — secondary text
const C_MIST := Color("#9AA3B2")    # mist     — dimmed "can't afford" text

var _panel: Panel
var _speaker_label: Label
var _gold_coin: TextureRect
var _gold_label: Label
var _msg: Label
var _rows: Array = []   # [{ "box", "marker", "icon", "name", "price", "owned", "price_value" }]
var _ids: Array = []    # item ids in display order

var _root: Control
var _open := false
var _index := 0


func _ready() -> void:
	layer = 10

	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)

	# Flat slate panel with a crisp 2-px ink border (STYLE.md §7): a solid
	# palette fill, no gradient, no bevel, no drop shadow.
	_panel = Panel.new()
	_panel.position = PANEL_POS
	_panel.size = PANEL_SIZE
	var style := StyleBoxFlat.new()
	style.bg_color = C_SLATE
	style.border_width_left = 2
	style.border_width_top = 2
	style.border_width_right = 2
	style.border_width_bottom = 2
	style.border_color = C_INK
	_panel.add_theme_stylebox_override("panel", style)
	_root.add_child(_panel)

	# Shop title — bright snow fill + ink outline (title.gd convention).
	_speaker_label = Label.new()
	_speaker_label.position = Vector2(18, 12)
	_speaker_label.size = Vector2(PANEL_SIZE.x - 36, 28)
	_speaker_label.add_theme_font_size_override("font_size", 22)
	_apply_text_style(_speaker_label, C_SNOW, 6)
	_panel.add_child(_speaker_label)

	# Gold coin + total, top-right.
	_gold_coin = TextureRect.new()
	_gold_coin.texture = load(ICONS_DIR + "coin.png")
	_gold_coin.position = Vector2(PANEL_SIZE.x - 232, 20)
	_gold_coin.size = Vector2(16, 16)
	_panel.add_child(_gold_coin)

	_gold_label = Label.new()
	_gold_label.position = Vector2(PANEL_SIZE.x - 210, 16)
	_gold_label.size = Vector2(180, 24)
	_gold_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_gold_label.add_theme_font_size_override("font_size", 18)
	_apply_text_style(_gold_label, C_SPARK, 4)
	_panel.add_child(_gold_label)

	# Feedback line (buy result / failure) above the key hint.
	_msg = Label.new()
	_msg.position = Vector2(20, PANEL_SIZE.y - 78)
	_msg.size = Vector2(PANEL_SIZE.x - 40, 24)
	_msg.visible = false
	_msg.add_theme_font_size_override("font_size", 18)
	_apply_text_style(_msg, C_SNOW, 4)
	_panel.add_child(_msg)

	# Key hint, bottom-left.
	var hint := Label.new()
	hint.position = Vector2(20, PANEL_SIZE.y - 44)
	hint.size = Vector2(PANEL_SIZE.x - 40, 22)
	hint.text = "W/S or hover: browse    E or click: buy    Q: leave"
	hint.add_theme_font_size_override("font_size", 15)
	_apply_text_style(hint, C_CHALK, 3)
	_panel.add_child(hint)

	# The panel stays hidden until begin() opens the shop; close() hides it again.
	_root.visible = false


## Bright fill + dark ink outline — the readability convention shared by the
## title screen (title.gd) and the map-name HUD (main.gd _build_hud()).
func _apply_text_style(label: Label, fill: Color, outline: int) -> void:
	label.add_theme_color_override("font_color", fill)
	label.add_theme_color_override("font_outline_color", C_INK)
	label.add_theme_constant_override("outline_size", outline)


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
	_reset_cursor()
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


## Mouse: hovering a row moves the selection there (same highlight as W/S).
func _on_row_entered(index: int) -> void:
	if not _open or index >= _rows.size():
		return
	if index != _index:
		_index = index
		_refresh()
	_set_cursor_hand()


func _on_row_exited() -> void:
	_reset_cursor()


## Mouse: left-click a row to buy it (same path as the E/Enter/Space/Z keys).
func _on_row_input(event: InputEvent, index: int) -> void:
	if not _open:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_index = index
		_buy()
		get_viewport().set_input_as_handled()


func _set_cursor_hand() -> void:
	Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND)


func _reset_cursor() -> void:
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)


## Gold line + owned counts + selection highlight + can't-afford dimming.
func _refresh() -> void:
	_gold_label.text = "Gold: " + str(GameState.gold)
	var gold := GameState.gold
	for i in _rows.size():
		var r: Dictionary = _rows[i]
		var owned := int(GameState.bag.get(str(_ids[i]), 0))
		var selected := i == _index
		var can_afford := gold >= int(r.get("price_value", 0))

		(r["owned"] as Label).text = "x" + str(owned)
		(r["marker"] as TextureRect).visible = selected

		# Selection highlight: a solid steel fill (one step above the slate
		# panel) under the current row, with a thin ink left edge.
		var bg := StyleBoxFlat.new()
		if selected:
			bg.bg_color = C_STEEL
			bg.border_width_left = 2
			bg.border_color = C_INK
		(r["box"] as PanelContainer).add_theme_stylebox_override("panel", bg)

		# Text fill: selected → spark (gold highlight); affordable → snow
		# (name) / spark (price) / chalk (owned); can't afford → mist so the
		# row reads as unavailable.
		var name_fill := C_MIST
		var price_fill := C_MIST
		var owned_fill := C_MIST
		if can_afford:
			name_fill = C_SNOW
			price_fill = C_SPARK
			owned_fill = C_CHALK
		if selected:
			name_fill = C_SPARK
			price_fill = C_SPARK
			owned_fill = C_SPARK

		(r["name"] as Label).add_theme_color_override("font_color", name_fill)
		(r["price"] as Label).add_theme_color_override("font_color", price_fill)
		(r["owned"] as Label).add_theme_color_override("font_color", owned_fill)

		# Dim the icon to match a can't-afford row.
		var icon := r["icon"] as Control
		if icon is CanvasItem:
			(icon as CanvasItem).modulate = Color(1, 1, 1, 0.4 if not can_afford else 1.0)


func _make_row(_id: String, name: String, price: int) -> Dictionary:
	# PanelContainer gives the row a restyleable background (selection
	# highlight) while the inner HBox keeps the columns aligned.
	var box := PanelContainer.new()
	box.position = Vector2(ROW_X, ROW_Y + float(_rows.size()) * ROW_H)
	box.size = Vector2(PANEL_SIZE.x - 2 * ROW_X, ROW_H - 12)
	# Mouse support: this row is hover-selectable and click-to-buy. gui_input
	# reaches the deepest control under the cursor and bubbles up to the row,
	# so one handler here covers the whole row (icon, labels, gaps).
	# `_rows.size()` is this row's index (begin() appends it after this call).
	box.mouse_filter = Control.MOUSE_FILTER_STOP
	box.mouse_entered.connect(_on_row_entered.bind(_rows.size()))
	box.mouse_exited.connect(_on_row_exited)
	box.gui_input.connect(_on_row_input.bind(_rows.size()))
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0, 0, 0, 0)
	bg.content_margin_left = 12
	bg.content_margin_right = 12
	bg.content_margin_top = 4
	bg.content_margin_bottom = 4
	box.add_theme_stylebox_override("panel", bg)
	_panel.add_child(box)

	var inner := HBoxContainer.new()
	inner.add_theme_constant_override("separation", 10)
	box.add_child(inner)

	var marker := TextureRect.new()
	marker.texture = load(CURSOR_TEX)
	marker.custom_minimum_size = Vector2(16, 16)
	marker.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	marker.size = Vector2(16, 16)
	marker.visible = false
	inner.add_child(marker)

	var icon := _make_item_icon(_id)
	inner.add_child(icon)

	var name_label := Label.new()
	name_label.text = name
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_label.add_theme_font_size_override("font_size", 20)
	inner.add_child(name_label)

	var price_label := Label.new()
	price_label.text = str(price) + " g"
	price_label.custom_minimum_size = Vector2(90, 0)
	price_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	price_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	price_label.add_theme_font_size_override("font_size", 18)
	inner.add_child(price_label)

	var owned_label := Label.new()
	owned_label.custom_minimum_size = Vector2(56, 0)
	owned_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	owned_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	owned_label.add_theme_font_size_override("font_size", 18)
	inner.add_child(owned_label)

	return {
		"box": box,
		"marker": marker,
		"icon": icon,
		"name": name_label,
		"price": price_label,
		"owned": owned_label,
		"price_value": price,
	}


## The row's item icon (balls/balms all have kit icons). Falls back to an
## empty 20px slot so column alignment holds if an icon file is missing.
func _make_item_icon(id: String) -> Control:
	var path := ICONS_DIR + id + ".png"
	if ResourceLoader.exists(path):
		var tex := TextureRect.new()
		tex.texture = load(path)
		tex.custom_minimum_size = Vector2(20, 20)
		tex.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		tex.size = Vector2(16, 16)
		return tex
	var slot := Control.new()
	slot.custom_minimum_size = Vector2(20, 0)
	return slot


func _clear_rows() -> void:
	# Each row's PanelContainer is the top-level node holding its whole
	# subtree, so freeing it frees the marker/icon/labels too.
	for r in _rows:
		var box := (r as Dictionary).get("box") as Node
		if box != null and is_instance_valid(box):
			box.queue_free()
	_rows.clear()
