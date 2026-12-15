extends GutTest
## O escudo erguido segura o que vem da frente num arco de 160° (F14 da comparação com Elden Ring):
## o lobo e o bandido, que dão a volta e batem de lado, não passam mais por fora dele.

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const HEALTH: Vitals.Pool = Vitals.Pool.HEALTH

var _player: PlayerController
var _combat: PlayerCombat
var _vitals: Vitals


func before_each() -> void:
	var floor_body: StaticBody3D = StaticBody3D.new()
	var floor_shape: CollisionShape3D = CollisionShape3D.new()

	floor_shape.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(floor_shape)
	add_child_autofree(floor_body)
	_player = PLAYER_SCENE.instantiate()
	add_child_autofree(_player)
	_combat = _player.get_node("PlayerCombat")
	_vitals = _player.get_node("Vitals")


func test_the_shield_holds_a_blow_from_the_side_of_the_front_but_not_from_past_it() -> void:
	var fighter: UnarmedFighter = _player.get_node("UnarmedFighter")
	var attacker: Node3D = Node3D.new()
	var model: Node3D = _player.get_node("CharacterModel")
	var chest: Vector3 = _player.global_position + Vector3.UP

	fighter.set_blocking(true)

	# 75° para o lado da frente: onde o lobo e o bandido batem depois de dar a volta.
	var from_side: Vector3 = model.global_basis.z.rotated(Vector3.UP, deg_to_rad(75.0))

	_combat.take_world_impact(Impact.new(chest + from_side * 0.4, -from_side, 1.2, 50.0), attacker)
	assert_almost_eq(_vitals.value(HEALTH), 190.0, 1.0, "dentro do arco de 160°: segura")

	var past_side: Vector3 = model.global_basis.z.rotated(Vector3.UP, deg_to_rad(-95.0))

	_combat.take_world_impact(Impact.new(chest + past_side * 0.4, -past_side, 1.2, 50.0), attacker)
	attacker.free()
	assert_almost_eq(_vitals.value(HEALTH), 140.0, 1.0, "de mais de 80° para o lado entra cheio")


func test_with_the_aim_locked_the_raised_shield_faces_the_target_even_walking_away() -> void:
	var fighter: UnarmedFighter = _player.get_node("UnarmedFighter")
	var model: Node3D = _player.get_node("CharacterModel")

	_player.lock_facing = Vector3.RIGHT
	Input.action_press(&"move_left")
	await wait_physics_frames(3)
	fighter.set_blocking(true)
	await wait_physics_frames(40)
	Input.action_release(&"move_left")

	assert_true(fighter.is_blocking(), "o escudo continuou erguido")
	assert_gt(model.global_basis.z.normalized().x, 0.9, "o corpo virou para o alvo travado")


func test_without_a_lock_the_raised_shield_turns_to_where_the_camera_looks() -> void:
	# 13/12: parado de escudo erguido o corpo ficava virado para onde andou por último, e o lobo
	# que rodeia mordia por fora do escudo (9 mordidas, 0 defesas). Agora vira para a câmera.
	var fighter: UnarmedFighter = _player.get_node("UnarmedFighter")
	var model: Node3D = _player.get_node("CharacterModel")
	var camera: Node3D = _player.get_node("CameraYaw")

	camera.global_rotation.y = -PI * 0.5
	fighter.set_blocking(true)
	await wait_physics_frames(40)

	assert_gt(model.global_basis.z.normalized().x, 0.9, "de frente para onde a câmera olha")
