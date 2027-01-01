extends GutTest
## Os salões da masmorra fechada erguidos com o jogo na tela (KeepOpening): um passo por quadro,
## atrás do nome do lugar ou da tela de carregamento da demo. Até 01/01 tudo saía num quadro só, com
## a tela preta: 23 s numa placa de dois núcleos que já conhecia tudo, minutos na primeira vez.

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const LEDGER: String = "user://test_keep_opening_progress.cfg"
const DOOR_AT: Vector3 = Vector3(40.0, 10.0, -30.0)
const LIMIT: float = 60.0
## Quantas vezes a linha anda, no mínimo: uma por arquivo, casca, cômodo e parte do ensaio.
const LEAST_STEPS: int = 35

var _door: KeepDoor
var _hero: PlayerController
var _usual_ledger: String
var _told: Array[float] = []
## A penumbra dos salões em cada passo da obra.
var _gloom: Array[float] = []


func before_all() -> void:
	# As peças já lidas: textura criada com a thread de desenho rodando às vezes sai nula sem tela.
	DungeonKit.of_all(KeepHalls.KITS)
	_usual_ledger = BossLedger.path
	BossLedger.path = LEDGER
	DirAccess.remove_absolute(LEDGER)


func before_each() -> void:
	_told = []
	_gloom = []
	_hero = PLAYER_SCENE.instantiate()
	add_child(_hero)
	_hero.make_camera_current()
	_hero.set_physics_process(false)
	_door = KeepDoor.make()
	_door.position = DOOR_AT
	_door.hero = _hero
	_door.day_night = DayNightCycle.new()
	add_child(_door)


func after_each() -> void:
	_door.day_night.free()
	_door.free()
	_hero.free()


func after_all() -> void:
	DirAccess.remove_absolute(LEDGER)
	BossLedger.path = _usual_ledger


func test_the_demo_has_them_ready_before_anyone_comes_in() -> void:
	var before := Node.get_orphan_node_ids()
	var here: Vector3 = _hero.global_position
	var eye: Camera3D = get_viewport().get_camera_3d()

	await _door.make_ready(_listen)
	await wait_process_frames(2)
	assert_not_null(_door.halls)
	assert_eq(_hero.global_position, here, "o herói fica onde estava")
	assert_eq(get_viewport().get_camera_3d(), eye, "e a câmera volta para ele")
	assert_eq(_door.halls.here(), "")
	assert_eq(_door.halls.rooms.values().filter(_is_shown), [], "nada se desenha lá embaixo")
	assert_true(_door.halls.has_node(KeepRehearsal.NODE_NAME), "e as lutas já foram ensaiadas")
	assert_false(_door.halls.has_node(^"Opening"), "a obra saiu")

	_door.enter()
	assert_true(await wait_for_signal(_door.entered, 3.0), "sem espera")
	assert_false(_door.titles.is_waiting())
	assert_true(_is_shown(_door.halls.rooms[KeepHalls.FIRE_ROOM]))
	var orphan_sounds := 0
	for id in Node.get_orphan_node_ids():
		if id not in before and instance_from_id(id) is AudioStreamPlayer3D:
			orphan_sounds += 1
	assert_eq(orphan_sounds, 0, "sons órfãos no ensaio")
	Screenless.forgive(get_errors())


## Um quadro entre um passo e outro, ou a linha da espera não anda.
func test_the_line_moves_step_by_step_and_only_forward() -> void:
	var forward: Array[float]
	var began: int = Engine.get_process_frames()

	await _door.make_ready(_listen)
	forward = _told.duplicate()
	forward.sort()
	assert_gt(_told.size(), LEAST_STEPS)
	assert_gt(Engine.get_process_frames() - began, _told.size(), "a tela respira")
	assert_eq(_told, forward)
	assert_almost_eq(_told.back(), 1.0, 0.001)
	Screenless.forgive(get_errors())


## Cada cômodo tira o próprio reflexo uma vez só, na primeira vez que alguém o vê: com o sol de fora
## aceso, ele ficaria nos metais e no piso para sempre.
func test_every_hall_is_first_seen_in_its_own_gloom() -> void:
	await _door.make_ready(_listen)
	assert_gt(_gloom.size(), HallsPlan.ROOMS.size())
	assert_almost_eq(_gloom.min(), 1.0, 0.001)
	Screenless.forgive(get_errors())


func test_the_eye_of_the_works_stands_inside_every_hall() -> void:
	for title in HallsPlan.ROOMS:
		for way: float in [1.0, -1.0]:
			var ends: Array = KeepOpening.ends_of(title, way)

			assert_eq(HallsPlan.room_at(ends[0]), title)
			assert_gt((ends[0] as Vector3).distance_to(ends[1]), 4.0, title)


func test_raised_little_by_little_they_are_the_same_halls() -> void:
	var at_once: KeepHalls = KeepHalls.raise()

	at_once.position = Vector3.DOWN * 900.0
	add_child_autofree(at_once)
	await _door.make_ready()

	for title in HallsPlan.ROOMS:
		assert_eq(
			_kinds_in(_door.halls.rooms[title]),
			_kinds_in(at_once.rooms[title]),
			"o que há em %s" % title
		)

	assert_eq(_door.halls.gates.keys(), at_once.gates.keys())
	assert_eq(_door.halls.chests.size(), at_once.chests.size())
	assert_eq(_door.halls.gloom.box, at_once.gloom.box)
	Screenless.forgive(get_errors())


## No escuro o herói já está lá embaixo, parado: lá em cima um lobo o mataria sem ele ver.
func test_who_comes_in_first_waits_out_of_the_world() -> void:
	var feet: Vector3 = _door.global_position + Vector3.DOWN * KeepDoor.DEPTH

	_hero.set_physics_process(true)
	_hero.is_input_enabled = true
	_door.enter()
	await wait_until(_door.titles.is_waiting, 3.0)
	await wait_physics_frames(4)
	assert_true(_door.titles.is_waiting())
	assert_eq(_door.titles.darkness(), 1.0)
	assert_eq(_door.titles.words(), KeepHalls.TITLE)
	assert_null(_door.halls, "ainda não há salões")
	assert_false(_hero.is_input_enabled)
	assert_almost_eq(_hero.global_position, feet + HallsDressing.ENTRY, Vector3.ONE * 0.01)

	# Sair do jogo aqui também salva. Na volta os salões ainda não vão existir.
	var keeper := HeroKeeper.new(_hero, _door.day_night)
	add_child_autofree(keeper)
	var outside := _door.to_global(_door._doorstep).snappedf(0.01)
	assert_eq(keeper._sections()[HeroLedger.HERO]["place"], outside)
	assert_true(await wait_for_signal(_door.entered, LIMIT))
	assert_eq(keeper._sections()[HeroLedger.HERO]["place"], outside)
	assert_eq(_door.halls.here(), KeepHalls.FIRE_ROOM)
	assert_true(_is_shown(_door.halls.rooms[KeepHalls.FIRE_ROOM]), "o cômodo em que ele está")
	assert_true(_hero.is_physics_processing())
	assert_true(_hero.is_input_enabled)
	await wait_until(func() -> bool: return _door.titles.darkness() == 0.0, 3.0)
	assert_eq(_door.titles.darkness(), 0.0)
	assert_eq(_door.titles.words(), KeepHalls.TITLE, "o nome fica mais um pouco")
	Screenless.forgive(get_errors())


func _listen(share: float) -> void:
	var halls: KeepHalls = _door.find_children("KeepHalls", "", false, false)[0]

	_told.append(share)

	if not halls.rooms.is_empty():
		_gloom.append(halls.gloom.amount)


func _is_shown(room: Node3D) -> bool:
	return room.visible


## Quantos nós de cada tipo há debaixo de room.
func _kinds_in(room: Node) -> Dictionary[String, int]:
	var kinds: Dictionary[String, int] = {}

	for node in room.find_children("*", "", true, false):
		kinds[node.get_class()] = kinds.get(node.get_class(), 0) + 1

	kinds.sort()

	return kinds


func test_a_saved_visit_keeps_the_fallen_until_the_hero_dies() -> void:
	var combat: PlayerCombat = _hero.get_node(^"PlayerCombat")
	var keeper := HeroKeeper.new(_hero, _door.day_night)
	add_child_autofree(keeper)
	combat.set_level(451)
	var home := combat.home
	var outside := _door.to_global(_door._doorstep).snappedf(0.01)
	_door._go_in()
	var band: HallGuards = _door.halls.guards["Hall of oaths"]
	await wait_process_frames(8)
	assert_eq(band.left(), 6)
	var first := band.band()[0]
	first.vitals.take_damage(first.vitals.maximum(Vitals.Pool.HEALTH))
	var saved := keeper._sections()
	assert_eq(saved[HeroLedger.HERO]["place"], outside)
	_door._go_out()
	assert_eq(combat.waking_place(), home)
	combat.keep_fallen.clear()
	combat.set_level(1)
	HeroLedger.write(HeroLedger.text_of(saved), HeroLedger.file_path())
	var place := keeper.open(HeroLedger.read())
	keeper._is_open = false
	DirAccess.remove_absolute(HeroLedger.file_path())
	assert_eq(place, outside)
	assert_eq(combat.level, 451)
	assert_eq(combat.keep_fallen.size(), 1)
	_door.halls._reset_on_entry = true
	_door._go_in()
	assert_eq(band.left(), 5)
	combat.vitals.take_damage(combat.vitals.maximum(Vitals.Pool.HEALTH))
	var fallen: Dictionary = keeper._sections()[HeroLedger.HERO]
	assert_eq(fallen["place"], outside)
	assert_eq(fallen["keep_fallen"], {})
	await wait_until(func() -> bool: return not PlayerCombat.is_fallen(_hero), 7.0)
	assert_almost_eq(_hero.global_position, outside, Vector3.ONE * 0.01)
	assert_eq(combat.home, home)
	_door._go_in()
	assert_eq(band.left(), 6)
	_door._go_out()
	Screenless.forgive(get_errors())
