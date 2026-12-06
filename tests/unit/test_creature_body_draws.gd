extends GutTest
## O corpo do bicho só pede cor, contorno branco e barra ao servidor de desenho quando eles mudam:
## parado e inteiro, nenhum pedido por quadro; apanhando, um punhado.

const STEPS_PER_SECOND: int = 60
const WALK_SPEED: float = 1.0


func test_a_quiet_creature_body_sends_nothing_to_the_renderer_each_frame() -> void:
	var body: CreatureBody = _body()

	_follow(body, 10.0, 1.0)

	assert_eq(body.draw_requests(), 0)


func test_a_struck_creature_body_flashes_and_fills_its_bar_once() -> void:
	var body: CreatureBody = _body()

	body.show_hit()
	_follow(body, 3.0, 0.5)

	assert_eq(body.draw_requests(), 3, "branco liga, barra enche, branco desliga")


func _body() -> CreatureBody:
	var body: CreatureBody = CreatureBody.new()

	body.build(Creature.Species.WOLF, false)
	add_child_autofree(body)

	return body


func _follow(body: CreatureBody, seconds: float, health_share: float) -> void:
	for tick in ceili(seconds * STEPS_PER_SECOND):
		body.follow(1.0 / STEPS_PER_SECOND, health_share, 0.0, WALK_SPEED)
