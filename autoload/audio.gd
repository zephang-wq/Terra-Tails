## Audio — audio bus / music / SFX facade.
##
## M0 is a stub: calls are no-ops so battle and world code can already call
## `Audio.play_music(...)` / `Audio.play_sfx(...)` unconditionally.
##
## M4 intent:
## - Create an AudioBusLayout with buses: Master -> { Music, SFX, Ambience }.
## - `play_music(id)` crossfades a looping AudioStreamPlayer2D (world) or
##   3D-free player (battle) from a small `res://audio/music/` library.
## - `play_sfx(id)` fires a one-shot player from `res://audio/sfx/`.
## - `setup_buses()` loads/creates the bus layout from `res://audio/buses.tres`.
extends Node


## Play (or switch to) a music track by library id. No-op in M0.
func play_music(id: String) -> void:
	print_verbose("Audio.play_music(%s) [M0 stub]" % id)


## Play a one-shot sound effect by library id. No-op in M0.
func play_sfx(id: String) -> void:
	print_verbose("Audio.play_sfx(%s) [M0 stub]" % id)


## Set up buses. No-op in M0 (see M4 intent in the header).
func setup_buses() -> void:
	pass
