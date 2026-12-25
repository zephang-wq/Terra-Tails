## Encounters — wild encounter tables and the step-based encounter roll.
##
## Zone entry shape:
##   { "species_id": String, "weight": int, "level_min": int, "level_max": int }
##
## Step rule (documented): one roll happens every 2 steps; each roll is a 10%
## chance to trigger an encounter in the current zone.
extends Node

const ROLL_EVERY_STEPS := 2
const ROLL_CHANCE := 0.10

var current_zone: String = ""
var _steps := 0

const ZONES := {
	"seawall_route": [
		# Rare storm encounter — the only wild legendary (see its species description).
		{ "species_id": "drakewing", "weight": 4, "level_min": 14, "level_max": 18 },
		{ "species_id": "tidepinch", "weight": 60, "level_min": 3, "level_max": 5 },
		{ "species_id": "reefguard", "weight": 25, "level_min": 3, "level_max": 5 },
		{ "species_id": "driftpod", "weight": 20, "level_min": 3, "level_max": 5 },
		{ "species_id": "anvil_golem", "weight": 10, "level_min": 5, "level_max": 6 },
		{ "species_id": "tidefang", "weight": 10, "level_min": 5, "level_max": 6 },
	],
	"crestgate_quarry": [
		{ "species_id": "anvil_golem", "weight": 40, "level_min": 5, "level_max": 7 },
		{ "species_id": "granitepup", "weight": 20, "level_min": 4, "level_max": 6 },
		{ "species_id": "quarrylith", "weight": 30, "level_min": 4, "level_max": 6 },
		{ "species_id": "emberwraith", "weight": 15, "level_min": 5, "level_max": 7 },
		{ "species_id": "mindstone", "weight": 15, "level_min": 5, "level_max": 7 },
		{ "species_id": "fistpup", "weight": 30, "level_min": 3, "level_max": 5 },
		{ "species_id": "cliffhorn", "weight": 10, "level_min": 6, "level_max": 7 },
	],
	"brinemouth_docks": [
		{ "species_id": "brinemite", "weight": 35, "level_min": 4, "level_max": 6 },
		{ "species_id": "kelpfin", "weight": 30, "level_min": 4, "level_max": 6 },
		{ "species_id": "brineoracle", "weight": 15, "level_min": 5, "level_max": 7 },
		{ "species_id": "ironmaw", "weight": 15, "level_min": 5, "level_max": 6 },
		{ "species_id": "rustclaw", "weight": 15, "level_min": 4, "level_max": 6 },
		{ "species_id": "tidegolem", "weight": 15, "level_min": 5, "level_max": 7 },
		{ "species_id": "sludgegolem", "weight": 15, "level_min": 4, "level_max": 6 },
	],
	"gridhall": [
		{ "species_id": "staticrat", "weight": 40, "level_min": 4, "level_max": 6 },
		{ "species_id": "statichowl", "weight": 20, "level_min": 4, "level_max": 6 },
		{ "species_id": "rivetpup", "weight": 20, "level_min": 4, "level_max": 6 },
		{ "species_id": "plasmawisp", "weight": 15, "level_min": 5, "level_max": 6 },
		{ "species_id": "sparkmoth", "weight": 30, "level_min": 5, "level_max": 6 },
		{ "species_id": "stormhornet", "weight": 15, "level_min": 5, "level_max": 6 },
		{ "species_id": "ironkit", "weight": 30, "level_min": 4, "level_max": 6 },
		{ "species_id": "flamegolem", "weight": 15, "level_min": 5, "level_max": 7 },
	],
	"saltgrass_marsh": [
		{ "species_id": "marshwisp", "weight": 50, "level_min": 4, "level_max": 6 },
		{ "species_id": "reedstallion", "weight": 30, "level_min": 4, "level_max": 6 },
		{ "species_id": "quillhorn", "weight": 20, "level_min": 4, "level_max": 6 },
		{ "species_id": "nightbloom", "weight": 15, "level_min": 5, "level_max": 6 },
		{ "species_id": "mossback", "weight": 15, "level_min": 4, "level_max": 6 },
		{ "species_id": "venomkit", "weight": 15, "level_min": 4, "level_max": 6 },
		{ "species_id": "staticrat", "weight": 20, "level_min": 3, "level_max": 5 },
		{ "species_id": "toxinwing", "weight": 10, "level_min": 6, "level_max": 7 },
	],
	"saltgrass_hollow": [
		{ "species_id": "gloomkit", "weight": 35, "level_min": 5, "level_max": 7 },
		{ "species_id": "duskheron", "weight": 20, "level_min": 5, "level_max": 7 },
		{ "species_id": "hollowkit", "weight": 35, "level_min": 5, "level_max": 7 },
		{ "species_id": "wispkit", "weight": 15, "level_min": 5, "level_max": 7 },
		{ "species_id": "duskpup", "weight": 15, "level_min": 5, "level_max": 7 },
		{ "species_id": "hollowwail", "weight": 10, "level_min": 6, "level_max": 7 },
		{ "species_id": "nightfang", "weight": 10, "level_min": 6, "level_max": 7 },
	],
	"verdmere_grove": [
		{ "species_id": "budlet", "weight": 30, "level_min": 20, "level_max": 22 },
		{ "species_id": "marshwisp", "weight": 20, "level_min": 21, "level_max": 23 },
		{ "species_id": "thornbramble", "weight": 10, "level_min": 22, "level_max": 24 },
	],
	"brawlgate_den": [
		{ "species_id": "fistpup", "weight": 30, "level_min": 23, "level_max": 25 },
		{ "species_id": "warbrute", "weight": 20, "level_min": 24, "level_max": 26 },
		{ "species_id": "ironjaw", "weight": 10, "level_min": 25, "level_max": 27 },
	],
	"lucid_spire": [
		{ "species_id": "mindsprite", "weight": 30, "level_min": 26, "level_max": 28 },
		{ "species_id": "mindstone", "weight": 20, "level_min": 27, "level_max": 29 },
		{ "species_id": "plasmawisp", "weight": 10, "level_min": 28, "level_max": 30 },
	],
	"wyrmkeep_peak": [
		{ "species_id": "wyrmkit", "weight": 30, "level_min": 29, "level_max": 31 },
		{ "species_id": "skybellow", "weight": 20, "level_min": 30, "level_max": 32 },
		{ "species_id": "tempestwyrm", "weight": 10, "level_min": 31, "level_max": 33 },
	],
	"tidewright_sanctum": [
		{ "species_id": "tidepinch", "weight": 30, "level_min": 32, "level_max": 34 },
		{ "species_id": "brinemite", "weight": 20, "level_min": 33, "level_max": 35 },
		{ "species_id": "saltvenom", "weight": 10, "level_min": 34, "level_max": 36 },
	],
	"champion_hall": [
		{ "species_id": "cinderpup", "weight": 20, "level_min": 33, "level_max": 35 },
		{ "species_id": "frostling", "weight": 20, "level_min": 33, "level_max": 35 },
		{ "species_id": "peckling", "weight": 20, "level_min": 33, "level_max": 35 },
	],
}


## Enter a zone (resets the step counter). Empty string clears it.
func set_zone(zone: String) -> void:
	current_zone = zone
	_steps = 0


## Get the raw zone table. Returns [] for unknown zones.
func get_zone(zone: String) -> Array:
	return (ZONES.get(zone, []))


## Weighted roll of one entry from the zone (random level within range).
## Returns a copy of the entry with "level" filled in, or {} if the zone is
## unknown or empty.
func roll_encounter(zone: String, rng: RandomNumberGenerator) -> Dictionary:
	var table: Array = get_zone(zone)
	if table.is_empty():
		return {}
	var total := 0
	for e in table:
		total += int(e.get("weight", 0))
	if total <= 0:
		return {}
	var roll := rng.randi_range(1, total)
	var picked: Dictionary = table[0]
	for e in table:
		roll -= int(e.get("weight", 0))
		if roll <= 0:
			picked = e
			break
	var out := picked.duplicate()
	var lmin := int(picked.get("level_min", 1))
	var lmax := int(picked.get("level_max", lmin))
	out["level"] = rng.randi_range(lmin, max(lmin, lmax))
	return out


## Advance the step counter by 1. Returns true if this step triggered an
## encounter (10% every 2 steps, per the documented rule above).
func on_step() -> bool:
	_steps += 1
	if _steps % ROLL_EVERY_STEPS != 0:
		return false
	if current_zone.is_empty():
		return false
	return randf() < ROLL_CHANCE
