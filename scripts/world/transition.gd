## Transition — full-screen fade used to swap between zones.
##
## Usage: create one instance, add it to the tree, then
##   transition.start(Callable(self, "_enter_zone").bind(zone_id, tile))
## fades out to the house color, runs the callback (the zone swap), then
## fades back in. GDScript has no try/catch, so the fade-in is scheduled
## BEFORE the swap runs: even if the callback raises, the engine logs the
## error and the already-scheduled fade-in completes, so a broken swap can
## never leave the screen stuck black.
##
## Headless-safe: plain nodes + Tweens; no rendering, input, or real-time
## assumptions that would break under GUT's headless runner.
class_name Transition
extends CanvasLayer

## Fade duration per direction, seconds.
const FADE_SECONDS := 0.3
## House fade color (#14161F — same ink as the battle background).
const FADE_COLOR := Color("#14161F")
## Drawn above the world and the HUD so the fade covers everything.
const TRANSITION_LAYER := 100

var _rect: ColorRect
var _busy := false


func _ready() -> void:
	layer = TRANSITION_LAYER
	_rect = ColorRect.new()
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_STOP
	_rect.color = FADE_COLOR
	_rect.modulate.a = 0.0
	add_child(_rect)


## True while a fade-out -> swap -> fade-in cycle is in flight.
func is_busy() -> bool:
	return _busy


## Run the swap: fade out, call `callback`, fade in. `callback` may be a
## Callable or null. Errors from the callback are contained — the fade-in
## always runs so the screen is never held black.
func start(callback: Callable = Callable()) -> void:
	if _busy:
		push_warning("Transition.start: already fading; ignoring")
		return
	_busy = true
	_rect.modulate.a = 0.0
	var tween := create_tween()
	tween.tween_property(_rect, "modulate:a", 1.0, FADE_SECONDS)
	tween.tween_callback(_complete.bind(callback))


func _complete(callback: Callable) -> void:
	# Fade-in first, swap second: a raising callback unwinds the call stack
	# (nothing in GDScript can catch it), but the tween is already scheduled,
	# so the screen still comes back. The swap is a synchronous tree change,
	# so the visible order is unchanged: fade out, swap, fade in.
	_fade_in()
	if callback.is_null():
		return
	callback.call()


## Fade the screen back in and release the busy flag.
func _fade_in() -> void:
	var tween := create_tween()
	tween.tween_property(_rect, "modulate:a", 0.0, FADE_SECONDS)
	tween.tween_callback(_release)


func _release() -> void:
	_busy = false
