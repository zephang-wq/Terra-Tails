## XpCalc — experience / leveling math (pure, no Node types).
##
## Documented convention: `xp_to_reach(L)` is the CUMULATIVE XP required to
## REACH level L. Therefore `xp_to_reach(1) == 0` (a level-1 creature starts
## with nothing to earn), and a creature at level L with `xp` points (XP
## earned above `xp_to_reach(L)`) needs `xp_to_reach(L+1) - xp_to_reach(L)`
## more XP to reach L+1.
class_name XpCalc
extends RefCounted


## Cumulative XP to REACH `level`. (xp_to_reach(1) == 0)
static func xp_to_reach(level: int) -> int:
	if level <= 1:
		return 0
	return 12 * level * level


## XP granted for defeating an enemy of `enemy_level` with `base_xp` yield.
static func gain(enemy_level: int, base_xp: int) -> int:
	return (enemy_level * base_xp) / 5 + 10


## Apply `gained` XP to a creature at `current_level` (with `current_xp`
## earned above its level) and return the (possibly higher) resulting level.
## Level-up threshold per level: xp_to_reach(L+1) - xp_to_reach(L).
static func next_level(current_level: int, current_xp: int, gained: int) -> int:
	var level := maxi(current_level, 1)
	var xp := maxi(current_xp, 0) + maxi(gained, 0)
	while xp >= xp_to_reach(level + 1) - xp_to_reach(level):
		xp -= xp_to_reach(level + 1) - xp_to_reach(level)
		level += 1
	return level
