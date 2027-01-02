extends GutTest
## O pátio diante do portão do castelo das armaduras vivas (KeepYard, itens 31 e 32 do dono): as que
## caíram, deitadas de verdade no chão e no capim amassado, e entre elas as quatro enferrujadas, as
## mais fracas da masmorra, que esperam quietas até o herói chegar perto.

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const BOSS: StringName = &"boss_2"
const HEAD: String = "Head"
## De mais alto que isto (m) a cabeça de quem caiu não está no chão; a de joelhos fica mais alta.
const LYING_HEAD: float = 0.75
const KNEELING_HEAD: float = 1.45
## Folga (m) entre o piso do pátio e o chão do mundo.
const LEVEL: float = 0.12
const SIDES: int = 8
## Até onde os pés dela vão (m) enquanto se levanta, e em quanto tempo (s) ela já tem de ir.
const STILL: float = 0.25
const UP_BY: float = 5.0

var _castle: SealedKeep
var _hero: PlayerController
var _rings: CreatureRings
var _terrain: WildsTerrain
var _place: WildsPlace


func before_all() -> void:
	_terrain = WildsTerrain.new(Wilds.DEFAULT_SEED, 0, null)

	var places: Array[WildsPlace] = _terrain.clearing.pads.places

	_place = places[places.find_custom(func(one: WildsPlace) -> bool: return one.boss_id == BOSS)]
	_castle = Dungeon.make(_place) as SealedKeep
	add_child(_castle)
	_hero = PLAYER_SCENE.instantiate()
	add_child(_hero)
	_hero.set_physics_process(false)


func after_all() -> void:
	_castle.free()
	_hero.free()


func before_each() -> void:
	_hero.global_position = _before_gate(KeepVisit.ARRIVAL)
	_rings = CreatureRings.new()
	_rings.prey = _hero
	_rings.use_sites([_rings._site_of_pen(_castle.yard.pen)])
	add_child_autofree(_rings)
	_rings._check_sites()

	while not _rings._awake.is_empty() and _rings._awake[0].unborn > 0:
		_rings._hatch_next()

	_rings.set_process(false)
	await wait_physics_frames(3)


func test_the_four_weakest_of_the_dungeon_stand_before_the_gate() -> void:
	var guards: Array[Creature] = _guards()

	assert_eq(guards.size(), KeepYard.GUARDS.size())

	for guard in guards:
		var spot: Vector3 = _castle.yard.to_local(guard.global_position)

		assert_eq(guard.tactics.rank.grade, ArmorRank.Grade.RUSTED)
		assert_eq(guard.tactics.role, ArmorTactics.WARRIOR)
		assert_true(KeepYard.GROUND.has_point(Vector2(spot.x, spot.z)), str(spot))
		assert_almost_eq(spot.y, 0.0, 0.02, "on the ground")
		assert_true(guard.pen.has_point(Vector2(guard.global_position.x, guard.global_position.z)))
		assert_gt(guard.global_basis.z.dot(_castle.yard.global_basis.z), -1.0)


## Quem nasce na demo, a 34 m, os vê parados; de perto, só os que olham para ele acordam.
func test_they_wait_until_the_hero_is_near_and_never_hear_the_halls_below() -> void:
	await wait_physics_frames(20)
	assert_eq(_awake().size(), 0, "from where the demo begins")

	_hero.global_position = _before_gate(4.0) + Vector3.DOWN * KeepDoor.DEPTH
	await wait_physics_frames(20)
	assert_eq(_awake().size(), 0, "a hero in the halls is not a hero at the gate")

	_hero.global_position = _before_gate(SealedKeep.DOORSTEP)
	await wait_physics_frames(20)
	assert_eq(_awake().size(), 0, "nor is one who comes out behind their backs")

	_hero.global_position = _before_gate(KeepYard.GUARDS[0][1].y + 6.0)
	await wait_physics_frames(20)
	assert_gt(_awake().size(), 0)


## Nem de lado nem pelas costas dá para chegar a uma delas sem ela acordar (itens 34, 36 e 37).
func test_none_of_them_lets_the_hero_come_round_behind_it() -> void:
	for guard in _guards():
		for side in SIDES:
			_hero.global_position = (
				guard.global_position
				+ (
					Vector3.BACK.rotated(Vector3.UP, TAU * side / SIDES)
					* (ArmorTactics.PRESENCE - 0.5)
				)
			)
			await wait_physics_frames(1)
			assert_true(
				ArmorTactics.in_sight(guard),
				"%s, from %d degrees" % [guard.tactics.rest_pose, 360 * side / SIDES]
			)


## A que dormia deitada entre as caídas se levanta do chão antes de ir atrás de alguém. A altura é a
## do instante em que ela sai do lugar: pouco depois ela já se abaixa para golpear.
func test_the_one_lying_gets_up_before_it_walks() -> void:
	var guard: Creature = _guard_resting(LivingArmorModel.LAID)
	var start: Vector3 = guard.global_position
	var model: LivingArmorModel = guard._body._model as LivingArmorModel
	var ticks: int = 0

	assert_lt(_head_over_the_ground(model), LYING_HEAD, "it lies like the dead ones")
	guard.alert()
	_hero.global_position = start + guard.global_basis.z * 5.0

	while guard.global_position.distance_to(start) < STILL and ticks < UP_BY * 60.0:
		await get_tree().physics_frame
		ticks += 1

	assert_true(model.is_awake())
	assert_gt(guard.global_position.distance_to(start), STILL * 0.99, "after him")
	assert_gt(_head_over_the_ground(model), KNEELING_HEAD, "already on its feet")


func test_the_dead_lie_on_the_ground_and_never_wake() -> void:
	var fallen: Array = _castle.yard.find_children("*", "LivingArmorModel", false, false)

	assert_eq(fallen.size(), ArmorKeepPlan.FALLEN.size())
	_hero.global_position = _before_gate(17.0)
	await wait_physics_frames(10)

	for model: LivingArmorModel in fallen:
		var height: float = _head_over_the_ground(model)
		var highest: float = KNEELING_HEAD if model.rest_pose == "kneel" else LYING_HEAD

		assert_between(height, 0.0, highest, "%s %s" % [model.role, model.rest_pose])
		assert_false(model.is_awake())
		assert_eq(model.rank.grade, ArmorRank.Grade.RUSTED)


## O terreno em volta do portão é plano: nada do pátio flutua nem fica enterrado.
func test_everything_in_the_yard_sits_on_level_ground() -> void:
	var feet: Array = KeepYard.GUARDS.map(func(listed: Array) -> Vector2: return listed[1])

	feet.append_array(ArmorKeepPlan.FALLEN.map(func(listed: Array) -> Vector2: return listed[2]))
	feet.append_array(KeepYard.ARROWS.map(func(listed: Array) -> Vector2: return listed[0]))

	for listed: Array in KeepYard.WEAPONS + KeepYard.RUINS:
		feet.append(Vector2(listed[1].x, listed[1].z))

	for foot: Vector2 in feet:
		var spot: Vector3 = _castle.yard.to_global(Vector3(foot.x, 0.0, foot.y))

		assert_almost_eq(_terrain.height_at(spot.x, spot.z), spot.y, LEVEL, str(foot))


## Quem caiu amassou o capim embaixo de si; ao lado ele continua alto.
func test_the_grass_is_flat_under_the_dead() -> void:
	for listed: Array in ArmorKeepPlan.FALLEN:
		var spot: Vector3 = _castle.yard.to_global(Vector3(listed[2].x, 0.0, listed[2].y))
		var tallest: float = range(24).map(_tuft_at.bind(Vector2(spot.x, spot.z))).max()

		assert_lt(tallest, 0.7, str(listed[2]))


## O herói vai do campo à porta pelo meio sem esbarrar em nada que não lute.
func test_the_way_to_the_gate_is_free_of_solids() -> void:
	var space: PhysicsDirectSpaceState3D = _castle.get_world_3d().direct_space_state
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		_before_gate(KeepVisit.ARRIVAL) + Vector3.UP, _before_gate(3.0) + Vector3.UP
	)

	ray.collision_mask = 1
	assert_eq(space.intersect_ray(ray), {})


func _before_gate(ahead: float) -> Vector3:
	return _castle.yard.to_global(Vector3(0.0, 0.0, ahead))


func _guards() -> Array[Creature]:
	return _rings.sites()[0].members


func _awake() -> Array[Creature]:
	return _guards().filter(
		func(guard: Creature) -> bool: return guard.mood() != Creature.Mood.WANDER
	)


func _guard_resting(pose: String) -> Creature:
	return _guards().filter(func(guard: Creature) -> bool: return guard.tactics.rest_pose == pose)[0]


func _head_over_the_ground(model: LivingArmorModel) -> float:
	var bones: Skeleton3D = model.find_children("*", "Skeleton3D", true, false)[0]
	var head: Vector3 = (
		bones.global_transform * bones.get_bone_global_pose(bones.find_bone(HEAD)).origin
	)

	return _castle.yard.to_local(head).y


func _tuft_at(index: int, spot: Vector2) -> float:
	return _place.yard.tuft_height(spot, (index + 0.5) / 24.0)
