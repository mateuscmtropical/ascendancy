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
	var aim: Vector3 = _spawn + Vector3.BACK * AIM_DISTANCE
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
