class_name HeroAttributes
extends RefCounted
## What the level points buy (owner, 15/12): health, mana and stamina (Elden Ring's Vigor, Mind
## and Endurance, each point growing that bar), Strength for harder blows and Intelligence, which
## the spells ask for besides the mana. Every attribute has a level and a point raises it by one;
## the level panel (LevelPointRows) plans the points and PlayerCombat.spend_points spends them.
##
## Claude's numbers, the owner did not pick them: every attribute starts at START_LEVEL and stops
## at MAX_LEVEL (the panel's bar fills to it); a level of strength adds STRENGTH_DAMAGE_PER_LEVEL
## to the player's own blows; INTELLIGENCE_BY_SPELL is what each spell asks for. The fireball and
## the cut need only the starting intelligence, so a hero who spends nothing fights as before.

enum Stat { HEALTH, MANA, STAMINA, STRENGTH, INTELLIGENCE }

const START_LEVEL: int = 10
const MAX_LEVEL: int = 40
const STRENGTH_DAMAGE_PER_LEVEL: float = 0.05
const INTELLIGENCE_BY_SPELL: Dictionary[StringName, int] = {
	&"FireballSpell": 10,
	&"CleaveSpell": 10,
	&"ExplosionSpell": 14,
	&"DragonSpell": 16,
}
const SPELL_NAMES: Dictionary[StringName, String] = {
	&"FireballSpell": "Fireball",
	&"CleaveSpell": "Cleave",
	&"ExplosionSpell": "Explosion",
	&"DragonSpell": "Dragon",
}
## The attributes that grow a bar, and which.
const POOL_BY_STAT: Dictionary[Stat, Vitals.Pool] = {
	Stat.HEALTH: Vitals.Pool.HEALTH,
	Stat.MANA: Vitals.Pool.MANA,
	Stat.STAMINA: Vitals.Pool.STAMINA,
}
const NAME_BY_STAT: Dictionary[Stat, String] = {
	Stat.HEALTH: "Health",
	Stat.MANA: "Mana",
	Stat.STAMINA: "Stamina",
	Stat.STRENGTH: "Strength",
	Stat.INTELLIGENCE: "Intelligence",
}

var _levels: Dictionary[Stat, int] = {}


func _init() -> void:
	for stat: Stat in NAME_BY_STAT:
		_levels[stat] = START_LEVEL


func level_of(stat: Stat) -> int:
	return _levels[stat]


## Room for by more levels on stat.
func can_raise(stat: Stat, by: int = 1) -> bool:
	return _levels[stat] + by <= MAX_LEVEL


## Sets stat to level, kept between 1 and MAX_LEVEL (the admin panel); returns what it became.
func set_level(stat: Stat, level: int) -> int:
	_levels[stat] = clampi(level, 1, MAX_LEVEL)

	return _levels[stat]


func raise(stat: Stat) -> void:
	_levels[stat] = mini(_levels[stat] + 1, MAX_LEVEL)


## Spends plan (attribute: points) out of points, all or nothing, and returns how many went: a
## point on a bar grows its maximum in vitals by growth (one at a time, as Vitals rounds).
func spend(plan: Dictionary[Stat, int], points: int, vitals: Vitals, growth: float) -> int:
	var total: int = 0

	for stat in plan:
		total += plan[stat]

		if plan[stat] < 0 or not can_raise(stat, plan[stat]):
			return 0

	if total <= 0 or total > points:
		return 0

	for stat in plan:
		_raise(stat, plan[stat], vitals, growth)

	return total


func _raise(stat: Stat, times: int, vitals: Vitals, growth: float) -> void:
	for _time in times:
		raise(stat)

		if POOL_BY_STAT.has(stat):
			vitals.scale_maximum(POOL_BY_STAT[stat], growth)


## What the player's own blows are multiplied by.
func damage_scale() -> float:
	return damage_scale_at(level_of(Stat.STRENGTH))


static func damage_scale_at(strength: int) -> float:
	return 1.0 + STRENGTH_DAMAGE_PER_LEVEL * (strength - START_LEVEL)


## The intelligence spell_name (a spell's class_name) asks for; 0 = none.
static func intelligence_for(spell_name: StringName) -> int:
	return INTELLIGENCE_BY_SPELL.get(spell_name, 0)


func knows(spell_name: StringName) -> bool:
	return level_of(Stat.INTELLIGENCE) >= intelligence_for(spell_name)


## The cheapest spell intelligence does not reach yet, as "Explosion at 14" ("All spells" when it
## reaches them all).
static func next_spell_text(intelligence: int) -> String:
	var best: StringName = &""

	for spell_name in INTELLIGENCE_BY_SPELL:
		var asks: int = INTELLIGENCE_BY_SPELL[spell_name]
		var is_cheaper: bool = best.is_empty() or asks < INTELLIGENCE_BY_SPELL[best]

		if asks > intelligence and is_cheaper:
			best = spell_name

	if best.is_empty():
		return "All spells"

	return "%s at %d" % [SPELL_NAMES[best], INTELLIGENCE_BY_SPELL[best]]
