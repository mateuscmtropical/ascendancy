extends GutTest
## O que trabalha no castelo de Aldric (KeepWorks): cada armadilha pega quem fica parado nela e
## deixa passar quem espera a vez, e o túmulo que nunca foi usado só abre com os três fogos acesos.

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const SPEED: float = 5.0
const STEP: float = 1.0 / 60.0

var _keep: DungeonKeep
var _hero: PlayerController


func before_all() -> void:
	_keep = DungeonKeep.make()
	add_child(_keep)
	await wait_physics_frames(2)


func after_all() -> void:
	_keep.free()


func before_each() -> void:
	_hero = PLAYER_SCENE.instantiate()
	add_child_autofree(_hero)
	_hero.set_physics_process(false)
	_hero.global_position = _keep.to_global(Vector3(-60.0, 12.8, 28.0))
	await wait_physics_frames(2)


func test_the_keep_has_its_traps_its_words_and_its_vow() -> void:
	var works: KeepWorks = _keep.works

	assert_eq([works.blades.size(), works.bolts.size(), works.spikes.size()], [2, 2, 2])
	assert_eq(works.stones.size(), 6)
	assert_eq(works.vow.fires.size(), 3)

	for trap: Node3D in works.blades + works.bolts + works.spikes:
		assert_true(_has_floor(trap.global_position), "%s on a floor" % trap.name)

	for fire in works.vow.fires:
		assert_true(_has_floor(fire.global_position), "a fire on a floor")


func test_the_blade_cuts_who_stands_in_it_at_most_once_a_pass() -> void:
	var blade: SwingingBlade = _keep.works.blades[0]
	var wounds: int = 0

	blade._clock = 0.1 * SwingingBlade.PERIOD
	_hero.global_position = blade.global_position
	wounds = await _wounds_in(SwingingBlade.PERIOD)

	assert_between(wounds, 1, 2, "at most one going and one coming back")


func test_the_blade_lets_by_who_crosses_behind_it() -> void:
	var blade: SwingingBlade = _keep.works.blades[0]

	_hero.global_position = blade.to_global(Vector3(0.0, 0.0, -1.0))
	blade._clock = 0.12 * SwingingBlade.PERIOD

	assert_eq(await _wounds_crossing(blade, 2.0), 0)


func test_the_spikes_bite_once_and_let_by_who_waits() -> void:
	var bed: SpikeBed = _keep.works.spikes[0]
	var cycle: float = 0.0

	for seconds: float in SpikeBed.SECONDS.values():
		cycle += seconds

	_rest(bed)
	_hero.global_position = bed.global_position
	assert_eq(await _wounds_in(cycle), 1, "one bite a rise")

	_hero.global_position = bed.to_global(Vector3(0.0, 0.0, -1.6))
	_rest(bed)
	await wait_physics_frames(2)
	assert_eq(await _wounds_crossing(bed, 3.2), 0)


func test_the_bolts_miss_who_leaves_the_line_and_find_who_stays() -> void:
	var trap: BoltTrap = _keep.works.bolts[0]

	watch_signals(trap)
	_hero.global_position = trap.global_position
	assert_gt(await _wounds_in(1.6), 0, "stood on the stone")
	assert_signal_emit_count(trap, "sprung", 1)

	_hero.global_position = trap.to_global(Vector3(30.0, 0.0, 0.0))
	await wait_seconds(BoltTrap.REARM_SECONDS)
	assert_true(trap.is_armed(), "ready again")

	_hero.global_position = trap.global_position
	await wait_physics_frames(4)
	_hero.global_position = trap.to_global(Vector3(3.0, 0.0, 0.0))
	assert_eq(await _wounds_in(1.6), 0, "stepped aside")


func test_the_unused_tomb_opens_only_with_the_three_fires() -> void:
	var vow: OathVow = _keep.works.vow

	watch_signals(vow)
	assert_true(vow.chest.switch.is_used, "shut before the fires")

	for fire in vow.fires:
		assert_false(vow.is_open())
		fire.use()

	assert_true(vow.is_open())
	await wait_seconds(OathVow.SLIDE_SECONDS + 0.3)
	assert_signal_emit_count(vow, "opened", 1)
	assert_false(vow.chest.switch.is_used, "the chest is offered")

	for item in OathVow.LOOT:
		assert_false(GearRoll.info_of(item).is_empty(), item)

	vow.restore()
	await wait_physics_frames(2)
	assert_eq(vow.lit(), 0)
	assert_true(vow.chest.switch.is_used, "shut again")


func _rest(bed: SpikeBed) -> void:
	bed.phase = SpikeBed.Phase.DOWN
	bed._clock = 0.0
	bed._spikes.position.y = SpikeBed.RISE[SpikeBed.Phase.DOWN]


## Quantas vezes a vida caiu nesse tempo, com o herói parado.
func _wounds_in(seconds: float) -> int:
	return await _wounds_moving(seconds, Vector3.ZERO)


## O mesmo, com o herói atravessando a armadilha ao longo dela (+z).
func _wounds_crossing(trap: Node3D, distance: float) -> int:
	return await _wounds_moving(distance / SPEED, trap.global_basis.z.normalized() * SPEED)


func _wounds_moving(seconds: float, velocity: Vector3) -> int:
	var health: float = _health()
	var wounds: int = 0

	for step in ceili(seconds / STEP):
		_hero.global_position += velocity * STEP
		await get_tree().physics_frame

		if _health() < health - 0.5:
			wounds += 1

		health = _health()

	return wounds


func _health() -> float:
	return (_hero.get_node("PlayerCombat") as PlayerCombat).vitals.value(Vitals.Pool.HEALTH)


func _has_floor(spot: Vector3) -> bool:
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		spot + Vector3.UP * 0.6, spot + Vector3.DOWN * 0.5, Destruction.WORLD_LAYER
	)

	return not _keep.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()
