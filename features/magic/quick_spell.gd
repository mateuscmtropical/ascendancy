class_name QuickSpell
extends AimedHand
## A starter spell: one gesture of the left hand and it is out, a tap or a charge held through the
## levels the hero's Intelligence opened (QuickCast keeps the time and the mana). It does not read
## keys or the camera: whoever casts aims it (aim_at). Each kind says what comes out of the hand in
## _strike, by level (power) and by its place in a chain of casts (step).

signal released(energy: float)

## Casts of a chain before it starts again; the last one is the big one.
const CHAIN: int = 3
## The big one of a chain of taps, over the others.
const FINISHER_FORCE: float = 1.4
## The size of what jumps out of the palm (SpellDust), on the first level.
const HAND_FLASH: float = 0.55

@export var numbers: QuickSpellNumbers

## The body locked by the hero, or the one in front of him the cast turned to; null, none.
var aim_body: Node3D
## What the grains of its hand, its charge and its hits are made of (SpellDust).
var dust: SpellDust.Kind = SpellDust.Kind.STARS
## The level of this cast and the highest this charge can go to.
var level: int = 1
var top: int = 1
## The place of this cast in the chain, from 0.
var step: int = 0
## How many casts its chain has.
var chain_length: int = CHAIN
## The sight is the player's alone: the cast turns to nobody and follows nobody (BowSpell).
var is_free_aimed: bool = false
## The hands are its own and hold what it says: the clips have no "_Free" version.
var has_own_hands: bool = false
## The hand shines while it casts; the black fire gives no light.
var lights_hand: bool = true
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


## The spell leaves the hand now. Call on the physics step.
func strike() -> void:
	_flash_hand(hand_point(), way_from(hand_point()))
	_strike(hand_point(), way_from(hand_point()))
	released.emit(power.energy)


## The last cast of a chain of taps.
func is_finisher() -> bool:
	return level == 1 and step == chain_length - 1


## A cast of the whole body: charged past the first level, or the last of a chain.
func is_heavy() -> bool:
	return level > 1 or is_finisher()


## Asked for, it had to come out first and this ask went in that (BowSpell).
func comes_out() -> bool:
	return false


## The body is about to throw it: a new cast, or a charge let go (held_seconds says how long).
func on_thrown() -> void:
	pass


## What the body does in this cast, by its place in the chain and by its level.
func gesture() -> QuickGesture:
	if is_heavy() and not numbers.heavy_clip.is_empty():
		return QuickGesture.new(
			numbers.heavy_clip,
			numbers.heavy_strike_seconds,
			numbers.heavy_chain_seconds,
			numbers.heavy_gesture_seconds
		)

	return QuickGesture.new(
		numbers.clips[step % numbers.clips.size()],
		numbers.strike_seconds,
		numbers.chain_seconds,
		numbers.gesture_seconds
	)


## The coil the body holds while it charges, by level; the last one is for every level after it.
func charge_clips() -> Array[StringName]:
	return [numbers.charge_clip]


## Held up to this many seconds: how many it really gets to (ConjuredWeapon pays for them).
func hold_to(seconds: float) -> float:
	return seconds


## The mana to pay as it leaves the hand.
func mana_due() -> float:
	return power.mana


## The cast ended before anything left the hand.
func on_dropped() -> void:
	pass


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
