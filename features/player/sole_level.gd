class_name SoleLevel
extends RefCounted
## How high the body is held for its soles to be on the ground, whatever the clip. The clips of the
## pack stand sunk in the floor and CharacterModel.SOLE_LIFT takes them out of it; the ones made in
## this house (tools_src) stand on it, and held as high he floated in every guard and in every
## blow: the ball of the foot 6.6 cm over the ground, against 2 cm walking or resting. The clip
## itself says which of the two it is: ours begin or end with the lower foot at HOUSE_BALL.

## Where the ball of the foot that stands is (m) in the clips of this house, and how closely.
const HOUSE_BALL: float = 0.015
const CLOSELY: float = 0.002
## Their bodies are held this high: the ball of the foot is where the pack has it.
const HOUSE_LIFT: float = 0.005
## From one level to the other, as long as the blend of the two clips.
const SECONDS: float = 0.12
const BALLS: Array[StringName] = [&"ball_l", &"ball_r"]
const TRACK: String = "%s:%s"

## Lift (m) of every clip already looked at, by name.
static var _lifts: Dictionary[StringName, float] = {}

## How high the body is held now, or on its way to be.
var lift: float = CharacterModel.SOLE_LIFT

var _tween: Tween


## The body plays that clip from now on.
func follow(body: Node3D, skeleton: Skeleton3D, clip_name: StringName, clip: Animation) -> void:
	if not _lifts.has(clip_name):
		_lifts[clip_name] = lift_of(clip, skeleton)

	if is_equal_approx(lift, _lifts[clip_name]):
		return

	lift = _lifts[clip_name]

	if _tween != null:
		_tween.kill()

	_tween = body.create_tween()
	_tween.tween_property(body, ^"position:y", lift, SECONDS)


static func lift_of(clip: Animation, skeleton: Skeleton3D) -> float:
	for seconds: float in [0.0, clip.length]:
		var lower: float = INF

		for ball in BALLS:
			lower = minf(lower, _height(clip, skeleton, skeleton.find_bone(ball), seconds))

		if absf(lower - HOUSE_BALL) <= CLOSELY:
			return HOUSE_LIFT

	return CharacterModel.SOLE_LIFT


## How high (m) the clip has that bone then, in the skeleton's space.
static func _height(clip: Animation, skeleton: Skeleton3D, bone: int, seconds: float) -> float:
	var place: Transform3D = Transform3D.IDENTITY

	while bone >= 0:
		var path: NodePath = TRACK % [CharacterModel.SKELETON_PATH, skeleton.get_bone_name(bone)]
		var turn: int = clip.find_track(path, Animation.TYPE_ROTATION_3D)
		var spot: int = clip.find_track(path, Animation.TYPE_POSITION_3D)
		var local: Transform3D = skeleton.get_bone_rest(bone)

		if turn >= 0:
			local.basis = Basis(clip.rotation_track_interpolate(turn, seconds))

		if spot >= 0:
			local.origin = clip.position_track_interpolate(spot, seconds)

		place = local * place
		bone = skeleton.get_bone_parent(bone)

	return place.origin.y
