## EvolutionCalc — pure evolution rules (no Node types).
##
## Species shape used here (subset of species.json):
##   { "evolve": { "level": int, "to": String } | null }
## A creature evolves once its level reaches `evolve.level` and its species
## declares a target (`evolve.to`). Final forms carry "evolve": null.
class_name EvolutionCalc
extends RefCounted


## Whether `creature` should evolve right now.
## creature: instance dict ("level": int, "species_id": String)
## species:  the creature's species dict from GameData
static func should_evolve(creature: Dictionary, species: Dictionary) -> bool:
	var ev = species.get("evolve")
	if ev == null or typeof(ev) != TYPE_DICTIONARY:
		return false
	var evd: Dictionary = ev
	if str(evd.get("to", "")).is_empty():
		return false
	return int(creature.get("level", 1)) >= int(evd.get("level", 999))


## The species id this creature would evolve into ("" for final forms).
static func target_of(species: Dictionary) -> String:
	var ev = species.get("evolve")
	if ev == null or typeof(ev) != TYPE_DICTIONARY:
		return ""
	return str((ev as Dictionary).get("to", ""))
