class_name WieldedWeapon
extends RefCounted
## What the weapon behind a blow does to it (UnarmedFighter; PlayerOutfit fills it from the items):
## the right hand's, the left hand's, or both striking together.

## Weapons without an edge: they thud where a blade cuts (BlowSounds).
const BLUNT_ITEMS: Array[StringName] = [&"clava", &"maca", &"tuskbreaker", &"foremans_maul"]

## Two weapons in one blow against the mean of their power, and how much further than one they go
## before the ceiling of the damage (Vitals.FULL_DAMAGE_ENERGY). Each blow of both has to hurt more
## than the same one of a single weapon in two hands (WeaponPoses.TWO_HAND_POWER). The owner,
## 2027-01-02: "são 2 espadas batendo, não 1 apenas, deveria ser mais forte que 1 espada em duas
## mãos". The numbers are Claude's.
const TWIN_POWER: float = 1.7
const TWIN_ROOM: float = 1.5

## Multiplies the energy of the cut.
var power: float = 1.0
## Metres ahead; negative also shrinks the radius, so a dagger never hits behind the body.
var reach: float = 0.0
## Multiplies the pace of the clip.
var speed: float = 1.0
## Only a heavy one (UnarmedFighter.HEAVY_WEAPON_WEIGHT) roots the feet in the cut.
var weight: float = 3.0
## What it does with the cut button.
var moveset: FighterMoves.Moveset = FighterMoves.Moveset.CUT
var is_blunt: bool = false
var is_tidewake: bool = false
## Of its blows (Impact.damage_room).
var damage_room: float = 1.0


static func of(item: StringName) -> WieldedWeapon:
	var stats: Dictionary = ItemCatalog.stats_of(item)
	var weapon: WieldedWeapon = WieldedWeapon.new()

	weapon.power = stats.get(ItemCatalog.Stat.POWER, weapon.power)
	weapon.reach = stats.get(ItemCatalog.Stat.REACH, weapon.reach)
	weapon.speed = stats.get(ItemCatalog.Stat.SPEED, weapon.speed)
	weapon.weight = stats.get(ItemCatalog.Stat.WEIGHT, weapon.weight)
	weapon.moveset = ItemCatalog.moveset_of(item)
	weapon.is_blunt = BLUNT_ITEMS.has(GearRoll.kind_of(item))
	weapon.is_tidewake = GearRoll.kind_of(item) == &"tidewake"

	return weapon


## Two weapons in one blow: TWIN_POWER times the mean of their power, no further than the shorter
## one and no faster than the slower, as heavy as the heavier.
static func pair(right: WieldedWeapon, left: WieldedWeapon) -> WieldedWeapon:
	var both: WieldedWeapon = WieldedWeapon.new()

	both.power = (right.power + left.power) * 0.5 * TWIN_POWER
	both.damage_room = TWIN_ROOM
	both.reach = minf(right.reach, left.reach)
	both.speed = minf(right.speed, left.speed)
	both.weight = maxf(right.weight, left.weight)
	both.moveset = right.moveset
	both.is_blunt = right.is_blunt and left.is_blunt

	return both
