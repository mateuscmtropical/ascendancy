extends GutTest
## Os dois pisos da galeria da masmorra fechada (item 40 do dono, 01/01: "as armaduras arqueiros não
## atacam se ficar aqui, e não conseguem descer pra ficar no range"). De nenhum canto do salão as
## arqueiras do patamar deixam de ameaçar o herói: atiram de cima enquanto o alcançam e, se não,
## descem pela escada até ele. E quem luta de perto sobe por ela atrás dele.

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const LEDGER: String = "user://test_gallery_archers_progress.cfg"
const GATE: Vector3 = Vector3(-3898.0, 29.6, 4315.5)
const ROOM: String = "Long gallery"
const STEP: float = 1.0 / 60.0
const HEALTH: Vitals.Pool = Vitals.Pool.HEALTH
## Onde o herói fica parado, em (x, z): os cantos do fundo, a porta por onde ele entra, o meio e
## os dois lados da escada.
const CORNERS: Array[Vector2] = [
	Vector2(82.2, 70.2),
	Vector2(92.0, 70.4),
	Vector2(101.8, 70.2),
	Vector2(82.4, 52.0),
	Vector2(101.6, 50.0),
	Vector2(92.0, 42.0),
	Vector2(82.4, 24.0),
	Vector2(101.6, 24.0),
]
## Quanto a primeira seta pode demorar, com elas já acordadas: da porta ao patamar são 57 m, com a
## ave do museu no meio do caminho.
const FIRST_HURT: float = 25.0
## Onde o piso do patamar acaba, e os lados da escada.
const EDGE: float = 20.0
const STAIR: Vector2 = Vector2(88.0, 96.0)
const SIZE: float = 0.3

var _halls: KeepHalls
var _hero: PlayerController
var _combat: PlayerCombat
var _usual_ledger: String


func before_all() -> void:
	_usual_ledger = BossLedger.path
	BossLedger.path = LEDGER
	DirAccess.remove_absolute(LEDGER)
	_hero = PLAYER_SCENE.instantiate()
	add_child(_hero)
	_hero.set_physics_process(false)
	_combat = _hero.get_node(^"PlayerCombat")
	_halls = KeepHalls.raise()
	add_child(_halls)
	_halls.global_position = GATE + Vector3.DOWN * KeepDoor.DEPTH
	_halls.doorstep = GATE
	_halls.take_in(_hero, null)
	await wait_physics_frames(2)


func after_all() -> void:
	_halls.free()
	_hero.free()
	DirAccess.remove_absolute(LEDGER)
	BossLedger.path = _usual_ledger


func after_each() -> void:
	_halls.guards[ROOM].dismiss()


func test_nowhere_in_the_gallery_is_he_out_of_their_reach() -> void:
	for corner in CORNERS:
		var archers: Array = await _raise(ArmorTactics.ARCHER)
		var seconds: float = 0.0
		var hurt: float = 0.0

		_stand(corner)
		_combat.vitals.refill()

		while hurt <= 0.0 and seconds < FIRST_HURT:
			await get_tree().physics_frame
			archers.map(_keep_looking)
			hurt = _combat.vitals.maximum(HEALTH) - _combat.vitals.value(HEALTH)
			seconds += STEP

		assert_gt(hurt, 0.0, "the hero at %s" % corner)


## Enquanto o veem e alcançam, elas não entregam o patamar.
func test_they_hold_the_landing_while_he_is_in_their_sight() -> void:
	var archers: Array = await _raise(ArmorTactics.ARCHER)

	_stand(Vector2(92.0, 44.0))

	for _tick in 60 * 8:
		await get_tree().physics_frame
		_combat.vitals.refill()

	for archer: Creature in archers:
		assert_lt(_on_plan(archer).y, EDGE)


## Escondido delas, não: descem atrás dele, e sempre pela escada.
func test_they_come_down_the_stair_for_a_hero_they_lost() -> void:
	var archers: Array = await _raise(ArmorTactics.ARCHER)
	var lowest: float = 0.0
	var strayed: Array = []

	_stand(Vector2(92.0, 44.0))
	_hide_him()

	for _tick in 60 * 10:
		await get_tree().physics_frame
		_combat.vitals.refill()
		archers.map(_keep_looking)
		strayed.append_array(archers.filter(_is_off_the_way))
		lowest = minf(lowest, archers.map(_height_of).min())

	assert_lt(lowest, -2.5, "one of them is down there")
	assert_eq(strayed, [])
	_show_him()


func test_the_blades_climb_the_stair_to_a_hero_on_the_landing() -> void:
	for role: String in [ArmorTactics.WARRIOR, ArmorTactics.ASSASSIN]:
		var blade: Creature = (await _raise(role))[0]
		var seconds: float = 0.0
		var hurt: float = 0.0
		var strayed: int = 0

		_stand(Vector2(83.0, 11.0))
		_combat.vitals.refill()

		while hurt <= 0.0 and seconds < FIRST_HURT:
			await get_tree().physics_frame
			_keep_looking(blade)
			strayed += int(_is_off_the_way(blade))
			hurt = _combat.vitals.maximum(HEALTH) - _combat.vitals.value(HEALTH)
			seconds += STEP

		assert_gt(hurt, 0.0, role)
		assert_eq(strayed, 0, role)
		_halls.guards[ROOM].dismiss()


## De qualquer ponto de um piso a qualquer ponto do outro, só pela escada.
func test_the_way_between_the_floors_is_the_stair() -> void:
	var random: RandomNumberGenerator = RandomNumberGenerator.new()

	random.seed = 11

	for _try in 200:
		var above: Vector2 = Vector2(random.randf_range(81.0, 103.0), random.randf_range(9.0, 19.0))
		var below: Vector2 = Vector2(
			random.randf_range(81.0, 103.0), random.randf_range(27.0, 71.0)
		)

		assert_true(_walks(above, below), "%s down to %s" % [above, below])
		assert_true(_walks(below, above), "%s up to %s" % [below, above])

	assert_eq(HallsGround.step_toward(Vector2(82.0, 30.0), Vector2(102.0, 60.0)).x, 102.0)


func _walks(from: Vector2, to: Vector2) -> bool:
	var here: Vector2 = from
	var steps: int = 0

	while here.distance_to(to) > 0.3 and steps < 600:
		var next: Vector2 = here.move_toward(HallsGround.step_toward(here, to), 0.25)

		if (here.y < EDGE) != (next.y < EDGE) and absf(next.x - 92.0) > 3.4:
			return false

		here = next
		steps += 1

	return steps < 600


func _raise(role: String) -> Array:
	var band: HallGuards = _halls.guards[ROOM]

	band.dismiss()

	for listed: Array in HallsDressing.guards_of(ROOM):
		if listed[1] == role:
			band._raise_one(listed)

	await wait_physics_frames(2)
	band.band().map(_wake)

	return band.band().duplicate()


func _wake(armor: Creature) -> void:
	armor.seed_random(5)
	armor.alert()


## O que se mede é se o alcançam, não se desistem dele.
func _keep_looking(armor: Creature) -> void:
	armor.tactics._lost_share = 0.0


func _stand(at: Vector2) -> void:
	_hero.global_position = _halls.to_global(
		Vector3(at.x, HallsGround.height_at(at.x, at.y) + 0.05, at.y)
	)


## Uma parede entre o herói e o patamar.
func _hide_him() -> void:
	var wall: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()

	box.size = Vector3(6.0, 6.0, SIZE)
	shape.shape = box
	wall.name = "Screen"
	wall.collision_layer = Destruction.WORLD_LAYER
	wall.add_child(shape)
	_halls.add_child(wall)
	wall.global_position = _hero.global_position + Vector3(0.0, 2.0, -2.0)


func _show_him() -> void:
	_halls.get_node(^"Screen").free()


func _on_plan(armor: Creature) -> Vector2:
	var at: Vector3 = _halls.to_local(armor.global_position)

	return Vector2(at.x, at.z)


func _height_of(armor: Creature) -> float:
	return _halls.to_local(armor.global_position).y


## Entre os dois pisos, fora da escada.
func _is_off_the_way(armor: Creature) -> bool:
	var at: Vector2 = _on_plan(armor)

	return absf(at.y - EDGE) < SIZE and (at.x < STAIR.x - SIZE or at.x > STAIR.y + SIZE)


## Sem zerar o relógio de perda da presa. Depois de descer elas têm de voltar à posição original.
func test_archers_come_down_then_go_home_by_the_stair_without_help() -> void:
	# O tranco do teste anterior pode devolver a física ao herói e fazê-lo cair.
	await wait_until(func() -> bool: return not _combat.stagger.is_staggered(), 2.0)
	_hero.set_physics_process(false)
	_hero.global_position = GATE
	_combat.vitals.refill()
	var archers: Array = await _raise(ArmorTactics.ARCHER)
	var homes: Array = archers.map(func(a: Creature) -> Vector3: return a.home)
	var lowest := 0.0
	_stand(Vector2(92.0, 44.0))
	_hide_him()
	for tick in 60 * 5:
		await get_tree().physics_frame
		lowest = minf(lowest, archers.map(_height_of).min())
	_show_him()
	assert_lt(lowest, -2.5)
	# Ainda na galeria (sair suspenderia a sala), alto demais para ser visto.
	_hero.global_position.y += 10.0
	await wait_physics_frames(60 * 10)
	assert_false(ArmorTactics.sees(archers[0]))
	for index in archers.size():
		var archer: Creature = archers[index]
		assert_eq(archer.mood(), Creature.Mood.WANDER)
		assert_almost_eq(archer.global_position, homes[index], Vector3.ONE * 0.15)


## A 5,8 km da origem, virar de costas para a escada não pode prender o passo na
## velocidade de quem ainda está virando, nem na subida nem na descida.
func test_a_free_first_step_turns_both_roles_toward_the_stair() -> void:
	for role: String in [ArmorTactics.WARRIOR, ArmorTactics.ARCHER]:
		var guard: Creature = (await _raise(role))[0]
		var climbing := role == ArmorTactics.WARRIOR
		var start := Vector2(92.0, 31.0 if climbing else 13.0)
		var way := Vector3.FORWARD if climbing else Vector3.BACK
		guard.global_position = _halls.to_global(
			Vector3(start.x, HallsGround.height_at(start.x, start.y), start.y)
		)
		guard.rotation.y = 0.0 if climbing else PI
		guard.drive.velocity = Vector3.ZERO
		var stood := guard.global_position
		for tick in 60:
			guard._move_along(way, 3.8, STEP)
		assert_gt(guard.global_basis.z.dot(way), 0.95, role)
		assert_gt((guard.global_position - stood).dot(way), 2.0, role)
