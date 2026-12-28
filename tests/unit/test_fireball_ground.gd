extends GutTest
## O chão embaixo da bola de fogo carregando (FireballChargeBurn): pedido do dono, queima
## redondo embaixo dela, crescendo com a carga e em brasa até soltar; o chão de cratera ainda
## queima; o queimado não pinta quem conjura.

const FLOOR_LENGTH: float = 80.0

var _stage: Node3D


func before_each() -> void:
	_stage = Node3D.new()
	add_child_autofree(_stage)


func after_each() -> void:
	for piece in get_tree().get_nodes_in_group(ScorchTrail.GROUP):
		piece.remove_from_group(ScorchTrail.GROUP)
		piece.free()


## Pedido do dono: carregando, o chão embaixo da bola queima e cresce com a carga.
func test_charging_burns_the_ground_under_the_ball() -> void:
	var ball: Node3D = Node3D.new()
	var burn: FireballChargeBurn
	var pieces: Array[Node]
	var patch: ScorchTrail
	var half_size: Vector3

	_add_floor(GroundSurface.Kind.GRASS)
	_stage.add_child(ball)
	ball.global_position = Vector3(0.0, 1.3, 0.0)
	await wait_physics_frames(2)
	burn = FireballChargeBurn.new(ball)
	burn.update(FireballChargeBurn.MIN_CHARGE * 0.5)

	assert_eq(get_tree().get_nodes_in_group(ScorchTrail.GROUP).size(), 0, "too weak yet")

	burn.update(0.5)
	patch = get_tree().get_nodes_in_group(ScorchTrail.GROUP)[0]
	half_size = patch.size
	assert_almost_eq(half_size.x, FireballChargeBurn.ground_radius_for(0.5) * 2.0, 0.001)

	burn.update(0.55)
	assert_eq(patch.size, half_size, "not per frame")
	burn.update(1.0)
	pieces = get_tree().get_nodes_in_group(ScorchTrail.GROUP)

	assert_eq(pieces.size(), 1, "the same patch grows in place instead of stacking projectors")
	assert_eq(pieces[0], patch)
	assert_gt(patch.size.x, half_size.x, "grows with the charge")
	assert_almost_eq(patch.size.x, FireballChargeBurn.ground_radius_for(1.0) * 2.0, 0.001)


## Regressão: com uma mancha só que crescia no lugar, quem andava carregando arrastava o queimado
## junto e o chão que já tinha queimado atrás voltava a ficar limpo.
func test_charging_while_walking_leaves_the_earlier_burn_behind() -> void:
	var ball: Node3D = Node3D.new()
	var burn: FireballChargeBurn
	var start: Vector3 = Vector3(0.0, 1.3, 0.0)
	var centers: Array[Vector3] = []

	_add_floor(GroundSurface.Kind.GRASS)
	_stage.add_child(ball)
	ball.global_position = start
	await wait_physics_frames(2)
	burn = FireballChargeBurn.new(ball)
	burn.update(0.5)
	ball.global_position = start + Vector3.BACK * 12.0
	burn.update(0.6)

	for piece: ScorchTrail in get_tree().get_nodes_in_group(ScorchTrail.GROUP):
		centers.append(piece.global_position)

	assert_eq(centers.size(), 2)
	assert_true(
		centers.any(func(center: Vector3) -> bool: return center.distance_to(start) < 1.5),
		"the first burn stays where the caster stood"
	)


## Regressão: o chão embaixo da bola esfriava com ela ainda nas mãos; só esfria depois de soltar.
func test_the_ground_under_the_held_ball_stays_hot_until_release() -> void:
	var ball: Node3D = Node3D.new()
	var burn: FireballChargeBurn
	var patch: ScorchTrail

	_add_floor(GroundSurface.Kind.GRASS)
	_stage.add_child(ball)
	ball.global_position = Vector3(0.0, 1.3, 0.0)
	await wait_physics_frames(2)
	burn = FireballChargeBurn.new(ball)
	burn.update(1.0)
	patch = get_tree().get_nodes_in_group(ScorchTrail.GROUP)[0]
	await wait_seconds(0.5)

	assert_almost_eq(patch.emission_energy, ScorchTrail.GLOW_ENERGY, 0.001, "still under the ball")
	assert_almost_eq(patch.size.x, patch.size.z, 0.01, "round, not a strip")

	burn.release()
	await wait_seconds(0.5)

	assert_lt(patch.emission_energy, ScorchTrail.GLOW_ENERGY, "cools once thrown")


## Regressão: o chão de cratera não era capim, e a bola parava de queimar e cavar em cima dele.
func test_crater_ground_still_burns() -> void:
	var ground: BlastGround = BlastGround.new()
	var bodies: Array[Node]

	ground.size = 8.0
	ground.vertices_per_meter = 1.0
	add_child_autofree(ground)
	bodies = ground.get_children().filter(func(node: Node) -> bool: return node is BlastGroundBody)

	assert_true(FireballTrail.burns(bodies[0]))


## Regressão: o queimado embaixo da bola pintava as pernas de quem conjura (decalque na camada 1).
func test_ground_decals_skip_the_body() -> void:
	var model: CharacterModel = (
		load("res://features/player/character_model.tscn").instantiate() as CharacterModel
	)
	var parts: Array[Node]

	model.body_scene = load("res://art/characters/adventurer_male.gltf")
	add_child_autofree(model)
	parts = model.find_children("*", "VisualInstance3D", true, false)

	assert_gt(parts.size(), 0)
	assert_false(
		parts.any(func(part: VisualInstance3D) -> bool: return part.layers & 1),
		"no body part on the decal layer"
	)


func _add_floor(kind: GroundSurface.Kind) -> void:
	var floor_body: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()

	box.size = Vector3(20.0, 1.0, FLOOR_LENGTH)
	shape.shape = box
	floor_body.add_child(shape)
	floor_body.position = Vector3(0.0, -0.5, FLOOR_LENGTH * 0.5 - 5.0)
	floor_body.set_meta(GroundSurface.META_NAME, kind)
	_stage.add_child(floor_body)
