extends GutTest
## What the hero does between one step and another (MoveShift): he pushes off, brakes on the foot
## that comes, turns back over a planted foot, jumps over the leg of the run and lands; the body is
## never late for the keys and the stride goes on from the foot on the ground.

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const KEYS: Array[StringName] = [
	&"move_forward", &"move_right", &"move_back", &"sprint", &"jump", &"walk"
]
const MOVES: Array[String] = [
	"Stop_L",
	"Stop_R",
	"Skid_L",
	"Skid_R",
	"Pivot_L",
	"Pivot_R",
	"Pivot_Sprint_L",
	"Pivot_Sprint_R",
	"Cut_L",
	"Cut_R",
	"Cut_Sprint_L",
	"Cut_Sprint_R",
	"Start",
	"Start_Sprint",
	"Jump",
	"Bound_L",
	"Bound_R",
	"Fall",
	"Land"
]

var _player: PlayerController
var _model: CharacterModel
var _animation: AnimationPlayer
var _shift: MoveShift


func before_each() -> void:
	var floor_body: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()

	box.size = Vector3(200.0, 1.0, 200.0)
	shape.shape = box
	floor_body.add_child(shape)
	floor_body.position.y = -0.5
	add_child_autofree(floor_body)
	_player = PLAYER_SCENE.instantiate()
	add_child_autofree(_player)
	_model = _player.get_node("CharacterModel")
	_animation = _model.get_node("AnimationPlayer")
	_shift = _player._shift
	await wait_physics_frames(20)


func after_each() -> void:
	for key in KEYS:
		Input.action_release(key)


func test_every_grip_has_every_move() -> void:
	for suffix: String in ["", "_Armed", "_Armed_Free", "_Armed_2H", "_Shield_2H"]:
		for move in MOVES:
			assert_true(_animation.has_animation(MoveShift.LIBRARY + move + suffix), move + suffix)

	for grip: WeaponPoses.Hold in WeaponPoses.Hold.values():
		assert_true(MoveShift.SUFFIX_BY_HOLD.has(grip))


func test_he_pushes_off_and_the_run_goes_on() -> void:
	Input.action_press(&"move_forward")
	await wait_physics_frames(6)

	assert_eq(_shift.kind, MoveShift.Kind.START)
	assert_string_starts_with(_animation.current_animation, "moves/Start")

	await wait_physics_frames(24)

	assert_false(_shift.is_on())
	assert_eq(_animation.current_animation, "ual1/Jog_Fwd")


func test_the_run_brakes_on_a_foot_and_rests() -> void:
	await _run(false)
	Input.action_release(&"move_forward")
	await wait_physics_frames(5)

	assert_eq(_shift.kind, MoveShift.Kind.STOP)
	assert_string_starts_with(_animation.current_animation, "moves/Stop")

	await wait_physics_frames(45)

	assert_false(_shift.is_on())
	assert_eq(_animation.current_animation, "ual1/Idle")


func test_the_sprint_skids_and_a_key_takes_him_out_at_once() -> void:
	await _run(true)
	Input.action_release(&"move_forward")
	await wait_physics_frames(6)

	assert_string_starts_with(_animation.current_animation, "moves/Skid")
	assert_true(_shift.is_scraping())

	Input.action_press(&"move_forward")
	await wait_physics_frames(3)

	assert_ne(_shift.kind, MoveShift.Kind.STOP, "he does not wait for the end of the skid")


func test_a_walk_just_settles() -> void:
	Input.action_press(&"walk")
	await _run(false)
	Input.action_release(&"move_forward")
	await wait_physics_frames(3)

	assert_false(_shift.is_on())


func test_asked_back_he_turns_over_a_planted_foot() -> void:
	var foot: Vector3
	var way: Vector3
	var yaw: float

	await _run(true)
	way = _player.velocity.normalized()
	yaw = _model.global_rotation.y
	Input.action_release(&"move_forward")
	Input.action_press(&"move_back")
	await wait_physics_frames(12)

	assert_true(_shift.is_turning())
	assert_gt(_player.velocity.dot(way), 0.0, "still braking")

	foot = _shift.front_foot()
	await wait_physics_frames(6)

	assert_lt(foot.distance_to(_shift.front_foot()), 0.16, "the foot in front holds the ground")

	await wait_physics_frames(16)

	assert_lt(_player.velocity.dot(way), -5.0, "and he is off the other way")
	assert_almost_eq(absf(angle_difference(yaw, _model.global_rotation.y)), PI, 0.05)
	assert_false(_shift.is_turning())


## Hunted, the brake of that turn kept his back longer to who came for him and the shield went up
## late: a camp of three bandits took 70 % of his life and not 54 % (test_creature_balance).
func test_hunted_he_turns_back_with_no_flourish() -> void:
	var way: Vector3
	var asked_at: int

	await _run(true)
	way = _player.velocity.normalized()
	PlayerCombat.feel_hunted(_player, _player)
	Input.action_release(&"move_forward")
	Input.action_press(&"move_back")
	asked_at = Engine.get_physics_frames()
	await wait_physics_frames(4)

	assert_false(_shift.is_turning())

	await wait_until(func() -> bool: return _model.global_basis.z.dot(way) < -0.9, 1.0)

	assert_lt(Engine.get_physics_frames() - asked_at, 19, "he faces them within 0.3 s")


func test_square_to_the_side_he_throws_the_outer_foot_and_leaves_by_it() -> void:
	await _run(false)
	Input.action_release(&"move_forward")
	Input.action_press(&"move_right")
	await wait_physics_frames(5)

	assert_eq(_shift.kind, MoveShift.Kind.CUT)
	assert_true(_shift.is_left, "to the right, over the left foot")
	assert_string_starts_with(_animation.current_animation, "moves/Cut_L")

	await wait_physics_frames(25)

	assert_false(_shift.is_on())
	assert_eq(_animation.current_animation, "ual1/Jog_Fwd")


func test_a_jump_takes_him_out_of_the_turn() -> void:
	await _run(true)
	Input.action_release(&"move_forward")
	Input.action_press(&"move_back")
	await wait_physics_frames(8)
	Input.action_press(&"jump")
	await wait_physics_frames(4)

	assert_false(_player.is_on_floor())
	assert_false(_shift.is_turning())


func test_he_jumps_over_the_leg_of_the_run_and_lands_on_it() -> void:
	await _run(false)
	Input.action_press(&"jump")
	await wait_physics_frames(6)

	assert_string_starts_with(_animation.current_animation, "moves/Bound")

	await wait_until(_player.is_on_floor, 2.0)
	await wait_physics_frames(3)

	assert_eq(_animation.current_animation, "ual1/Jog_Fwd", "running on")


func test_standing_he_jumps_from_both_feet_and_lands_on_his_knees() -> void:
	Input.action_press(&"jump")
	await wait_physics_frames(6)

	assert_eq(_animation.current_animation, "moves/Jump")

	await wait_until(_player.is_on_floor, 2.0)
	await wait_physics_frames(3)

	assert_eq(_animation.current_animation, "moves/Land")

	await wait_physics_frames(40)

	assert_eq(_animation.current_animation, "ual1/Idle")


## A puff that is not born yet has no size: drawn whole it was a black ball under the foot.
func test_the_dust_of_the_skid_hides_what_is_not_born() -> void:
	var trail: CPUParticles3D = _player.find_child("Skid", true, false)

	assert_true((trail.material_override as BaseMaterial3D).billboard_keep_scale)


func _run(is_sprint: bool) -> void:
	if is_sprint:
		Input.action_press(&"sprint")

	Input.action_press(&"move_forward")
	await wait_physics_frames(60)
