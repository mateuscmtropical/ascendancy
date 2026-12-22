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
## The creatures of the next floors should follow the same line. Level 1 is worth what it was and a
## boss met at his own level is as hard as before (boss_share, blow_scale). The level multiplies
## what strength and intelligence give, so a point put on them keeps its worth at every level.

const DAMAGE_PER_LEVEL: float = 0.1
## How much harder a boss hits per level of his. The hero who meets him with half his points on
## health gained about this from the levels: 296 to 516 at level 12, 216 to 256 at level 3.
const BOSS_BLOW_PER_LEVEL: float = 0.07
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


## The part of a hero's blow that a boss of level takes: his health in BossCatalog is for a hero
## without what the level gives.
static func boss_share(level: int) -> float:
	return 1.0 / damage_scale(level)


## The level at which a boss of level own fights hero: his own or the hero's when it is higher
## (Diablo 4 raises its monsters with the hero). The knight was a joke for a hero ten levels above
## him (the owner, 22/12); all of them do it, or the order of strength the owner set would break.
static func met_by(hero: Node, own: int) -> int:
	var combat: PlayerCombat = hero.get_node_or_null(^"PlayerCombat") as PlayerCombat

	return maxi(own, combat.level) if combat != null else own


## What the damage of a blow of author on the hero is multiplied by (1.0 but for a boss).
static func blow_scale(author: Node) -> float:
	var boss: Boss = author as Boss

	if boss == null:
		return 1.0

	return 1.0 + BOSS_BLOW_PER_LEVEL * (boss.level - 1)


## What an item gives back in pool: amount is for the starting bar, and a bigger bar takes more
## (or the best potion would fill a twentieth of it at level 100).
static func restored(vitals: Vitals, pool: Vitals.Pool, amount: float) -> float:
	return amount * maxf(vitals.max_by_pool[pool] / PlayerCombat.MAX_BY_POOL[pool], 1.0)


## Moves the bars' maximums in vitals from one level to another.
static func move_bars(vitals: Vitals, from: int, to: int) -> void:
	for pool: Vitals.Pool in GAIN_BY_POOL:
		vitals.set_base_maximum(
			pool, vitals.max_by_pool[pool] + gained(pool, to) - gained(pool, from)
		)
