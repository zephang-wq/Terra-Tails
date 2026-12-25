## GameState — the mutable, player-owned world state: party, box, bag, gold, flags.
##
## Creature instance shape (documented contract, used by saves and battle):
##   {
##     "species_id": String,   # key into GameData.species
##     "level": int,           # 1..100
##     "xp": int,              # cumulative XP toward the NEXT level
##     "hp": int,              # current HP (1..max_hp)
##     "stats": {              # derived at creation via StatCalc
##       "hp": int, "atk": int, "def": int,
##       "spa": int, "spd": int, "spe": int
##     },
##     "moves": Array[String], # move ids currently known (ordered)
##     "max_hp": int,
##     "pp": Dictionary,       # move_id -> remaining PP (max always from GameData.moves)
##     "status": String,       # "none"|"poison"|"burn"|"sleep"|"freeze"|"paralyze"
##     "atk_buff": int,        # battle-managed atk stage (reset to 0 on battle start/switch)
##     "def_buff": int,        # battle-managed def stage (reset to 0 on battle start/switch)
##   }
extends Node

const MAX_PARTY := 6
const BOX_SIZE := 60

## Fresh-game economy grant (applied by main.gd when the party starts empty).
const STARTING_GOLD := 300
const STARTING_BAG := {
	"drift_ball": 5,
	"silt_balm": 2,
}

var party: Array = []
var box: Array = []
var bag: Dictionary = {}
var gold := 0
var flags: Dictionary = {}
var dex_seen: Array[String] = []
var dex_caught: Array[String] = []
# Gym badge ids the player has earned (e.g. "crestgate_quarry"), in award order.
# Membership is what gates forward portals (see main.gd).
var badges: Array[String] = []

## Player overworld position (zone id + tile coordinate [x, y]).
var player_zone := "portmery"
var player_tile := Vector2i(16, 12)


## Wipe all state and start a fresh game.
func new_game() -> void:
	party.clear()
	box.clear()
	bag.clear()
	gold = 0
	flags.clear()
	dex_seen.clear()
	dex_caught.clear()
	badges.clear()
	player_zone = "portmery"
	player_tile = Vector2i(16, 12)


## --- Bag ----------------------------------------------------------------

## Add `count` of an item to the bag (stacks).
func add_item(id: String, count: int = 1) -> void:
	bag[id] = int(bag.get(id, 0)) + count


## Whether the bag holds at least `count` of an item.
func has_item(id: String, count: int = 1) -> bool:
	return int(bag.get(id, 0)) >= count


## Consume `count` of an item. Mutates the bag only on success; drops the
## stack entry entirely when it reaches zero.
func consume_item(id: String, count: int = 1) -> bool:
	if not has_item(id, count):
		return false
	var left := int(bag[id]) - count
	if left <= 0:
		bag.erase(id)
	else:
		bag[id] = left
	return true


## --- Gold ---------------------------------------------------------------

func add_gold(amount: int) -> void:
	gold = maxi(gold + amount, 0)


func has_enough_gold(amount: int) -> bool:
	return gold >= amount


## Spend gold. Mutates only on success.
func spend(amount: int) -> bool:
	if not has_enough_gold(amount):
		return false
	gold -= amount
	return true


## --- Party / Box --------------------------------------------------------

## Add a creature instance to the party. Returns true on success.
## Party is capped at MAX_PARTY; refuses to overflow (caller should box).
func add_to_party(creature: Dictionary) -> bool:
	if party.size() >= MAX_PARTY:
		push_warning("GameState.add_to_party: party full (max %d)" % MAX_PARTY)
		return false
	party.append(creature)
	return true


## Move the whole party into the box, if there is room. Returns true if the
## party was evacuated; false if the box lacks space (nothing is moved).
func move_party_to_box() -> bool:
	var needed := party.size()
	if box.size() + needed > BOX_SIZE:
		push_warning("GameState.move_party_to_box: box full (size %d + %d > %d)" % [box.size(), needed, BOX_SIZE])
		return false
	for c in party:
		box.append(c)
	party.clear()
	return true


## Fully restore HP and PP, clear status, and zero battle buffs for every party member.
func heal_party() -> void:
	for i in party.size():
		var c: Dictionary = party[i]
		_rebuild_stats(c)
		c["hp"] = int(c.get("max_hp", 1))
		c["pp"] = _full_pp(c.get("moves", []))
		c["status"] = "none"
		c["atk_buff"] = 0
		c["def_buff"] = 0


## Build a fresh creature instance from species data at the given level.
func make_creature(species_id: String, level: int) -> Dictionary:
	var sp := GameData.get_species(species_id)
	if sp.is_empty():
		push_error("GameState.make_creature: unknown species '%s'" % species_id)
		return {}
	var base: Dictionary = sp.get("base_stats", {})
	var learnset: Array = sp.get("learnset", [])
	var c := {
		"species_id": species_id,
		"level": level,
		"xp": 0,
		"hp": 0,
		"stats": {
			"hp": StatCalc.hp_at_level(int(base.get("hp", 40)), level),
			"atk": StatCalc.stat_at_level(int(base.get("atk", 40)), level),
			"def": StatCalc.stat_at_level(int(base.get("def", 40)), level),
			"spa": StatCalc.stat_at_level(int(base.get("spa", 40)), level),
			"spd": StatCalc.stat_at_level(int(base.get("spd", 40)), level),
			"spe": StatCalc.stat_at_level(int(base.get("spe", 40)), level),
		},
		"moves": learnset,
		"max_hp": 0,
		"pp": _full_pp(learnset),
		"status": "none",
		"atk_buff": 0,
		"def_buff": 0,
	}
	c["max_hp"] = int(c["stats"]["hp"])
	c["hp"] = int(c["max_hp"])
	return c


## Build the full-PP map for a moves list, reading max PP from GameData.
func _full_pp(moves: Array) -> Dictionary:
	var pp: Dictionary = {}
	for mv in moves:
		var m: Dictionary = GameData.get_move(str(mv))
		pp[str(mv)] = maxi(int(m.get("pp", 1)), 1)
	return pp


func _rebuild_stats(c: Dictionary) -> void:
	var sp := GameData.get_species(str(c.get("species_id", "")))
	if sp.is_empty():
		return
	var base: Dictionary = sp.get("base_stats", {})
	var level := int(c.get("level", 1))
	var stats: Dictionary = c.get("stats", {})
	stats["hp"] = StatCalc.hp_at_level(int(base.get("hp", 40)), level)
	stats["atk"] = StatCalc.stat_at_level(int(base.get("atk", 40)), level)
	stats["def"] = StatCalc.stat_at_level(int(base.get("def", 40)), level)
	stats["spa"] = StatCalc.stat_at_level(int(base.get("spa", 40)), level)
	stats["spd"] = StatCalc.stat_at_level(int(base.get("spd", 40)), level)
	stats["spe"] = StatCalc.stat_at_level(int(base.get("spe", 40)), level)
	c["max_hp"] = int(stats["hp"])


## --- Badges ---------------------------------------------------------------

## Record a gym badge (idempotent). Returns true if this was a new award.
func add_badge(badge_id: String) -> bool:
	if badge_id == "" or has_badge(badge_id):
		return false
	badges.append(badge_id)
	return true


## True if the player holds a given badge id.
func has_badge(badge_id: String) -> bool:
	return badges.has(badge_id)
