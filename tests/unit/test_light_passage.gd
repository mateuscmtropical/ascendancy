extends GutTest
## A magia que leva o herói da porta de luz ao degrau do portão (LightPassage): ela o toma, desfaz e
## refaz o corpo dele, e o devolve inteiro, de pé e no comando. Sem ela "parece que ele só deu
## spawn" (o dono, 01/01).

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const DOOR: Vector3 = Vector3(0.0, 0.0, -3.0)
const STEP: Vector3 = Vector3(20.0, 0.0, 0.0)
const NEAR: Vector3 = Vector3.ONE * 0.15

var _hero: PlayerController
var _model: CharacterModel
var _portal: KeepPortal
var _passage: LightPassage


func before_each() -> void:
	var floor_body: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()

	box.size = Vector3(60.0, 1.0, 20.0)
	shape.shape = box
	shape.position.y = -0.5
	floor_body.add_child(shape)
	add_child_autofree(floor_body)
	_hero = PLAYER_SCENE.instantiate()
	add_child_autofree(_hero)
	_model = (_hero.get_node(^"PlayerCombat") as PlayerCombat).model
	_portal = KeepPortal.new()
	add_child_autofree(_portal)
	_portal.hero = _hero
	_portal.open(DOOR, false)
	_passage = LightPassage.new()
	add_child_autofree(_passage)
	_hero.global_position = DOOR + Vector3(0.0, 0.05, 1.4)
	await wait_physics_frames(3)


func test_the_door_takes_him_and_drinks_him() -> void:
	_passage.depart(_hero, _portal)
	assert_true(_passage.is_running())
	assert_false(_hero.is_input_enabled, "quem joga não o segura mais")
	assert_gt(_lit_parts(), 0, "a luz vai por cima do que ele veste")
	assert_true(_model.skeleton().visible)
	await _run_for(LightPassage.COVER_SECONDS + 0.1)
	assert_false(_model.skeleton().visible, "agora ele é só fios")
	assert_true(_threads().visible)
	await _run_for(LightPassage.DRINK_SECONDS * 0.4)
	assert_gt(_portal._flare, 0.2, "e o clarão dela é quando ele chega ao fundo")
	await _run_for(LightPassage.DRINK_SECONDS * 0.6 + 0.1)
	assert_false(_threads().visible, "a porta bebeu tudo")
	assert_eq(_passage.step, LightPassage.Step.AWAY)
	assert_lt(_hero.global_position.distance_to(DOOR), 0.7, "ele entrou nela")


func test_he_is_made_again_at_the_gate_and_falls_on_his_feet() -> void:
	_passage.depart(_hero, _portal)
	await _run_for(LightPassage.COVER_SECONDS + LightPassage.DRINK_SECONDS + 0.1)
	_passage.arrive(STEP)
	assert_false(_model.skeleton().visible, "ele não aparece de uma vez")
	assert_true(_passage._seal.visible)
	assert_almost_eq(_hero.global_position, STEP + Vector3.UP * LightPassage.HOVER, NEAR)
	await _run_for(LightPassage.THREADS_AFTER + LightPassage.THREADS_SECONDS * 0.4)
	assert_true(_threads().visible, "os fios descem primeiro")
	assert_false(_model.skeleton().visible)
	await _run_for(LightPassage.THREADS_SECONDS * 0.6 + 0.08)
	assert_true(_model.skeleton().visible)
	assert_gt(_lit_parts(), 0, "ainda todo luz")
	await _run_for(LightPassage.HANG_SECONDS + 1.0 + LightPassage.FADE_SECONDS + 0.5)
	assert_false(_passage.is_running())
	assert_almost_eq(_hero.global_position, STEP, NEAR)
	assert_true(_hero.is_input_enabled)
	assert_true(_hero.is_physics_processing())
	assert_eq(_lit_parts(), 0, "a luz se apagou dele")
	assert_false(_passage._seal.visible)
	assert_false(_passage._pillar.visible)


## O portão do castelo está virado, e a folha do facho se vira para a câmera pelos eixos do mundo:
## com o giro dele o facho ficava de perfil e ninguém o via.
func test_a_turned_gate_does_not_turn_the_light_from_the_sky() -> void:
	var gate: Node3D = Node3D.new()
	var passage: LightPassage = LightPassage.new()

	gate.transform = Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(5.0, 1.0, 2.0))
	add_child_autofree(gate)
	gate.add_child(passage)
	assert_almost_eq(passage.global_basis.x, Vector3.RIGHT, Vector3.ONE * 0.001)
	assert_almost_eq(passage._pillar.global_basis.y, Vector3.UP, Vector3.ONE * 0.001)


## Entrar na porta no meio de uma esquiva: o resto dela não sai do outro lado.
func test_a_dash_into_the_door_ends_there() -> void:
	var dodge: PlayerDodge = _hero.get_node(^"PlayerDodge")

	dodge.start(Vector3.FORWARD)
	await wait_physics_frames(3)
	assert_true(dodge.is_rolling())
	_passage.depart(_hero, _portal)
	assert_false(dodge.is_rolling())
	assert_false(_hero.is_physics_processing(), "a magia o segura")


## O mundo pode sair de cena no meio dela (voltar ao menu): o herói não fica invisível nem preso.
func test_it_gives_him_back_if_it_goes_away_in_the_middle() -> void:
	_passage.depart(_hero, _portal)
	await _run_for(LightPassage.COVER_SECONDS + 0.1)
	remove_child(_passage)
	assert_true(_model.skeleton().visible)
	assert_true(_hero.is_input_enabled)
	assert_true(_hero.is_physics_processing())
	assert_eq(_lit_parts(), 0)
	_passage.free()


## Em passos da física, que é o relógio dela: uma máquina lenta atrasa o resto.
func _run_for(seconds: float) -> void:
	await wait_physics_frames(ceili(seconds * Engine.physics_ticks_per_second))


func _threads() -> LightThreads:
	return _passage._body._threads


func _lit_parts() -> int:
	var parts: Array[Node] = _model.find_children("*", "MeshInstance3D", true, false)

	return (
		parts
		. filter(
			func(part: MeshInstance3D) -> bool: return part.material_overlay == _passage._body._skin
		)
		. size()
	)
