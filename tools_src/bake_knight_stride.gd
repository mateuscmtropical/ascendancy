extends SceneTree
## Run after importing boss_knight.glb and melee.glb:
## godot --headless -s tools_src/bake_knight_stride.gd
## Reuse the guard grips. Solve the entire leg here so walking costs only clip playback.

const BODY: PackedScene = preload("res://art/bosses/forsworn_knight.glb")
const DAGGERS: AnimationLibrary = preload("res://art/animations/boss_knight.glb")
const SWORD: AnimationLibrary = preload("res://art/animations/melee.glb")
const OUTPUT: String = "res://art/animations/knight_stride.res"
const RATE: int = 60
const WALK_SECONDS: float = 1.0
const RUN_SECONDS: float = 0.6
const HIPS: StringName = &"pelvis"

var _skeleton: Skeleton3D
var _library: AnimationLibrary = AnimationLibrary.new()
var _guard: Animation
var _dual: bool
var _run: bool
var _still: bool
var _distance: float
var _reach_error: float = 0.0

var _grip: GDScript
var _tension: GDScript


func _initialize() -> void:
	_build.call_deferred()


func _build() -> void:
	var body: Node3D = BODY.instantiate()
	var error: Error

	_grip = load("res://features/player/left_arm_grip.gd")
	_tension = load("res://features/player/cast_tension.gd")
	root.add_child(body)
	_skeleton = body.get_node(^"Armature/Skeleton3D")
	for dual: bool in [true, false]:
		_dual = dual
		_guard = (
			DAGGERS.get_animation(&"Dagger_Idle")
			if dual
			else SWORD.get_animation(&"Guard_Heavy_2H")
		)
		_bake(&"Idle", _guard.length)
		_bake(&"Walk", WALK_SECONDS)
		_bake(&"Run", RUN_SECONDS)

	body.free()
	if _reach_error > 0.001:
		push_error("Ankle out of reach by %f m" % _reach_error)
		quit(1)
		return

	error = ResourceSaver.save(_library, OUTPUT, ResourceSaver.FLAG_COMPRESS)
	print(OUTPUT, " ", error_string(error))
	quit(int(error))


func _bake(gait: StringName, seconds: float) -> void:
	var clip := Animation.new()
	var frames: int = roundi(seconds * RATE)
	var name: String = ("Dagger_" if _dual else "Sword_") + gait
	var speeds: Dictionary = {&"Walk": 1.3, &"Run": 4.0}
	var pelvis: int = _skeleton.find_bone(HIPS)
	var path: String = str(^"Armature/Skeleton3D") + ":"
	var tracks: Dictionary[int, int] = {}
	var location: int = clip.add_track(Animation.TYPE_POSITION_3D)

	_run = gait == &"Run"
	_still = gait == &"Idle"
	_distance = seconds * speeds.get(gait, 0.0)
	clip.length = seconds
	clip.loop_mode = Animation.LOOP_LINEAR
	clip.track_set_path(location, NodePath(path + HIPS))
	for frame in frames + 1:
		var phase: float = float(frame) / frames
		var time: float = phase * seconds

		_pose(phase)
		clip.position_track_insert_key(location, time, _skeleton.get_bone_pose_position(pelvis))
		for bone in _skeleton.get_bone_count():
			var turn: Quaternion = _skeleton.get_bone_pose_rotation(bone)
			if frame == 0:
				var track: int = clip.add_track(Animation.TYPE_ROTATION_3D)
				tracks[bone] = track
				clip.track_set_path(track, NodePath(path + _skeleton.get_bone_name(bone)))
			clip.rotation_track_insert_key(tracks[bone], time, turn)

	# Keep one key for the grip, none for unused bones (cape, plume, helper bones).
	for bone in range(_skeleton.get_bone_count() - 1, -1, -1):
		_trim(clip, tracks[bone], bone)

	_library.add_animation(name, clip)
	print(name, " tracks ", clip.get_track_count(), " reach ", _reach_error)


func _trim(clip: Animation, track: int, bone: int) -> void:
	var first: Quaternion = clip.track_get_key_value(track, 0)
	var rest: Quaternion = _skeleton.get_bone_rest(bone).basis.get_rotation_quaternion()

	for key in clip.track_get_key_count(track):
		var turn: Quaternion = clip.track_get_key_value(track, key)
		if absf(first.dot(turn)) < 0.999999:
			return

	if absf(first.dot(rest)) > 0.999999:
		clip.remove_track(track)
		return

	while clip.track_get_key_count(track) > 1:
		clip.track_remove_key(track, clip.track_get_key_count(track) - 1)


func _pose(phase: float) -> void:
	var time: float = phase * _guard.length if _still else 0.0
	var angle: float = TAU * phase
	var hip: int = _skeleton.find_bone(HIPS)
	var parent: Transform3D = _skeleton.get_bone_global_rest(_skeleton.get_bone_parent(hip))
	var weight: float = sin(angle)
	var compression: float = cos(2.0 * (angle - (0.91 if _run else 0.45)))
	var height: float = 0.875 - 0.022 * compression
	var yaw: float = -0.11 * cos(angle)
	var point: Vector3

	_skeleton.reset_bone_poses()
	for track in _guard.get_track_count():
		if _guard.track_get_type(track) == Animation.TYPE_ROTATION_3D:
			var bone: int = _skeleton.find_bone(_guard.track_get_path(track).get_subname(0))
			_skeleton.set_bone_pose_rotation(bone, _guard.rotation_track_interpolate(track, time))

	if _still:
		point = Vector3(
			-0.022 + weight * 0.009, (0.888 if _dual else 0.851) + 0.005 * cos(angle), -0.055
		)
	else:
		if _run:
			height = 0.818 - 0.045 * compression
		point = Vector3(weight * (0.024 if _run else 0.044), height, -0.042)
		# Pelvis follows the leading foot. Shoulders lag in opposition, gaze stays ahead.
		# On the run the whole trunk falls into the step: the pelvis tips first, the
		# armour drops on each landing and the shoulder over the loaded leg sinks.
		var tip: float = 0.3 if _run else 0.05
		# Behind the greatsword he runs shoulder first, the blade trailing over the other.
		var lead: float = -0.42 if _run and not _dual else 0.0
		var sink: float = (0.075 if _run else 0.035) * sin(angle - 0.25)
		var hips: Basis = (
			Basis(Vector3.UP, yaw * (1.7 if _run else 1.0))
			* Basis(Vector3.RIGHT, tip)
			* _skeleton.get_bone_global_rest(hip).basis
		)
		var chest: float = (0.14 if _dual else 0.073) * (2.1 if _run else 1.0) * cos(angle - 0.38)
		var pitch: float = (0.52 if _run else 0.07) + compression * (0.07 if _run else 0.027)
		var counter: Basis = (
			Basis(Vector3.RIGHT, pitch)
			* Basis(Vector3.UP, chest + lead)
			* Basis(Vector3.FORWARD, sink)
		)
		var spine: int = _skeleton.find_bone(&"spine_01")
		var spine_turn: Basis = _skeleton.get_bone_global_pose(spine).basis

		_set_turn(hip, hips)
		_set_turn(spine, counter * spine_turn)
		_tension.turn_in_body(_skeleton, &"neck_01", Vector3.UP, -chest - lead)
		_tension.turn_in_body(_skeleton, &"neck_01", Vector3.RIGHT, -(pitch + tip) * 0.85)
		if _dual:
			_carry_daggers(angle)

	_skeleton.set_bone_pose_position(hip, parent.affine_inverse() * point)
	_leg("l", 1.0, phase)
	_leg("r", -1.0, fmod(phase + 0.5, 1.0))


## The shoulder leads the step. The elbow folds a beat later, carrying the
## guard up past the breastplate on the way forward, clear of the rising knee.
func _carry_daggers(angle: float) -> void:
	var backswing: float = (0.74 if _run else 0.24) * cos(angle - 0.17)
	var fold: float = cos(angle - 0.44)
	var room: float = 0.19 if _run else 0.105
	var tuck: float = 0.42 if _run else 0.11
	# The trunk leans into the run: bring both arms back under the shoulders.
	var hang: float = 0.42 if _run else 0.0
	# The left shoulder already leads in the idle guard. At the right footfall
	# its fist has to lift clear of the high right shoulder.
	var left_fold: float = tuck + (0.17 if _run else 0.06)

	_tension.turn_in_body(_skeleton, &"upperarm_l", Vector3.BACK, room)
	_tension.turn_in_body(_skeleton, &"upperarm_r", Vector3.BACK, -room)
	_tension.turn_in_body(_skeleton, &"upperarm_l", Vector3.RIGHT, backswing - hang)
	_tension.turn_in_body(_skeleton, &"upperarm_r", Vector3.RIGHT, -backswing - hang)
	_tension.turn_in_body(_skeleton, &"lowerarm_l", Vector3.LEFT, left_fold * (1.0 - fold))
	_tension.turn_in_body(_skeleton, &"lowerarm_r", Vector3.LEFT, tuck * (1.0 + fold))


func _set_turn(bone: int, world: Basis) -> void:
	var parent: int = _skeleton.get_bone_parent(bone)
	var local: Basis = _skeleton.get_bone_global_pose(parent).basis.inverse() * world

	_skeleton.set_bone_pose_rotation(bone, local.orthonormalized().get_rotation_quaternion())


## Ball of the boot in model space. During support z + distance travelled is constant.
## Cubic return matches ground velocity at both ends. Lift peaks early on the run.
func _leg(side: String, sign_side: float, phase: float) -> void:
	var thigh: int = _skeleton.find_bone("thigh_" + side)
	var calf: int = _skeleton.find_bone("calf_" + side)
	var foot: int = _skeleton.find_bone("foot_" + side)
	var toes: int = _skeleton.find_bone("ball_" + side)
	var boot: Transform3D = _skeleton.get_bone_global_rest(foot)
	var ball: Transform3D = _skeleton.get_bone_global_rest(toes)
	var support: float = 0.333333 if _run else 0.583333
	var swing: float = clampf((phase - support) / (1.0 - support), 0.0, 1.0)
	var arc: float = sin(PI * swing)
	var rise: float = (0.21 if _run else 0.083) * arc * arc * (1.4 - swing)
	var heel: float = smoothstep(support * 0.62, support, phase)
	var roll: float = (0.8 if _run else 0.48) * heel * (1.0 - smoothstep(0.12, 0.8, swing))
	# Dorsiflex before landing. Ease out before support to keep the heel clear.
	roll -= (
		(0.16 if _run else 0.068)
		* smoothstep(0.51, 0.69, swing)
		* (1.0 - smoothstep(0.69, 0.91, swing))
	)
	var yaw: float = sign_side * (0.045 if _run else 0.095)
	var across: float = (0.118 if _run else 0.146) + arc * arc * 0.025
	var forward: float = (
		(0.415 if _run else 0.444) + _distance * (smoothstep(0.0, 1.0, swing) - phase)
	)
	var flat: Basis
	var tilted: Basis
	var ankle: Vector3

	if _still:
		yaw = 0.1 if side == "l" else -0.42
		across = 0.202 if _dual else 0.244
		forward = 0.105 + sign_side * (0.176 if _dual else 0.221)
		rise = 0.0
		roll = 0.0
	flat = Basis(Vector3.UP, yaw)
	tilted = flat * Basis(Vector3.RIGHT, roll)
	ankle = (
		Vector3(sign_side * across, ball.origin.y + rise, forward)
		+ tilted * (boot.origin - ball.origin)
	)
	_solve(thigh, calf, foot, ankle, flat * Vector3(sign_side * 0.095, 0, 1))
	_set_turn(foot, tilted * boot.basis)
	_set_turn(toes, flat * Basis(Vector3.RIGHT, roll * smoothstep(0.0, 0.25, swing)) * ball.basis)


func _solve(thigh: int, calf: int, foot: int, ankle: Vector3, pole: Vector3) -> void:
	var hip: Vector3 = _skeleton.get_bone_global_pose(thigh).origin
	var upper: float = _skeleton.get_bone_rest(calf).origin.length()
	var lower: float = _skeleton.get_bone_rest(foot).origin.length()
	var joints: PackedVector3Array = _grip.solve_two_bone(hip, ankle, upper, lower, pole)
	var hinge: Vector3 = (joints[0] - hip).cross(joints[1] - hip)

	_reach_error = maxf(_reach_error, ankle.distance_to(joints[1]))
	_set_turn(thigh, _grip.frame_from(hinge, joints[0] - hip))
	_set_turn(calf, _grip.frame_from(hinge, joints[1] - joints[0]))
