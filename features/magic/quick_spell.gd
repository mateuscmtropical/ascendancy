class_name QuickSpell
extends Node3D
## A starter spell: no charge, one gesture of the left hand and it is out (QuickCast keeps the time
## and the mana). It does not read keys or the camera: whoever casts aims it (aim_at). Each kind
## says what comes out of the hand in _strike.

signal released(energy: float)

const HAND: StringName = &"hand_l"
## From the wrist to the palm (m).
const PALM_AHEAD: float = 0.16
## With no model (tests) the spell leaves from here, in front of the chest.
const HAND_FALLBACK: Vector3 = Vector3(-0.15, 1.25, 0.6)
## An aim closer than this gives no direction: the front of the body.
const MIN_AIM_DISTANCE: float = 1.5

@export var numbers: QuickSpellNumbers
@export var aim_from: Node3D
@export var model: CharacterModel

var aim_target: Vector3 = Vector3.INF
## The body locked by the hero, if any.
var aim_body: Node3D


func _ready() -> void:
	_prepare()


func aim_at(point: Vector3) -> void:
	aim_target = point


## The spell leaves the hand now. Call on the physics step.
func strike() -> void:
	_strike(hand_point(), way_from(hand_point()))
	released.emit(numbers.energy)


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


## The player this spell belongs to.
func caster() -> Node3D:
	return get_parent() as Node3D


## Warms the effect up while the level loads.
func _prepare() -> void:
	pass


func _strike(_from: Vector3, _way: Vector3) -> void:
	pass


func _play(sound: AudioStream, point: Vector3, volume_db: float) -> void:
	SpellTouch.play(sound, point, volume_db, self)
