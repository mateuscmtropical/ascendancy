extends GutTest
## No part of the hero jumps from one frame to the next when who poses him changes: the steps of
## StrideTree, the clips of the AnimationPlayer, one held on a frame (PoseFade). The brake, the turn
## back, the cut to a side, the jump, the blow on the run and putting the sword away on it had the
## hand 50 to 72 degrees away in a single frame.

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const WATCHED: Array[StringName] = [
	&"pelvis",
	&"spine_03",
	&"upperarm_r",
	&"lowerarm_r",
	&"hand_r",
	&"upperarm_l",
	&"lowerarm_l",
	&"thigh_l",
	&"calf_l",
	&"thigh_r",
	&"calf_r",
]
## Degrees a second no bone goes past in these moves: 60 in a frame at 60 of them a second.
const FASTEST: float = 3600.0
## What he does: keys by physics step (+ holds, - lets go) and how many steps it lasts.
const MOVES: Dictionary[String, Array] = {
	"brakes from the run": ["0+move_forward 60-move_forward", 90],
	"skids from the sprint": ["0+sprint 0+move_forward 65-move_forward", 105],
	# with the foot that comes to brake at its furthest behind
	"turns back": ["0+sprint 0+move_forward 85-move_forward 85+move_back", 130],
	"cuts to a side": ["0+move_forward 60-move_forward 60+move_right", 90],
	"jumps on the run": ["0+move_forward 60+jump 63-jump", 115],
	# until the blade starts to come round, which is faster than that
	"strikes on the run": ["0+move_forward 60+attack_punch 63-attack_punch", 72],
	"strikes in the air": ["0+move_forward 60+jump 63-jump 75+attack_punch 78-attack_punch", 95],
	"puts the sword away on the run": ["0+move_forward 60+toggle_weapon 63-toggle_weapon", 110],
}
const ACTIONS: Array[StringName] = [
	&"move_forward", &"move_back", &"move_right", &"sprint", &"jump", &"attack_punch"
]
const TICK: float = 1.0 / 60.0

var _player: PlayerController
## What the skeleton showed at the end of the frame before and in this one, which one it is and how
## long it took.
var _before: Array[Quaternion] = []
var _now: Array[Quaternion] = []
var _frame: int = -1
var _delta: float = 1.0
var _fastest: float = 0.0
var _culprit: String = ""


func before_each() -> void:
	var floor_body: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()

	shape.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(shape)
	add_child_autofree(floor_body)
	_player = PLAYER_SCENE.instantiate()
	add_child_autoqfree(_player)
	_before.clear()
	_now.clear()
	_frame = -1
	_fastest = 0.0


func after_each() -> void:
	for action in ACTIONS:
		Input.action_release(action)


func test_no_bone_jumps(move: String = use_parameters(MOVES.keys())) -> void:
	var skeleton: Skeleton3D = (_player.get_node(^"CharacterModel") as CharacterModel).skeleton()

	(_player.get_node(^"WeaponHands") as WeaponHands).set_armed(true)
	await wait_physics_frames(40)
	skeleton.skeleton_updated.connect(_watch.bind(skeleton))

	for step: int in MOVES[move][1]:
		for key: String in String(MOVES[move][0]).split(" "):
			if key.to_int() == step:
				_press(key.lstrip("0123456789"))

		await get_tree().physics_frame

	skeleton.skeleton_updated.disconnect(_watch)
	assert_gt(_frame, 0, "the poses were seen")
	assert_lt(_fastest, FASTEST, "%s: degrees a second of %s" % [move, _culprit])


## From a pose held still the legs stopped for a frame at every change of step.
func test_the_pose_that_leaves_goes_on_moving() -> void:
	var skeleton: Skeleton3D = Skeleton3D.new()
	var fade: PoseFade = PoseFade.new()
	var step: float = deg_to_rad(8.0)
	var shown: Array[float] = []

	skeleton.add_bone("pelvis")
	add_child_autofree(skeleton)
	skeleton.add_child(fade)

	for frame in 30:
		# It turns all the time; at the tenth frame somebody else poses it, 40 degrees ahead.
		var place: float = step * frame + (deg_to_rad(40.0) if frame >= 10 else 0.0)

		if frame == 10:
			fade.start(0.15)

		skeleton.set_bone_pose_rotation(0, Quaternion(Vector3.RIGHT, place))
		fade._process_modification_with_delta(TICK)
		shown.append(skeleton.get_bone_pose_rotation(0).get_angle())

	for frame in range(1, 30):
		assert_between(shown[frame] - shown[frame - 1], step * 0.7, step * 3.0, "frame %d" % frame)

	assert_almost_eq(shown[29], step * 29 + deg_to_rad(40.0), 0.01, "and it is the new one's")


## In the skeleton's own space: the body turns by physics steps, that are not frames.
func _watch(skeleton: Skeleton3D) -> void:
	# What it settles on between two physics steps nobody sees.
	if Engine.is_in_physics_frame():
		return

	if Engine.get_process_frames() != _frame:
		_measure()
		_before.assign(_now)
		_frame = Engine.get_process_frames()
		_delta = skeleton.get_process_delta_time()

	_now.clear()

	for bone in WATCHED:
		var pose: Transform3D = skeleton.get_bone_global_pose(skeleton.find_bone(bone))

		_now.append(pose.basis.get_rotation_quaternion())


func _measure() -> void:
	for index in _before.size():
		var speed: float = rad_to_deg(_before[index].angle_to(_now[index])) / _delta

		if speed > _fastest:
			_fastest = speed
			_culprit = WATCHED[index]


## "+walk" holds it, "-walk" lets go.
func _press(key: String) -> void:
	var event: InputEventAction = InputEventAction.new()

	event.action = key.substr(1)
	event.pressed = key.begins_with("+")
	Input.parse_input_event(event)
