## Boot scene (M0): confirms the project runs and data loaded.
extends Node


func _ready() -> void:
	var info: Label = $Panel/VBox/Info
	var status: Label = $Panel/VBox/Status
	var types := GameData.type_ids.size()
	info.text = "species: %d   moves: %d   types: %d" % [
		GameData.species_count,
		GameData.move_count,
		types,
	]
	status.text = "OK"
	print("Terra Tails M0 boot OK: %d species, %d moves, %d types" % [
		GameData.species_count,
		GameData.move_count,
		types,
	])
