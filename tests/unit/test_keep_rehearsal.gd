extends GutTest
## O ensaio da masmorra fechada (KeepRehearsal): o que as lutas dos salões desenham aparece uma vez
## na entrada, no meio da tela de quem entra. Até 01/01 as amostras ficavam debaixo do herói, fora
## da vista da câmera dos salões, e duas nem existiam ali (o véu da assassina e os raios do Aldric):
## a primeira vez de cada um parava a luta por segundos.

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const LEDGER: String = "user://test_keep_rehearsal_progress.cfg"
const INSTANTS: Array[String] = ["KnightDust", "KnightMark", "WarnRing", "StrikeGlint", "DashEcho"]

var _halls: KeepHalls
var _hero: PlayerController
var _usual_ledger: String


func before_all() -> void:
	_usual_ledger = BossLedger.path
	BossLedger.path = LEDGER
	DirAccess.remove_absolute(LEDGER)


func before_each() -> void:
	_hero = PLAYER_SCENE.instantiate()
	add_child(_hero)
	_halls = KeepHalls.raise()
	add_child(_halls)
	_halls.global_position = Vector3(300.0, -400.0, -120.0)
	_halls.doorstep = Vector3(300.0, 0.05, -117.4)
	_halls.take_in(_hero, null)
	_halls.rehearse()
	_halls.let_in()


func after_each() -> void:
	_halls.free()
	_hero.free()


func after_all() -> void:
	DirAccess.remove_absolute(LEDGER)
	BossLedger.path = _usual_ledger


func test_all_of_it_is_in_the_middle_of_the_screen_of_who_comes_in() -> void:
	var stage: Node3D = _halls.get_node(KeepRehearsal.NODE_NAME)
	var eye: Camera3D = get_viewport().get_camera_3d()

	assert_gt(stage.get_child_count(), 10)

	for sample: Node3D in stage.get_children().filter(_is_sample):
		var seen: Vector3 = eye.global_transform.affine_inverse() * sample.global_position
		var size: float = sample.scale.x if not sample.top_level else _width_of(sample)

		assert_true(eye.is_position_in_frustum(sample.global_position), str(sample.name))
		assert_lt(absf(seen.x / seen.z), 0.2, "%s no meio, e não na beira" % sample.name)
		assert_lt(size, 0.02, "%s: e pequeno demais para se ver" % sample.name)


func test_the_looks_that_stopped_the_fights_are_there() -> void:
	var stage: Node3D = _halls.get_node(KeepRehearsal.NODE_NAME)
	var fogs: Array = stage.find_children("*", "ShadowVeil", true, false)

	assert_eq(fogs.size(), 1, "a fumaça do véu")
	assert_true(stage.has_node(^"KnightStormSample"), "os raios do Aldric")
	assert_true(stage.has_node(^"PortalSample"))
	assert_true(stage.has_node(^"PassageSample"))
	assert_true(stage.has_node(^"TriumphSample"))


## Cada classe tem a própria casca, com os próprios materiais: a morte de uma não ensina a das
## outras.
func test_each_class_dies_there_once_by_iron_and_by_fire() -> void:
	var roles: Array[String] = []

	for body: CreatureBody in _bodies():
		var looks: Array = _looks_of(body)

		roles.append((body._model as LivingArmorModel).role)
		assert_true(looks.any(_is_fading), "%s some" % roles.back())
		assert_true(looks.any(_is_coal), "%s queima" % roles.back())

	roles.sort()
	assert_eq(roles, ["archer", "assassin", "mage", "warrior"])


func test_the_assassin_goes_behind_her_veil_there() -> void:
	var assassin: CreatureBody = _bodies().filter(_is_assassin)[0]
	var shells: Array = assassin._model.find_children("*", "MeshInstance3D", true, false)

	assert_true(shells.any(_is_half_seen), "a caminho dele se vê através dela")
	assert_true(shells.any(_is_veiled))


## A câmera atravessa quem fica na frente do herói (SightClearer): na câmara das estrelas, a
## primeira vez de uma classe parou o jogo 11 s numa placa de dois núcleos.
func test_whoever_stands_in_the_way_is_seen_through_there() -> void:
	for body: CreatureBody in _bodies() + [_knight()]:
		var shells: Array = body._model.find_children("*", "MeshInstance3D", true, false)

		assert_true(shells.any(_is_half_seen), body._model_name)


func test_aldric_rages_and_dies_there() -> void:
	assert_true((_knight()._model as KnightModel).is_kindled())
	assert_true(_looks_of(_knight()).any(_is_fading), "some")
	assert_true(_looks_of(_knight()).any(_is_coal), "queima")


## O que os golpes dele deixam, e o corpo de luz do dash do herói: visto uma vez, sai sozinho.
func test_what_lasts_an_instant_is_drawn_once_and_gone() -> void:
	var stage: Node3D = _halls.get_node(KeepRehearsal.NODE_NAME)

	for kind: String in INSTANTS:
		assert_gt(stage.find_children("*", kind, true, false).size(), 0, kind)

	await wait_seconds(1.6)

	for kind: String in INSTANTS:
		assert_eq(stage.find_children("*", kind, false, false).size(), 0, "%s foi embora" % kind)


func _is_sample(shown: Node) -> bool:
	return not shown is DashEcho


func _width_of(shown: Node3D) -> float:
	if shown is CPUParticles3D:
		return (shown as CPUParticles3D).mesh.get_aabb().size.x

	return (shown as MeshInstance3D).mesh.get_aabb().size.x * shown.scale.x


func _bodies() -> Array[CreatureBody]:
	var bodies: Array[CreatureBody] = []

	bodies.assign(
		_halls.get_node(KeepRehearsal.NODE_NAME).get_children().filter(
			func(sample: Node) -> bool: return sample is CreatureBody and not sample is BossBody
		)
	)

	return bodies


func _knight() -> BossBody:
	var stage: Node3D = _halls.get_node(KeepRehearsal.NODE_NAME)

	return stage.find_children("*", "BossBody", false, false)[0]


func _looks_of(body: CreatureBody) -> Array:
	return body._model.find_children("*", "MeshInstance3D", true, false).filter(_has_looks).map(
		func(mesh: MeshInstance3D) -> Material: return mesh.get_surface_override_material(0)
	)


func _has_looks(mesh: MeshInstance3D) -> bool:
	return mesh.get_surface_override_material_count() > 0


func _is_fading(look: Material) -> bool:
	return (
		look is BaseMaterial3D
		and (
			(look as BaseMaterial3D).transparency
			== BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
		)
	)


func _is_coal(look: Material) -> bool:
	return look is ShaderMaterial and (look as ShaderMaterial).shader == CreatureCinder.SHADER


func _is_assassin(body: CreatureBody) -> bool:
	return (body._model as LivingArmorModel).role == ArmorTactics.ASSASSIN


func _is_half_seen(shell: MeshInstance3D) -> bool:
	return shell.transparency > 0.0


func _is_veiled(shell: MeshInstance3D) -> bool:
	return shell.material_override == ShadowVeil._look_of_all()
