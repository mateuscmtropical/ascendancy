extends GutTest
## A porta de luz do salão do trono (KeepPortal): espera a festa do prêmio, abre no lugar, fica
## virada para o herói, e some quando o chefe volta. O que ela faz com quem entra é do KeepHalls.

const SPOT: Vector3 = Vector3(40.0, 3.0, -7.0)
const STEP: float = 0.05

var _portal: KeepPortal
var _hero: Node3D


func before_each() -> void:
	_portal = KeepPortal.new()
	_hero = Node3D.new()
	add_child_autofree(_portal)
	add_child_autofree(_hero)
	_hero.global_position = SPOT + Vector3(6.0, 0.0, 0.0)
	_portal.hero = _hero


func test_it_is_not_there_until_he_falls() -> void:
	assert_false(_portal.visible)
	assert_false(_portal.is_open)


func test_after_a_win_it_waits_for_the_prize_then_draws_its_seal_then_opens() -> void:
	_portal.open(SPOT, true)
	assert_true(_portal.is_standing)
	assert_almost_eq(_portal.global_position, SPOT, Vector3.ONE * 0.001)
	_run(KeepPortal.AFTER_TRIUMPH - 0.2)
	assert_false(_portal._door.visible, "a festa do prêmio é só dela")
	assert_almost_eq(_drawn(), 0.0, 0.001)
	_run(0.2 + KeepPortal.DRAW_SECONDS * 0.5)
	assert_between(_drawn(), 0.3, 0.7, "o selo se desenha")
	assert_false(_portal.is_open)
	_run(KeepPortal.DRAW_SECONDS * 0.5 + KeepPortal.TEAR_SECONDS)
	assert_true(_portal._door.visible, "o risco desceu")
	assert_lt(_portal._veil.scale.x, KeepPortal.GAP.x * 0.2, "e ainda é um risco")
	_run(KeepPortal.WIDEN_SECONDS + 0.1)
	assert_true(_portal.is_open)
	assert_almost_eq(_portal._veil.scale, KeepPortal.GAP, Vector3.ONE * 0.001)


## Quem já o venceu, e volta outro dia, encontra a porta aberta.
func test_with_him_already_beaten_it_stands_open_at_once() -> void:
	_portal.open(SPOT, false)
	assert_true(_portal.is_open)
	assert_true(_portal._door.visible)
	assert_almost_eq(_drawn(), 1.0, 0.001)
	assert_gt(_portal._light.light_energy, 0.0)


func test_it_shuts_when_he_comes_back() -> void:
	_portal.open(SPOT, false)
	_portal.close()
	assert_false(_portal.is_open, "ninguém atravessa enquanto ela fecha")
	_run(KeepPortal.CLOSE_SECONDS + 0.1)
	assert_false(_portal.visible)
	_portal.close()
	_portal.open(SPOT, true)
	assert_true(_portal.visible, "vencido de novo, abre de novo")


func test_it_turns_its_nearest_side_to_the_hero() -> void:
	_portal.open(SPOT, false)
	assert_almost_eq(absf(_facing()), 1.0, 0.01, "de lado seria um fio")
	_hero.global_position = SPOT + Vector3(-1.0, 0.0, 6.0)
	_run(1.6)
	assert_almost_eq(absf(_facing()), 1.0, 0.01)

	var before: float = _portal._door.global_rotation.y

	_hero.global_position = SPOT + Vector3(0.0, 0.0, -0.4)
	_run(0.5)
	assert_almost_eq(_portal._door.global_rotation.y, before, 0.001, "não roda em cima dele")


func test_only_the_hall_in_sight_draws_it() -> void:
	_portal.show_while(false)
	_portal.open(SPOT, false)
	assert_false(_portal.visible)
	_portal.show_while(true)
	assert_true(_portal.visible)


## A travessia pega de KeepHalls.PORTAL_RADIUS: o selo no chão tem de mostrar até onde.
func test_the_seal_covers_where_the_hero_is_taken() -> void:
	assert_gt(KeepPortal.SEAL_METRES, KeepHalls.PORTAL_RADIUS)
	assert_lt(KeepPortal.SEAL_METRES, KeepHalls.PORTAL_RADIUS * 1.6)


func _run(seconds: float) -> void:
	for step in ceili(seconds / STEP):
		if _portal._run != null and _portal._run.is_valid():
			_portal._run.custom_step(STEP)

		_portal._process(STEP)


func _drawn() -> float:
	return (_portal._seal.get_child(0) as MeshInstance3D).get_instance_shader_parameter(&"progress")


func _facing() -> float:
	var way: Vector3 = _hero.global_position - _portal.global_position

	way.y = 0.0

	return _portal._door.global_basis.z.dot(way.normalized())
