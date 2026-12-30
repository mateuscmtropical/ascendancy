class_name BattleBreath
extends SkeletonModifier3D
## The body between blows: on guard it is never a statue. The chest heaves, the shoulders ride on
## it and the weight sinks and rises over the feet, deep and quick right after a combo and calm a
## few seconds later (effort). Comes before Footwork, which keeps the feet where they are. Numbers
## of Claude, the owner did not choose them.

## Seconds of blows that tire him out, and of rest that bring the breath back.
const TIRE_SECONDS: float = 1.6
const REST_SECONDS: float = 5.0
## Breaths per second, calm and tired.
const RATE: Vector2 = Vector2(0.38, 0.85)
## How much the chest opens (rad) and the hips sink (m), calm and tired.
const CHEST: Vector2 = Vector2(0.03, 0.1)
const SINK: Vector2 = Vector2(0.01, 0.036)
## The weight goes from foot to foot this far (m), slower than the breath.
const ROCK: Vector2 = Vector2(0.012, 0.03)
const ROCK_SHARE: float = 0.31
## The chest and the neck, in the hero's skeleton and in the goblin's, and the share of the breath
## of each: the head stays on the enemy. Nothing below the chest folds: the shield slung on the
## back hangs from spine_02, and its lower edge went into the clothes with each breath.
const TRUNK: Array[StringName] = [&"spine_03", &"neck_01"]
const SMALL_TRUNK: Array[StringName] = [&"chest", &"neck"]
const TRUNK_SHARES: Array[float] = [1.4, -1.28]
## Holding a blow armed (keep) the body sinks (m) and folds (rad) into it, slowly, and lets go at
## once: a held pose that goes on closing is a threat, a still one is a statue.
const GATHER_SINK: float = 0.07
const GATHER_FOLD: float = 0.11
const GATHER_SECONDS: float = 0.8
const LOOSE_SECONDS: float = 0.09
const FADE_SECONDS: float = 0.35

## 0 rested, 1 out of breath.
var effort: float = 0.0
## He stands (on guard or not) and nothing else moves the body.
var is_resting: bool = false:
	set(value):
		is_resting = value
		active = active or value

## This body against the hero's.
var size: float = 1.0

var _kept: float = 0.0
var _gather: float = 0.0
var _gathered: float = 0.0
var _weight: float = 0.0
var _phase: float = 0.0


func _ready() -> void:
	active = false


func tire(delta: float, is_attacking: bool) -> void:
	effort = clampf(
		effort + (delta / TIRE_SECONDS if is_attacking else -delta / REST_SECONDS), 0.0, 1.0
	)


## Someone else's body breathes for this long unless told again (a dead one is not told), gathering
## itself into the blow it holds armed.
func keep(seconds: float, gather: float) -> void:
	_kept = seconds
	_gather = gather
	active = true


func _process_modification_with_delta(delta: float) -> void:
	var skeleton: Skeleton3D = get_skeleton()
	var is_man: bool = skeleton.find_bone(Footwork.HIPS[0]) >= 0
	var trunk: Array = TRUNK if is_man else SMALL_TRUNK
	var pelvis: int = skeleton.find_bone(Footwork.HIPS[0 if is_man else 1])
	var breath: float
	var weight: float
	var chest: float
	var gathered: float

	_kept -= delta
	_gather = _gather if _kept > 0.0 else 0.0
	_gathered = move_toward(
		_gathered, _gather, delta / (GATHER_SECONDS if _gather > _gathered else LOOSE_SECONDS)
	)
	_weight = move_toward(_weight, 1.0 if is_resting or _kept > 0.0 else 0.0, delta / FADE_SECONDS)

	if _weight <= 0.0 and not is_resting:
		active = false
		# The next rest starts breathing in.
		_phase = 0.0

		return

	_phase += delta * TAU * lerpf(RATE.x, RATE.y, effort)
	weight = smoothstep(0.0, 1.0, _weight)
	gathered = smoothstep(0.0, 1.0, _gathered)
	breath = sin(_phase) * weight
	chest = breath * lerpf(CHEST.x, CHEST.y, effort) - gathered * GATHER_FOLD
	skeleton.set_bone_pose_position(
		pelvis,
		(
			skeleton.get_bone_pose_position(pelvis)
			+ (
				above(skeleton, pelvis)
				* (
					_side(skeleton) * sin(_phase * ROCK_SHARE) * lerpf(ROCK.x, ROCK.y, effort)
					+ (_up(skeleton) * ((breath - weight) * 0.5 * lerpf(SINK.x, SINK.y, effort)))
					- _up(skeleton) * gathered * GATHER_SINK
				)
				* weight
				* size
			)
		)
	)

	for index in trunk.size():
		if skeleton.find_bone(trunk[index]) >= 0:
			CastTension.turn_in_body(
				skeleton, trunk[index], _side(skeleton), -chest * TRUNK_SHARES[index]
			)


## Up and to the left of the body in the skeleton's space (some lie down inside their model).
static func _up(skeleton: Skeleton3D) -> Vector3:
	return (skeleton.global_basis.inverse() * Vector3.UP).normalized()


static func _side(skeleton: Skeleton3D) -> Vector3:
	return Vector3.RIGHT.slide(_up(skeleton)).normalized()


static func above(skeleton: Skeleton3D, bone: int) -> Basis:
	var parent: int = skeleton.get_bone_parent(bone)

	return skeleton.get_bone_global_pose(parent).basis.inverse() if parent >= 0 else Basis()
