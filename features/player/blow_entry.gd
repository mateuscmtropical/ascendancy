class_name BlowEntry
extends RefCounted
## How long (s) the body takes from the pose it has into the clip of a blow (SwordFlow). Each cut of
## a combo starts where the one before it is held, low in its lunge: asked later, when he is already
## on his way to the guard, or as the last blow at once after a pause, the usual blend sank the hips
## 30 cm in four frames. They take what hips need, and no longer than the blow lets them.
## Numbers of Claude, the owner did not choose them.

## The hips go this fast (m/s) and turn this fast (rad/s) from one pose into the other.
const SPEED: float = 2.2
const TURN_SPEED: float = 14.0
## Of the way to the strike, the part this may take: the blade comes back from the pose of the clip.
const MOST: float = 0.6
const POSES: NodePath = ^"AnimationPlayer"
const TRACK: String = "%s:%s"


## The blend into the clip of the blow of now, `usual` for one that is not of a sword.
static func blend_into(model: CharacterModel, fighter: UnarmedFighter, usual: float) -> float:
	var move: UnarmedFighter.Move = fighter.current_move()
	var clip: StringName = fighter.animation_of(move)
	var pace: float = maxf(fighter.animation_speed_of(move), 0.01)
	var left: float = (UnarmedFighter.STRIKE_SECONDS_BY_MOVE[move] - fighter.move_seconds()) / pace
	var player: AnimationPlayer = model.get_node(POSES)

	if not SwordFlow.has(clip):
		return usual

	return maxf(
		minf(
			_needed(model.skeleton(), player.get_animation(clip), fighter.move_seconds()),
			left * MOST
		),
		usual
	)


## What the hips need from where they are to where that clip has them then.
static func _needed(skeleton: Skeleton3D, clip: Animation, seconds: float) -> float:
	var hips: int = skeleton.find_bone(Footwork.HIPS[0])
	var path: NodePath = TRACK % [CharacterModel.SKELETON_PATH, Footwork.HIPS[0]]
	var place: Vector3 = clip.position_track_interpolate(
		clip.find_track(path, Animation.TYPE_POSITION_3D), seconds
	)
	var turn: Quaternion = clip.rotation_track_interpolate(
		clip.find_track(path, Animation.TYPE_ROTATION_3D), seconds
	)

	return maxf(
		skeleton.get_bone_pose_position(hips).distance_to(place) / SPEED,
		skeleton.get_bone_pose_rotation(hips).angle_to(turn) / TURN_SPEED
	)
