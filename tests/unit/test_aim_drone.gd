extends GutTest
## A vista de cima da mira da explosão: mostra o alvo onde quer que ele esteja e devolve a câmera.

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const SETTLE_SECONDS: float = 1.6

var _player: PlayerController
var _spell: ExplosionSpell
var _drone: AimDrone
var _shoulder: Camera3D


func before_each() -> void:
	var floor_body: StaticBody3D = StaticBody3D.new()
	var floor_shape: CollisionShape3D = CollisionShape3D.new()

	floor_shape.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(floor_shape)
	add_child_autofree(floor_body)
	_player = PLAYER_SCENE.instantiate()
	add_child_autofree(_player)
	_spell = _player.get_node("ExplosionSpell")
	_drone = _player.get_node("AimDrone")
	_shoulder = _drone.player_camera.lens()
	_player.make_camera_current()
	await wait_physics_frames(2)


func after_each() -> void:
	_spell.cancel()


## Da câmera do ombro o chão do alvo sumia, no plano e do alto de um morro.
func test_the_target_stays_in_the_middle_of_the_view_wherever_it_goes() -> void:
	var screen: Vector2 = get_viewport().get_visible_rect().size

	_spell.begin_charge()

	for aim: Vector2 in [Vector2(0.0, -200.0), Vector2(150.0, 60.0), Vector2(-40.0, 190.0)]:
		var seen: Vector2

		_spell.aim_offset = aim
		await wait_seconds(SETTLE_SECONDS)
		seen = _drone.unproject_position(_spell.target_now()) / screen

		assert_true(_drone.current)
		assert_false(_drone.is_position_behind(_spell.target_now()))
		assert_between(seen.x, 0.45, 0.55, str(aim))
		assert_between(seen.y, 0.5, 0.7, str(aim))


func test_the_view_stays_above_a_hill_behind_the_target() -> void:
	var hill: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	var top: float = 220.0

	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = Vector3(400.0, top, 400.0)
	hill.add_child(shape)
	hill.collision_layer = Destruction.WORLD_LAYER
	add_child_autofree(hill)
	hill.global_position = Vector3(0.0, top / 2.0, 230.0)
	await wait_physics_frames(2)

	assert_almost_eq(
		_drone.view_of(Vector3(0.0, 0.0, 0.0)).origin.y, top + AimDrone.GROUND_CLEARANCE, 0.1
	)


func test_the_camera_comes_back_to_the_shoulder_facing_the_target() -> void:
	var to_target: Vector3

	_spell.begin_charge()
	_spell.aim_offset = Vector2(150.0, 60.0)
	await wait_seconds(AimDrone.OUT_SECONDS)
	_spell.charge_seconds = ChargeCircles.closes_at(ChargeCircles.AIM_CIRCLES - 1)
	await wait_seconds(AimDrone.LOCKED_BACK_SECONDS + 0.3)

	to_target = _shoulder.global_position.direction_to(_spell.locked_target)
	assert_true(_shoulder.current, "the rest of the charge is seen from the shoulder")
	assert_false(_drone.is_processing())
	assert_gt(to_target.dot(-_shoulder.global_basis.z), 0.97)


func test_giving_up_brings_the_camera_back() -> void:
	_spell.begin_charge()
	await wait_seconds(AimDrone.OUT_SECONDS)
	_spell.cancel()
	await wait_seconds(AimDrone.BACK_SECONDS + 0.2)

	assert_true(_shoulder.current)


## De 200 m de altura o zumbido e os sinos dos círculos, que tocam no corpo, quase sumiam.
func test_it_is_heard_from_the_body() -> void:
	_spell.begin_charge()
	await wait_seconds(AimDrone.OUT_SECONDS + 0.2)

	assert_true(_drone._ears.is_current())
	assert_lt(_drone._ears.global_position.distance_to(_player.global_position), 6.0)
	_spell.cancel()
	await wait_seconds(AimDrone.BACK_SECONDS + 0.2)
	assert_false(_drone._ears.is_current())


## Olhando um pouco para cima a câmera descia para dentro do capim; sob um teto ela não o atravessa.
func test_the_shoulder_view_rises_over_the_grass_but_not_through_a_ceiling() -> void:
	var ceiling: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	var camera: PlayerCamera = _drone.player_camera

	camera.rise(AimDrone.BACK_LIFT)
	await wait_seconds(PlayerCamera.RISE_SECONDS + 0.1)
	assert_almost_eq(camera.lift, AimDrone.BACK_LIFT, 0.01)
	camera.rise(0.0)
	await wait_seconds(PlayerCamera.RISE_SECONDS + 0.1)
	assert_almost_eq(camera.lift, 0.0, 0.01)

	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = Vector3(20.0, 0.2, 20.0)
	ceiling.add_child(shape)
	ceiling.collision_layer = Destruction.WORLD_LAYER
	add_child_autofree(ceiling)
	ceiling.global_position = _player.global_position + Vector3.UP * 2.6
	await wait_physics_frames(2)
	camera.rise(AimDrone.BACK_LIFT)
	await wait_seconds(PlayerCamera.RISE_SECONDS + 0.1)
	assert_lt(camera.global_position.y, _player.global_position.y + 2.3)
