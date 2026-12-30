extends GutTest
## A bola de fogo cheia rente ao chão do mundo gerado (com o chão de cratera que ela abre): deixa
## o rastro queimado e o fogo vivo. Regressão do dono: no jogo ela voava sem queimar nada.

const WORLD_SEED: int = 4242
const BALL_SCENE: PackedScene = preload("res://features/combat/fireball.tscn")
const HAND_HEIGHT: float = 1.4
## Mira na mesma altura do chão lá na frente: a bola acompanha o relevo, rente a ele.
const AIM_DISTANCE: float = 20.0

var _streamer: WildsStreamer
var _scars: WildsScars
var _spawn: Vector3


func before_each() -> void:
	_streamer = add_child_autoqfree(WildsStreamer.new())
	_streamer.open_world(WORLD_SEED)
	_scars = WildsScars.new()
	_scars.streamer = _streamer
	add_child_autoqfree(_scars)
	_spawn = Wilds.find_spawn(_streamer.terrain)
	_streamer.solid_radius = 3
	_streamer.load_around(_spawn)


func after_each() -> void:
	for piece in get_tree().get_nodes_in_group(ScorchTrail.GROUP):
		piece.remove_from_group(ScorchTrail.GROUP)
		piece.free()


func test_a_full_ball_skimming_the_wilds_leaves_a_trail() -> void:
	var ball: Fireball = BALL_SCENE.instantiate()
	var ground: float = _streamer.height_at(_spawn.x, _spawn.z)
	var aim: Vector3 = _spawn + _clear_way() * AIM_DISTANCE
	var direction: Vector3

	add_child_autoqfree(ball)
	ball.global_position = Vector3(_spawn.x, ground + HAND_HEIGHT, _spawn.z)
	await wait_physics_frames(3)
	aim.y = _streamer.height_at(aim.x, aim.z) + HAND_HEIGHT
	direction = ball.global_position.direction_to(aim)
	ball.launch(direction, FireballSpell.MAX_ENERGY, null)

	await wait_physics_frames(30)
	assert_gt(get_tree().get_nodes_in_group(ScorchTrail.GROUP).size(), 4)

	await wait_until(func() -> bool: return _scars.burning_cell_count() > 0, 5.0)
	assert_gt(_scars.burning_cell_count(), 0, "live fire along the trail, like the blast")


## Pedido do dono: o chão embaixo da bola carregando tem o fogo vivo da explosão, não só brasa.
func test_the_held_ball_lights_live_fire_under_it() -> void:
	var ball: Node3D = Node3D.new()
	var ground: float = _streamer.height_at(_spawn.x, _spawn.z)
	var burn: FireballChargeBurn

	add_child_autoqfree(ball)
	ball.global_position = Vector3(_spawn.x, ground + HAND_HEIGHT, _spawn.z)
	await wait_physics_frames(3)
	burn = FireballChargeBurn.new(ball)
	burn.update(0.5)
	burn.update(1.0)

	await wait_until(func() -> bool: return _scars.burning_cell_count() > 0, 5.0)
	assert_gt(_scars.burning_cell_count(), 0)


## Regressão: open_ground seguia sondando 120 m debaixo do chão quando o disparo era mirado no
## terreno a 12 m e abria uma cicatriz de ~150 m. Deve parar no impacto e ficar até ~40 m.
func test_aiming_at_ground_twelve_meters_ahead_opens_a_small_scar() -> void:
	var ball: Fireball = BALL_SCENE.instantiate()
	var ground: float = _streamer.height_at(_spawn.x, _spawn.z)
	var target: Vector3 = _spawn + Vector3.BACK * 12.0
	var scar: WildsScar

	add_child_autoqfree(ball)
	ball.global_position = Vector3(_spawn.x, ground + HAND_HEIGHT, _spawn.z)
	await wait_physics_frames(3)
	target.y = _streamer.height_at(target.x, target.z)
	ball.launch(ball.global_position.direction_to(target), FireballSpell.MAX_ENERGY, null)
	_scars.flush_jobs()

	assert_eq(_scars.scars().size(), 1)
	scar = _scars.scars()[0]
	assert_lte(scar.rect.size.x, 40.0, "disparo a 12 m não abre cicatriz gigante")
	assert_lte(scar.rect.size.y, 40.0, "cicatriz quadrada dentro de 40 m")
	assert_true(scar.rect.has_point(Vector2(_spawn.x, _spawn.z)), "cobre o início do rastro")
	assert_true(scar.rect.has_point(Vector2(target.x, target.z)), "cobre o ponto do impacto")


## Regressão: mesmo sem colisor físico no caminho, a sonda de open_ground para assim que cruza
## abaixo do relevo (spot.y < ground) e não abre cicatriz de 150 m.
func test_open_ground_stops_underground_without_physics_collider() -> void:
	var ball: Node3D = add_child_autoqfree(Node3D.new())
	var ground: float = _streamer.height_at(_spawn.x, _spawn.z)
	var target: Vector3 = _spawn + Vector3.BACK * 12.0
	var trail: FireballTrail
	var max_radius: float = Fireball.MAX_BALL_RADIUS * Fireball.FLIGHT_GROWTH
	var scar: WildsScar

	for shape: CollisionShape3D in _streamer.find_children("*", "CollisionShape3D", true, false):
		shape.disabled = true

	ball.global_position = Vector3(_spawn.x, ground + HAND_HEIGHT, _spawn.z)
	await wait_physics_frames(2)
	target.y = _streamer.height_at(target.x, target.z)
	trail = FireballTrail.new(ball, Fireball.MAX_BALL_RADIUS, null)
	trail.open_ground(ball.global_position.direction_to(target), max_radius, Fireball.MAX_RANGE)
	_scars.flush_jobs()

	assert_eq(_scars.scars().size(), 1)
	scar = _scars.scars()[0]
	assert_lte(scar.rect.size.x, 40.0, "para ao entrar debaixo do relevo")


## Regressão: uma parede a 10 m corta a sonda de open_ground no primeiro impacto real.
func test_open_ground_stops_at_an_obstacle_in_its_path() -> void:
	var wall: StaticBody3D = add_child_autoqfree(StaticBody3D.new())
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	var ball: Fireball = BALL_SCENE.instantiate()
	var ground: float = _streamer.height_at(_spawn.x, _spawn.z)
	var scar: WildsScar

	box.size = Vector3(12.0, 12.0, 1.0)
	shape.shape = box
	wall.add_child(shape)
	wall.global_position = Vector3(_spawn.x, ground + 4.0, _spawn.z + 10.0)
	add_child_autoqfree(ball)
	ball.global_position = Vector3(_spawn.x, ground + HAND_HEIGHT, _spawn.z)
	await wait_physics_frames(3)
	ball.launch(Vector3.BACK, FireballSpell.MAX_ENERGY, null)
	_scars.flush_jobs()

	assert_eq(_scars.scars().size(), 1)
	scar = _scars.scars()[0]
	assert_lte(scar.rect.size.x, 40.0, "parede a 10 m limita a cicatriz do rastro")


## Regressão: os passos de ignite durante a carga não podem esperar a SteadyThread do fogo na
## thread principal; enfileiram a frente e deixam a thread do fogo acender no próximo passo.
func test_charge_burn_ignite_does_not_block_a_busy_fire_thread() -> void:
	var ball: Node3D = add_child_autoqfree(Node3D.new())
	var ground: float = _streamer.height_at(_spawn.x, _spawn.z)
	var burn: FireballChargeBurn
	var scar: WildsScar
	var started: Semaphore = Semaphore.new()

	ball.global_position = Vector3(_spawn.x, ground + HAND_HEIGHT, _spawn.z)
	await wait_physics_frames(3)
	burn = FireballChargeBurn.new(ball)
	burn.update(0.4)
	_scars.flush_jobs()
	scar = _scars.scars()[0]
	scar.fire._thread.wait()
	scar.fire._thread.start(
		func() -> void:
			started.post()
			OS.delay_msec(150)
	)
	started.wait()

	burn.update(0.6)
	_scars.flush_jobs()

	assert_true(scar.fire._thread.is_busy(), "ignite da carga não parou esperando a thread do fogo")
	assert_false(scar.fire._queued_ignites.is_empty(), "frente entrou na fila sem travar")
	scar.fire._thread.wait()

	await wait_until(func() -> bool: return scar.fire._cells.burning.size() > 0, 5.0)
	assert_gt(scar.fire._cells.burning.size(), 0, "o fogo enfileirado acende de verdade")


## Um rumo sem tronco nem pedra na frente da bola: onde ela nasce o mundo pode ter plantado algo.
func _clear_way() -> Vector3:
	var from: Vector2 = Vector2(_spawn.x, _spawn.z)

	for turn in 16:
		var way: Vector3 = Vector3.BACK.rotated(Vector3.UP, TAU * turn / 16.0)
		var to: Vector2 = from + Vector2(way.x, way.z) * AIM_DISTANCE
		var blockers: Array = Array(_streamer.obstacles_near(from.x, from.y, AIM_DISTANCE + 4.0)).filter(
			func(circle: Vector3) -> bool:
				var middle: Vector2 = Vector2(circle.x, circle.y)

				return (
					Geometry2D.get_closest_point_to_segment(middle, from, to).distance_to(middle)
					< circle.z + 1.5
				)
		)

		gut.p("rumo %d: %d no caminho" % [turn, blockers.size()])

		if blockers.is_empty():
			return way

	return Vector3.BACK
