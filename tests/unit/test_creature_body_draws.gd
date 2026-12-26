extends GutTest
## O corpo do bicho só pede cor, contorno branco e barra ao servidor de desenho quando eles mudam:
## parado e inteiro, nenhum pedido por quadro; apanhando, um punhado. A cor da barra segue a vida
## (verde, amarela, vermelha nos últimos 20%) e o alvo travado mantém a barra à mostra.

const STEPS_PER_SECOND: int = 60
const WALK_SPEED: float = 1.0


func test_a_quiet_creature_body_sends_nothing_to_the_renderer_each_frame() -> void:
	var body: CreatureBody = _body()

	_follow(body, 10.0, 1.0)

	assert_eq(body._draw_requests, 0)


func test_a_struck_creature_body_flashes_and_fills_its_bar_once() -> void:
	var body: CreatureBody = _body()

	body.show_hit()
	_follow(body, 3.0, 0.5)
	await wait_seconds(CreatureBody.TUNING.flash_seconds + 0.1)

	assert_eq(body._draw_requests, 3, "branco liga, barra enche, branco desliga")


func test_the_bar_goes_from_green_to_yellow_to_red_at_a_fifth() -> void:
	var full: Color = CreatureBody.health_color(1.0)
	var half: Color = CreatureBody.health_color(0.4)
	var low: Color = CreatureBody.health_color(0.2)

	assert_gt(full.g, full.r * 1.5, "verde cheia")
	assert_gt(half.r, 0.7, "amarelando")
	assert_gt(half.g, 0.6, "amarelando")
	assert_gt(low.r, low.g * 3.0, "vermelha com 20%")
	assert_gt(CreatureBody.health_color(0.21).g, 0.6, "ainda amarela acima de 20%")


func test_a_marked_creature_keeps_its_bar_until_unmarked() -> void:
	var body: CreatureBody = _body()

	body.mark(true)
	_follow(body, CreatureBody.BAR_SECONDS + 1.0, 1.0)

	assert_true(body.is_bar_shown(), "travado, a barra não some")

	body.mark(false)
	_follow(body, 0.1, 1.0)

	assert_false(body.is_bar_shown(), "solto, volta a sumir")


func _body() -> CreatureBody:
	var body: CreatureBody = CreatureBody.new()

	body.build(Creature.Species.WOLF, false)
	add_child_autofree(body)

	return body


func _follow(body: CreatureBody, seconds: float, health_share: float) -> void:
	for tick in ceili(seconds * STEPS_PER_SECOND):
		body.follow(1.0 / STEPS_PER_SECOND, health_share, 0.0, WALK_SPEED)
