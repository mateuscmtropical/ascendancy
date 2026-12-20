extends GutTest
## A câmera do ombro enquanto o dragão está no céu: sobe, olha para ele e volta, se ainda for dela.

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")

var _player: PlayerController
var _spell: DragonSpell


func before_each() -> void:
	var floor_body: StaticBody3D = StaticBody3D.new()
	var floor_shape: CollisionShape3D = CollisionShape3D.new()
	var combat: PlayerCombat

	floor_shape.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(floor_shape)
	add_child_autofree(floor_body)
	_player = PLAYER_SCENE.instantiate()
	add_child_autofree(_player)
	_spell = _player.get_node("DragonSpell")
	combat = _player.get_node("PlayerCombat")
	combat.attributes.set_level(
		HeroAttributes.Stat.INTELLIGENCE, HeroAttributes.MAX_LEVEL, combat.vitals
	)
	await wait_physics_frames(2)


func after_each() -> void:
	if is_instance_valid(_spell._effect):
		_spell._effect.free()


## Baixando a câmera ainda virada para o céu ela entrava no capim.
func test_the_camera_looks_up_at_the_dragon_and_comes_back_down() -> void:
	var camera: PlayerCamera = _spell.aim_camera
	var looks_up: float = AimDrone.DRAGON_LOOK.back_pitch

	_cast()
	await wait_seconds(AimDrone.BACK_SECONDS + 0.2)
	assert_almost_eq(camera.get_look_basis().get_euler().x, looks_up, 0.01)
	assert_gt(camera.lift, 0.5)

	await wait_seconds(AimDrone.DRAGON_LOOK.held_up_seconds + AimDrone.DOWN_SECONDS)
	assert_almost_eq(camera.get_look_basis().get_euler().x, 0.0, 0.01)
	assert_almost_eq(camera.lift, 0.0, 0.01)


## Mirada longe, a câmera também olha para os círculos e baixa depois.
func test_the_camera_also_comes_back_down_after_a_far_aimed_cast() -> void:
	var camera: PlayerCamera = _spell.aim_camera
	var looks_up: float

	_spell.begin_charge()
	await wait_seconds(0.2)
	_spell.move_aim(Vector2(0.0, -1.0e5))
	_finish_cast()
	await wait_seconds(0.1)
	looks_up = camera.get_look_basis().get_euler().x
	assert_between(looks_up, 0.1, AimDrone.DRAGON_LOOK.back_pitch + 0.01)

	await wait_seconds(AimDrone.DRAGON_LOOK.held_up_seconds + AimDrone.DOWN_SECONDS)
	assert_almost_eq(camera.get_look_basis().get_euler().x, 0.0, 0.01)
	assert_almost_eq(camera.lift, 0.0, 0.01)


## Montar na mula logo depois de soltar o dragão deixava a câmera baixa a cavalgada inteira.
func test_the_view_is_left_alone_if_something_else_took_the_camera() -> void:
	var camera: PlayerCamera = _spell.aim_camera

	_cast()
	await wait_seconds(PlayerCamera.RISE_SECONDS + 0.2)
	camera.settle_lift(RideTuning.CAMERA_LIFT)
	await wait_seconds(AimDrone.DRAGON_LOOK.held_up_seconds + PlayerCamera.RISE_SECONDS)

	assert_almost_eq(camera.lift, RideTuning.CAMERA_LIFT, 0.01)


## Quem andou sem mexer o mouse levava um giro de lado quando a câmera baixava.
func test_lowering_the_view_does_not_turn_it_sideways() -> void:
	var camera: PlayerCamera = _spell.aim_camera
	var yaw: float

	_cast()
	await wait_seconds(AimDrone.BACK_SECONDS + 0.3)
	_player.global_position += camera.global_basis.x * 20.0
	yaw = camera.global_rotation.y
	await wait_seconds(AimDrone.DRAGON_LOOK.held_up_seconds + AimDrone.DOWN_SECONDS)

	assert_almost_eq(camera.pitch(), 0.0, 0.02, "baixou")
	assert_almost_eq(camera.global_rotation.y, yaw, 0.01)


## Desistir depois da trava deixava a câmera virada para o céu, descendo para dentro do capim.
func test_giving_up_after_the_aim_locks_lowers_the_look() -> void:
	_spell.begin_charge()
	await wait_seconds(0.2)
	_spell.charge_seconds = DragonSpell.LOCK_SECONDS
	await wait_seconds(AimDrone.LOCKED_BACK_SECONDS + 0.2)
	assert_gt(_spell.aim_camera.pitch(), 0.3)
	_spell.cancel()
	await wait_seconds(maxf(AimDrone.DOWN_SECONDS, PlayerCamera.RISE_SECONDS) + 0.2)

	assert_almost_eq(_spell.aim_camera.pitch(), 0.0, 0.02)
	assert_almost_eq(_spell.aim_camera.lift, 0.0, 0.01)


## Chamado de volta ainda virando para o céu, a câmera seguia subindo a vista já baixa.
func test_calling_it_off_while_the_view_still_turns_lowers_the_look() -> void:
	_cast()
	await wait_seconds(0.15)
	Destruction.restore_world(get_tree())
	await wait_seconds(maxf(AimDrone.DOWN_SECONDS, PlayerCamera.RISE_SECONDS) + 0.2)

	assert_almost_eq(_spell.aim_camera.pitch(), 0.0, 0.02)
	assert_almost_eq(_spell.aim_camera.lift, 0.0, 0.01)


func _cast() -> void:
	_spell.begin_charge()
	_finish_cast()


func _finish_cast() -> void:
	_spell.charge_seconds = DragonSpell.CAST_SECONDS
	_spell._gather()
	_spell.release()
