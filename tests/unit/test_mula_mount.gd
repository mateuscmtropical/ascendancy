extends GutTest

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const MULA_SCENE: PackedScene = preload("res://features/mobs/mula_sem_cabeca.tscn")

var _player: PlayerController
var _mula: MulaSemCabeca
var _mount: MulaMount


## Só no preparo da desmontagem: o teste envia toques em ticks de física, mas o jogo
## compara tempo de relógio. Represente o tempo desses ticks sem forçar voo nem substituir
## a decisão de MountRider; os testes próprios de toque usam o relógio normal do jogo.
class PhysicsTapRider extends MountRider:
	var _tap_ticks: Dictionary[StringName, int] = {}

	func _is_double_tap(action: StringName) -> bool:
		var tick: int = Engine.get_physics_frames()

		if _tap_ticks.has(action):
			var elapsed: float = float(tick - _tap_ticks[action]) / Engine.physics_ticks_per_second
			_last_tap_seconds[action] = Time.get_ticks_msec() / 1000.0 - elapsed

		var accepted: bool = super._is_double_tap(action)

		if accepted:
			_tap_ticks.erase(action)
		else:
			_tap_ticks[action] = tick

		return accepted


func before_each() -> void:
	var floor_body: StaticBody3D = StaticBody3D.new()
	var floor_shape: CollisionShape3D = CollisionShape3D.new()

	floor_shape.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(floor_shape)
	add_child_autofree(floor_body)

	_mula = MULA_SCENE.instantiate()
	add_child_autofree(_mula)
	_mula.position = Vector3(0.0, 0.0, -1.5)
	_mount = _mula.get_node("MountReach") as MulaMount

	_player = PLAYER_SCENE.instantiate()
	add_child_autofree(_player)
	await wait_physics_frames(5)


func after_each() -> void:
	Input.action_release(&"move_forward")
	Input.action_release(&"jump")
	Input.action_release(&"sprint")
	Input.action_release(&"dodge")


func test_prompt_shows_when_the_player_is_near() -> void:
	assert_true(_mount.get_node("Prompt").visible)


func test_riding_carries_the_mula_along() -> void:
	var start: Vector3

	_mount.toggle_ride(_player)
	await wait_physics_frames(2)
	start = _mula.global_position
	Input.action_press(&"move_forward")
	await wait_physics_frames(60)

	assert_true(_player.is_riding())
	assert_gt(start.distance_to(_mula.global_position), 3.0, "mula galloped with the rider")
	assert_almost_eq(_mula.global_position.x, _player.global_position.x, 0.01)
	assert_false(_mount.get_node("Prompt").visible, "no prompt while riding")


## Montar conjurando deixava a câmera baixa a cavalgada inteira, e a magia presa na mão.
func test_mounting_drops_the_spell_in_hand_and_keeps_the_riding_view() -> void:
	var wheel: SpellWheel = _player.get_node("SpellWheel")
	var spell: DragonSpell = _player.get_node("DragonSpell")
	var camera: PlayerCamera = spell.aim_camera

	wheel.charging_spell = spell
	spell.begin_charge()
	spell.charge_seconds = DragonSpell.LOCK_SECONDS
	await wait_seconds(AimDrone.LOCKED_BACK_SECONDS + 0.2)
	_mount.toggle_ride(_player)
	await wait_seconds(PlayerCamera.RISE_SECONDS + AimDrone.DOWN_SECONDS)

	assert_true(_player.is_riding())
	assert_false(spell.is_charging)
	assert_almost_eq(camera.lift, RideTuning.CAMERA_LIFT, 0.01)
	assert_lt(camera.pitch(), 0.05, "no longer at the sky")


func test_the_riding_view_is_the_same_under_a_low_roof() -> void:
	var camera: PlayerCamera = _player.get_node("CameraYaw")
	var roof: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()

	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(20.0, 0.2, 20.0)
	roof.add_child(shape)
	add_child_autofree(roof)
	roof.global_position = camera.global_position + Vector3.UP * 0.8
	await wait_physics_frames(2)
	assert_lt(camera.rise(RideTuning.CAMERA_LIFT), RideTuning.CAMERA_LIFT, "the roof is low")
	_mount.toggle_ride(_player)

	assert_almost_eq(camera.lift, RideTuning.CAMERA_LIFT, 0.01)


## Restaurar o mundo com o dragão no ar baixava a câmera de quem já tinha montado.
func test_calling_the_dragon_off_leaves_the_riding_view() -> void:
	var spell: DragonSpell = _player.get_node("DragonSpell")

	spell.begin_charge()
	spell.charge_seconds = DragonSpell.CAST_SECONDS
	spell._gather()
	spell.release()
	await wait_seconds(0.5)
	_mount.toggle_ride(_player)
	Destruction.restore_world(get_tree())
	await wait_seconds(PlayerCamera.RISE_SECONDS + 0.2)

	assert_false(spell.is_dragon_out())
	assert_almost_eq(spell.aim_camera.lift, RideTuning.CAMERA_LIFT, 0.01)


func test_one_jump_tap_hops_and_lands() -> void:
	_mount.toggle_ride(_player)
	await wait_physics_frames(2)
	await _tap(&"jump")
	await wait_physics_frames(90)

	assert_almost_eq(_mula.global_position.y, 0.0, 0.1, "back on the ground")
	assert_false(_mula.is_airborne)


func test_two_jump_taps_take_the_mula_into_the_air() -> void:
	_mount.toggle_ride(_player)
	await wait_physics_frames(2)
	await _tap(&"jump")
	Input.action_press(&"jump")
	await wait_physics_frames(60)

	assert_gt(_mula.global_position.y, 2.0, "mula flies up")
	assert_true(_mula.is_airborne)


func test_hovering_mula_keeps_galloping_in_the_air() -> void:
	var gait: AnimationPlayer = _mula.find_child("AnimationPlayer", true, false)

	await _fly_up()

	assert_true(_mula.is_airborne)
	assert_eq(gait.current_animation, String(MulaSemCabeca.RUN_ANIMATION), "legs never stand still")
	assert_lt(gait.speed_scale, 1.0, "slower than a real gallop")


func test_mula_left_in_the_air_gallops_down_to_the_ground() -> void:
	var gait: AnimationPlayer = _mula.find_child("AnimationPlayer", true, false)

	var original: MountRider = _player._rider
	_player._rider = PhysicsTapRider.new(
		original._body, original._model, original._camera, original._obstacle
	)
	await _fly_up()
	assert_true(_player._rider.is_flying, "the input activated flight before dismounting")
	assert_true(_mula.is_airborne, "the mounted Mula is airborne")
	_mount.toggle_ride(_player)
	await wait_physics_frames(2)

	assert_gt(_mula.global_position.y, 1.0, "still up there")
	assert_eq(gait.current_animation, String(MulaSemCabeca.RUN_ANIMATION), "not frozen in the air")
	assert_almost_eq(gait.speed_scale, 1.0, 0.01)

	await wait_physics_frames(90)

	assert_almost_eq(_mula.global_position.y, 0.0, 0.1, "landed")
	assert_eq(gait.current_animation, String(MulaSemCabeca.IDLE_ANIMATION))


func test_two_sprint_taps_fire_the_turbo() -> void:
	var start: Vector3

	_mount.toggle_ride(_player)
	await wait_physics_frames(2)
	await _tap(&"sprint")
	Input.action_press(&"sprint")
	await wait_physics_frames(2)

	assert_true(_mula.is_turbo_on(), "fire jet on")

	start = _mula.global_position
	await wait_physics_frames(60)

	assert_gt(start.distance_to(_mula.global_position), 30.0, "rocket speed")


func test_mula_walks_over_a_bench_high_step() -> void:
	var step_body: StaticBody3D = StaticBody3D.new()
	var step_shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()

	box.size = Vector3(6.0, 0.55, 1.0)
	step_shape.shape = box
	step_body.add_child(step_shape)
	step_body.position = Vector3(0.0, 0.275, -6.0)
	add_child_autofree(step_body)
	_mount.toggle_ride(_player)
	await wait_physics_frames(2)
	Input.action_press(&"move_forward")
	await wait_physics_frames(60)

	assert_lt(_mula.global_position.z, -7.0, "crossed the bench line")


func test_summoned_mula_flies_to_the_caller() -> void:
	var caller: Node3D = Node3D.new()

	add_child_autofree(caller)
	caller.global_position = Vector3(40.0, 0.0, 30.0)
	_mount.summon_to(caller)
	await wait_physics_frames(10)

	assert_true(_mula.is_airborne, "flying over")

	await wait_physics_frames(150)

	assert_lt(_mula.global_position.distance_to(caller.global_position), 3.0, "landed beside")
	assert_false(_mount.is_flying_to_caller())


func test_rider_rises_and_falls_with_the_gallop() -> void:
	var heights: PackedFloat32Array = []
	var model: Node3D = _player.get_node("CharacterModel") as Node3D

	_mount.toggle_ride(_player)
	await wait_physics_frames(2)
	Input.action_press(&"move_forward")

	for frame in 40:
		await wait_process_frames(1)
		heights.append(model.global_position.y - _mula.global_position.y)

	assert_gt(heights[heights.size() - 1] - 0.0, 0.5, "seated up on the back")
	assert_gt(_spread(heights), 0.02, "the seat moves with the mula's back")


func test_dismount_leaves_the_mula_and_frees_the_player() -> void:
	_mount.toggle_ride(_player)
	await wait_physics_frames(5)
	_mount.toggle_ride(_player)
	await wait_physics_frames(5)

	assert_false(_player.is_riding())
	assert_false(_mount.is_ridden())
	assert_gt(_player.global_position.distance_to(_mula.global_position), 1.0, "stepped off")


## A morte e o teletransporte apeiam pelo jogador, sem passar pela montaria: ela seguia achando que
## tinha cavaleiro, não atendia à chamada e ficava parada no ar.
func test_a_player_taken_off_in_the_air_frees_the_mula_and_she_lands() -> void:
	await _fly_up()
	_player.dismount()

	assert_false(_mount.is_ridden())

	await wait_until(func() -> bool: return not _mount.is_flying_to_caller(), 5.0)

	assert_almost_eq(_mula.global_position.y, 0.0, 0.1, "desceu ao chão")


## Monta, levanta voo com dois toques no pulo e fica pairando.
func _fly_up() -> void:
	_mount.toggle_ride(_player)
	await wait_physics_frames(2)
	await _tap(&"jump")
	Input.action_press(&"jump")
	await wait_physics_frames(40)
	Input.action_release(&"jump")
	await wait_physics_frames(10)


func _tap(action: StringName) -> void:
	Input.action_press(action)
	await wait_physics_frames(2)
	Input.action_release(action)
	await wait_physics_frames(2)


func _spread(values: PackedFloat32Array) -> float:
	var lowest: float = INF
	var highest: float = -INF

	for value in values:
		lowest = minf(lowest, value)
		highest = maxf(highest, value)

	return highest - lowest


func test_the_dodge_key_does_nothing_while_riding() -> void:
	var dodge: PlayerDodge = _player.get_node("PlayerDodge")

	_mount.toggle_ride(_player)
	await wait_physics_frames(2)
	Input.action_press(&"dodge")
	await wait_physics_frames(2)

	assert_false(dodge.is_rolling(), "a roll would leave the saddle and stop the mula")
	assert_true(_player.is_riding())


func test_getting_off_drops_the_ride_speed() -> void:
	_mount.toggle_ride(_player)
	await wait_physics_frames(2)
	_player.velocity = Vector3(0.0, -30.0, 40.0)
	_mount.toggle_ride(_player)

	assert_eq(_player.velocity, Vector3.ZERO, "the gallop or a dive would carry the body away")
