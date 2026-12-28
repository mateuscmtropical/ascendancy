class_name QuickSpell
extends Node3D
## A starter spell: one gesture of the left hand and it is out, a tap or a charge held through the
## levels the hero's Intelligence opened (QuickCast keeps the time and the mana). It does not read
## keys or the camera: whoever casts aims it (aim_at). Each kind says what comes out of the hand in
## _strike, by level (power) and by its place in a chain of casts (step).

signal released(energy: float)

const HAND: StringName = &"hand_l"
## From the wrist to the palm (m).
const PALM_AHEAD: float = 0.16
## With no model (tests) the spell leaves from here, in front of the chest.
const HAND_FALLBACK: Vector3 = Vector3(-0.15, 1.25, 0.6)
## An aim closer than this gives no direction: the front of the body.
const MIN_AIM_DISTANCE: float = 1.5
## Casts of a chain before it starts again; the last one is the big one.
const CHAIN: int = 3
## The big one of a chain of taps, over the others.
const FINISHER_FORCE: float = 1.4
## The size of what jumps out of the palm (SpellDust), on the first level.
const HAND_FLASH: float = 0.55

@export var numbers: QuickSpellNumbers
@export var aim_from: Node3D
@export var model: CharacterModel

var aim_target: Vector3 = Vector3.INF
## The body locked by the hero, or the one in front of him the cast turned to; null, none.
var aim_body: Node3D
## What the grains of its hand, its charge and its hits are made of (SpellDust).
var dust: SpellDust.Kind = SpellDust.Kind.STARS
## The level of this cast and the highest this charge can go to.
var level: int = 1
var top: int = 1
## The place of this cast in the chain, from 0.
var step: int = 0
## The sight is the player's alone: the cast turns to nobody and follows nobody (BowSpell).
var is_free_aimed: bool = false
## How much of his pace the hero keeps while he casts it.
var walk_pace: float = 1.0
## How long it has been held (s).
var held_seconds: float = 0.0

## The numbers of the level of now.
var power: QuickSpellNumbers:
	get:
		return numbers.at(level)


func _ready() -> void:
	_prepare()


func aim_at(point: Vector3) -> void:
	aim_target = point


## The spell leaves the hand now. Call on the physics step.
func strike() -> void:
	_flash_hand(hand_point(), way_from(hand_point()))
	_strike(hand_point(), way_from(hand_point()))
	released.emit(power.energy)


## The last cast of a chain of taps.
func is_finisher() -> bool:
	return level == 1 and step == CHAIN - 1


## A cast of the whole body: charged past the first level, or the last of a chain.
func is_heavy() -> bool:
	return level > 1 or is_finisher()


## Asked for, it had to come out first and this ask went in that (BowSpell).
func comes_out() -> bool:
	return false


func energy_now() -> float:
	return power.energy * (FINISHER_FORCE if is_finisher() else 1.0)


## What a landed touch of it means to the bodies and the camera (CombatFeel).
func weight() -> CombatFeel.Weight:
	return CombatFeel.Weight.FINISHER if is_heavy() else CombatFeel.Weight.LIGHT


## The charge, 0 to 1 at the top of the last level there is.
func charge_ratio() -> float:
	var last: float = numbers.at(numbers.level_count()).charge_seconds

	return clampf(held_seconds / last, 0.0, 1.0) if last > 0.0 else 0.0


## For the marks under the crosshair (SpellCrosshair), as the fireball's.
func level_now() -> int:
	return mini(numbers.reached_after(held_seconds), top)


func top_level() -> int:
	return top


func level_count() -> int:
	return numbers.level_count()


func level_color(of_level: int) -> Color:
	return numbers.color.lerp(Color.WHITE, 0.12 * (level_count() - of_level))


func hand_point() -> Vector3:
	if model == null:
		return aim_from.global_transform * HAND_FALLBACK

	return model.hand_point(HAND) + front() * PALM_AHEAD


## The front of the body, flat.
func front() -> Vector3:
	var ahead: Vector3 = aim_from.global_basis.z

	return Vector3(ahead.x, 0.0, ahead.z).normalized()


## From a point to the aim; the front of the body with none.
func way_from(from: Vector3) -> Vector3:
	var way: Vector3 = aim_target - from

	if not aim_target.is_finite() or way.length() < MIN_AIM_DISTANCE:
		return front()

	return way.normalized()


## The same, along the ground.
func flat_way_from(from: Vector3) -> Vector3:
	var way: Vector3 = way_from(from)
	var flat: Vector3 = Vector3(way.x, 0.0, way.z)

	return front() if flat.length() < 0.2 else flat.normalized()


## What gathers in the hand while it is held.
func charge_look() -> ChargeLook:
	return ChargeLook.new()


## What the spell itself shows of the charge, over the signs every one has (ChargeSigns): each frame
## while it is held, after the pose, and once with false when it is over.
func show_charge(_is_held: bool) -> void:
	pass


## It hurt creature (BlowContact), on the frame of the contact.
func land_on(creature: Creature, impact: Impact, _point: Vector3) -> void:
	QuickContact.land(self, creature, impact.direction, weight())


## The player this spell belongs to.
func caster() -> Node3D:
	return get_parent() as Node3D


## Warms the effect up while the level loads.
func _prepare() -> void:
	pass


func _strike(_from: Vector3, _way: Vector3) -> void:
	pass


## The grains and the light that jump out of the palm as the spell leaves it.
func _flash_hand(from: Vector3, way: Vector3) -> void:
	SpellDust.scatter(self, from, way, power.color, HAND_FLASH * power.size, dust)


func _play(sound: AudioStream, point: Vector3, volume_db: float, pitch: float = 1.0) -> void:
	SpellTouch.play(sound, point, volume_db, self, pitch)
