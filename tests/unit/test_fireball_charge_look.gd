extends GutTest
## A cara da bola de fogo carregando (features/combat/fireball.gd e fireball_swirl.gd): esquenta do
## amarelo ao vermelho com a carga e suga energia num vórtice de fitas que gira mais depressa e
## acende mais fitas com a carga, e some quando a bola sai da mão.

const BALL_SCENE: PackedScene = preload("res://features/combat/fireball.tscn")
const FRAME_SECONDS: float = 1.0 / 60.0

var _stage: Node3D


func before_each() -> void:
	_stage = Node3D.new()
	add_child_autofree(_stage)


## Pedido do dono: clara e amarela no começo, laranja e vermelha cheia.
func test_the_ball_heats_from_yellow_to_red_as_it_charges() -> void:
	var previous_shift: float = INF
	var previous_green: float = INF

	assert_gt(Fireball.heat_shift_for(0.0), 0.0, "a faísca sobe para o amarelo")
	assert_lt(Fireball.heat_shift_for(1.0), 0.0, "cheia desce para o vermelho")

	for step in 5:
		var ratio: float = step / 4.0
		var shift: float = Fireball.heat_shift_for(ratio)
		var green: float = Fireball.glow_color_for(ratio).g

		assert_lt(shift, previous_shift, "esquenta sempre, em %.2f" % ratio)
		assert_lt(green, previous_green, "a luz avermelha, em %.2f" % ratio)
		previous_shift = shift
		previous_green = green


func test_the_ball_and_its_flames_take_the_heat_of_the_charge() -> void:
	var ball: Fireball = _held_ball()
	var full: float = Fireball.heat_shift_for(1.0)

	ball.set_charge(1.0)

	assert_almost_eq(ball.get_node("Orb").get_instance_shader_parameter(&"heat_shift"), full, 0.001)
	assert_almost_eq(
		ball.get_node("Flames").get_instance_shader_parameter(&"heat_shift"), full, 0.001
	)
	assert_eq(ball.get_node("Glow").light_color, Fireball.glow_color_for(1.0))


## As fitas puxam de mais longe, mais densas e mais depressa com a carga, e a cor delas é a da bola.
func test_the_swirl_grows_thickens_and_speeds_up_with_the_charge() -> void:
	var ball: Fireball = _held_ball()
	var swirl: FireballSwirl = ball.get_node("Swirl")
	var faint_scale: float

	ball.set_charge(0.0)
	faint_scale = swirl.scale.x
	ball.set_charge(1.0)

	assert_true(swirl.is_visible_in_tree(), "na mão o vórtice aparece")
	assert_gt(swirl.scale.x, faint_scale, "abre com a bola")
	assert_gt(swirl.scale.x, Fireball.ball_radius_for(1.0) * 2.0, "puxa de bem longe da bola")
	assert_gt(FireballSwirl.flow_speed_for(1.0), FireballSwirl.flow_speed_for(0.0) * 2.0)
	assert_gt(FireballSwirl.spin_speed_for(1.0), FireballSwirl.spin_speed_for(0.0) * 2.0)
	assert_eq(swirl.get_instance_shader_parameter(&"charge"), 1.0)
	assert_almost_eq(
		swirl.get_instance_shader_parameter(&"heat_shift"), Fireball.heat_shift_for(1.0), 0.001
	)


## A fase soma a velocidade de cada quadro: a carga subindo não faz a fita saltar (com TIME vezes a
## velocidade, pularia a diferença de velocidade vezes o tempo desde o começo do jogo).
func test_the_swirl_flows_on_without_jumping_when_the_charge_changes() -> void:
	var ball: Fireball = _held_ball()
	var swirl: FireballSwirl = ball.get_node("Swirl")
	var before: float
	var after: float
	var step: float

	swirl.set_process(false)
	ball.set_charge(0.0)
	swirl._process(FRAME_SECONDS)
	before = swirl.get_instance_shader_parameter(&"flow_phase")
	ball.set_charge(1.0)
	swirl._process(FRAME_SECONDS)
	after = swirl.get_instance_shader_parameter(&"flow_phase")
	step = fposmod(after - before, 1.0)

	assert_almost_eq(step, FireballSwirl.flow_speed_for(1.0) * FRAME_SECONDS, 0.0001)


## Arremessada ou estourada sem voar (o raio da tempestade), o vórtice some e para de girar.
func test_the_swirl_stops_when_the_ball_leaves_the_hand() -> void:
	var thrown: Fireball = _held_ball()
	var burst: Fireball = _held_ball()

	thrown.launch(Vector3.FORWARD, FireballSpell.MAX_ENERGY, null)
	await wait_physics_frames(2)
	burst.explode(burst.global_position, Vector3.UP, null)

	for ball in [thrown, burst]:
		var swirl: FireballSwirl = ball.get_node("Swirl")

		assert_false(swirl.visible, "o vórtice some")
		assert_false(swirl.is_processing(), "e não manda mais fase à placa")


## Todas as bolas dividem a mesma malha de fitas (um desenho, feita uma vez).
func test_every_ball_shares_one_swirl_mesh() -> void:
	var first: FireballSwirl = _held_ball().get_node("Swirl")
	var second: FireballSwirl = _held_ball().get_node("Swirl")

	assert_same(first.mesh, second.mesh)
	assert_eq(
		first.mesh.get_surface_count() if first.mesh else 0, 1, "uma superfície só, um desenho"
	)


func _held_ball() -> Fireball:
	var ball: Fireball = BALL_SCENE.instantiate()

	_stage.add_child(ball)
	ball.global_position = Vector3(0.0, 1.5, 0.0)

	return ball


func test_every_charge_tint_matches_the_light_particles_and_active_rings() -> void:
	var ball: Fireball = _held_ball()
	ball.show_level(5)
	for charge: float in [0.0, 0.3, 0.75, 1.0, 1.1, 1.35, 1.6]:
		ball.set_charge(charge)
		var color: Color = Fireball.glow_color_for(charge)
		assert_eq(ball._glow.light_color, color)
		for part: GeometryInstance3D in [ball._orb, ball._flames, ball._swirl, ball._sphere]:
			assert_eq(part.get_instance_shader_parameter(&"blue_heat"), Fireball.blue_heat_for(charge))
		for ring: MeshInstance3D in ball._rings._rings:
			if ring.visible:
				assert_eq(ring.get_instance_shader_parameter(&"ring_color"), color)

