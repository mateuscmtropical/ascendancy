class_name HeroAttributes
extends RefCounted
## What the level points buy (owner, 15/12): health, mana and stamina (Elden Ring's Vigor, Mind
## and Endurance, each point growing that bar), Strength for harder blows and Intelligence, which
## the spells ask for besides the mana and which makes them hit harder, as in Elden Ring (20/12:
## the owner left the choice to Claude). Every attribute has a level and a point raises it by one;
## the level panel (LevelPointRows) plans the points and PlayerCombat.spend_points spends them.
##
## A point adds a fixed amount, never a share of the total (the owner, 20/12), as in Elden Ring:
## less past the soft caps, up to 100 (the owner's top; there it is 99). Sources:
## docs/review/atributos_referencias.md.
##
## Claude's numbers, the owner did not pick them: GAIN_BY_STAT, and INTELLIGENCE_BY_SPELL, what each
## spell asks for. The fireball and the cut need only the starting intelligence, so a hero who
## spends nothing fights as before.

enum Stat { HEALTH, MANA, STAMINA, STRENGTH, INTELLIGENCE }

const START_LEVEL: int = 10
const MAX_LEVEL: int = 100
const POINTS_TO_MAX: int = len(Stat) * (MAX_LEVEL - START_LEVEL)
const FIRST_SOFT_CAP: int = 40
const SECOND_SOFT_CAP: int = 60
## What a point adds up to the first soft cap, up to the second and up to the top: health, mana and
## stamina points, and for strength and intelligence a share of the starting damage of the blows and
## of the spells: the same curve, so neither build outgrows the other.
const GAIN_BY_STAT: Dictionary[Stat, Vector3] = {
	Stat.HEALTH: Vector3(16.0, 10.0, 3.0),
	Stat.MANA: Vector3(7.0, 7.0, 3.0),
	Stat.STAMINA: Vector3(2.0, 1.0, 1.0),
	Stat.STRENGTH: Vector3(0.05, 0.03, 0.01),
	Stat.INTELLIGENCE: Vector3(0.05, 0.03, 0.01),
}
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

var worn_intelligence := 0
var _levels: Dictionary[Stat, int] = {}


func _init() -> void:
	for stat: Stat in NAME_BY_STAT:
		_levels[stat] = START_LEVEL


func level_of(stat: Stat) -> int:
	return base_level(stat) + (worn_intelligence if stat == Stat.INTELLIGENCE else 0)


## Só os pontos comprados vão para o save e para os ajustes permanentes.
func base_level(stat: Stat) -> int:
	return _levels[stat]


## How many more points the hero can spend, including on an old save.
func points_left_to_max() -> int:
	var left: int = 0

	for stat: Stat in _levels:
		left += MAX_LEVEL - _levels[stat]

	return left


## Room for by more levels on stat.
func can_raise(stat: Stat, by: int = 1) -> bool:
	return _levels[stat] + by <= MAX_LEVEL


## Sets stat to level, kept between 1 and MAX_LEVEL; a bar's maximum in vitals follows.
func set_level(stat: Stat, level: int, vitals: Vitals) -> void:
	var before: float = gained(stat, _levels[stat])

	_levels[stat] = clampi(level, 1, MAX_LEVEL)

	if POOL_BY_STAT.has(stat):
		var pool: Vitals.Pool = POOL_BY_STAT[stat]

		vitals.set_base_maximum(
			pool, vitals.max_by_pool[pool] + gained(stat, _levels[stat]) - before
		)


## What stat adds at level over its START_LEVEL (below it, what it takes away).
static func gained(stat: Stat, level: int) -> float:
	var gain: Vector3 = GAIN_BY_STAT.get(stat, Vector3.ZERO)

	return (
		gain.x * (mini(level, FIRST_SOFT_CAP) - START_LEVEL)
		+ gain.y * clampi(level - FIRST_SOFT_CAP, 0, SECOND_SOFT_CAP - FIRST_SOFT_CAP)
		+ gain.z * maxi(level - SECOND_SOFT_CAP, 0)
	)


## Spends plan (attribute: points) out of points, all or nothing, and returns how many went.
func spend(plan: Dictionary[Stat, int], points: int, vitals: Vitals) -> int:
	var total: int = 0

	for stat in plan:
		total += plan[stat]

		if plan[stat] < 0 or not can_raise(stat, plan[stat]):
			return 0

	if total <= 0 or total > points:
		return 0

	for stat in plan:
		set_level(stat, _levels[stat] + plan[stat], vitals)

	return total


## What the player's own blows (stat STRENGTH) or spells (INTELLIGENCE) are multiplied by.
func damage_scale(stat: Stat) -> float:
	return damage_scale_at(stat, level_of(stat))


static func damage_scale_at(stat: Stat, level: int) -> float:
	return 1.0 + gained(stat, level)


## The intelligence spell_name (a spell's class_name) asks for; 0 = none.
static func intelligence_for(spell_name: StringName) -> int:
	return INTELLIGENCE_BY_SPELL.get(spell_name, 0)


func knows(spell_name: StringName) -> bool:
	return level_of(Stat.INTELLIGENCE) >= intelligence_for(spell_name)


## The next thing Intelligence opens, as "Explosion at 14": the cheapest spell it does not reach yet
## or the next level of the fireball (FireballLevels), whichever comes first; "All spells" with
## nothing left.
static func next_spell_text(intelligence: int) -> String:
	var best: StringName = &""

	for spell_name in INTELLIGENCE_BY_SPELL:
		var asks: int = INTELLIGENCE_BY_SPELL[spell_name]
		var is_cheaper: bool = best.is_empty() or asks < INTELLIGENCE_BY_SPELL[best]

		if asks > intelligence and is_cheaper:
			best = spell_name

	var levels: FireballLevels = FireballLevels.table()
	var ball_level: int = levels.unlocked_by(intelligence)
	var has_level_left: bool = ball_level < levels.count()

	if best.is_empty() and not has_level_left:
		return "All spells"

	if (
		has_level_left
		and (best.is_empty() or levels.intelligence[ball_level] < INTELLIGENCE_BY_SPELL[best])
	):
		return "Fireball %s" % levels.next_text(intelligence)

	return "%s at %d" % [SPELL_NAMES[best], INTELLIGENCE_BY_SPELL[best]]
