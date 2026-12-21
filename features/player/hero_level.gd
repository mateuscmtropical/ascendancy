class_name HeroLevel
extends RefCounted
## What a hero level gives by itself, besides the point to spend: harder blows and spells and
## bigger bars (the owner, 21/12: at level 100 a punch must kill a bandit of floor 1). It replaces
## the 13/12 rule, a level that only gave a point, as in Elden Ring: there the upgraded weapon makes
## up for it and here weapons do not upgrade. References: Diablo and Genshin Impact, where the
## character's level alone raises health and damage.
##
## Fixed amounts, never a share of the total (the owner, 20/12). Claude's numbers, the owner did not
## pick them: a level adds a tenth of the starting damage and health, so level 100 hits and holds
## about ten times what level 1 does; mana and stamina grow slowly because their prices do not grow.
## The creatures of the next floors should follow the same line. Level 1 is worth what it was.

const DAMAGE_PER_LEVEL: float = 0.1
const GAIN_BY_POOL: Dictionary[Vitals.Pool, float] = {
	Vitals.Pool.HEALTH: 20.0,
	Vitals.Pool.MANA: 3.0,
	Vitals.Pool.STAMINA: 1.0,
}


## What the hero's blows and spells are multiplied by at level (strength and intelligence apart).
static func damage_scale(level: int) -> float:
	return 1.0 + DAMAGE_PER_LEVEL * (level - 1)


## What level adds to pool over level 1.
static func gained(pool: Vitals.Pool, level: int) -> float:
	return GAIN_BY_POOL[pool] * (level - 1)


## Moves the bars' maximums in vitals from one level to another.
static func move_bars(vitals: Vitals, from: int, to: int) -> void:
	for pool: Vitals.Pool in GAIN_BY_POOL:
		vitals.set_base_maximum(
			pool, vitals.max_by_pool[pool] + gained(pool, to) - gained(pool, from)
		)
