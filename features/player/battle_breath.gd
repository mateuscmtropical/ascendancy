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
## The head stays on the enemy: it gives back this share of the chest.
const HEAD_SHARE: float = 0.8
const FADE_SECONDS: float = 0.35

## 0 rested, 1 out of breath.
var effort: float = 0.0
## He stands (on guard or not) and nothing else moves the body.
var is_resting: bool = false:
	set(value):
		is_resting = value
		active = active or value

var _weight: float = 0.0
var _phase: float = 0.0


func _ready() -> void:
	active = false


func tire(delta: float, is_attacking: bool) -> void:
	effort = clampf(
		effort + (delta / TIRE_SECONDS if is_attacking else -delta / REST_SECONDS), 0.0, 1.0
	)


func _process_modification_with_delta(delta: float) -> void:
	var skeleton: Skeleton3D = get_skeleton()
	var pelvis: int = skeleton.find_bone(Footwork.HIPS[0])
	var breath: float
	var rock: float
	var chest: float

	_weight = move_toward(_weight, 1.0 if is_resting else 0.0, delta / FADE_SECONDS)

	if _weight <= 0.0 and not is_resting:
		active = false
		# The next rest starts breathing in.
		_phase = 0.0

		return

	_phase += delta * TAU * lerpf(RATE.x, RATE.y, effort)
	breath = sin(_phase) * smoothstep(0.0, 1.0, _weight)
	rock = sin(_phase * ROCK_SHARE) * smoothstep(0.0, 1.0, _weight)
	chest = breath * lerpf(CHEST.x, CHEST.y, effort)
	skeleton.set_bone_pose_position(
		pelvis,
		(
			skeleton.get_bone_pose_position(pelvis)
			+ (
				_above(skeleton, pelvis)
				* Vector3(
					rock * lerpf(ROCK.x, ROCK.y, effort),
					(breath - 1.0) * 0.5 * _weight * lerpf(SINK.x, SINK.y, effort),
					0.0
				)
			)
		)
	)
	CastTension.turn_in_body(skeleton, &"spine_02", Vector3.RIGHT, -chest)
	CastTension.turn_in_body(skeleton, &"spine_03", Vector3.RIGHT, -chest * 0.6)
	CastTension.turn_in_body(skeleton, &"neck_01", Vector3.RIGHT, chest * 1.6 * HEAD_SHARE)


static func _above(skeleton: Skeleton3D, bone: int) -> Basis:
	var parent: int = skeleton.get_bone_parent(bone)

	return skeleton.get_bone_global_pose(parent).basis.inverse() if parent >= 0 else Basis()
