extends GutTest
## A conta de quem um golpe alcança nas plantas do mundo gerado (WildsFloraSweep), feita em thread
## e, para a magia que carrega, antes de ela sair.

const WORLD_SEED: int = 20260716
const STRONG: float = 3000.0
## A carga cheia não fecha sempre na mesma energia até a última casa.
const ALMOST_STRONG: float = STRONG - 1.0e-8

var _spawn: Vector3
var _streamer: WildsStreamer
var _breakables: WildsBreakables
var _spell: ExplosionSpell


func before_each() -> void:
	_streamer = add_child_autoqfree(WildsStreamer.new())
	_streamer.open_world(WORLD_SEED)
	_spawn = Wilds.find_spawn(_streamer.terrain)
	_streamer.load_around(_spawn)
	_breakables = _streamer.breakables
	_spell = add_child_autoqfree(ExplosionSpell.new())


func test_a_foreseen_blast_does_exactly_what_an_unforeseen_one_does() -> void:
	var impact: Impact = _blast_at(Vector3(8.0, 0.0, 8.0))
	var untouched: Dictionary = _world()
	var unforeseen: Dictionary

	_breakables.take_world_impact(impact, _spell)
	_breakables.flush_jobs()
	unforeseen = _world()
	assert_ne(unforeseen, untouched, "o estouro quebrou coisa")

	Destruction.restore_world(get_tree())
	await wait_process_frames(2)
	assert_eq(_world(), untouched)

	_breakables.foresee_world_impact(impact, _spell)
	assert_eq(_world(), untouched, "prever não mexe em nada")
	_breakables.take_world_impact(impact, _spell)
	_breakables.flush_jobs()
	assert_eq(_world(), unforeseen)


## A troca em bloco feita na thread e a conta planta por planta (de quando alguém mexeu no grupo
## depois) têm de dar o mesmo mundo.
func test_the_finished_result_equals_breaking_plant_by_plant() -> void:
	var impact: Impact = _blast_at(Vector3(150.0, 0.0, 0.0))
	var swept: Dictionary

	_breakables.take_world_impact(impact, _spell)
	_breakables.flush_jobs()
	swept = _world()
	assert_gt(_count_damage(WildsBreakables.Damage.FELLED), 5, "árvores tombadas")
	assert_gt(_count_damage(WildsBreakables.Damage.FLAT), 5, "moitas amassadas")

	Destruction.restore_world(get_tree())
	await wait_process_frames(2)
	_breakables.take_world_impact(impact, _spell)
	_make_stale(_breakables._jobs)
	_breakables.flush_jobs()

	assert_eq(_world(), swept)


## Feito no quadro, o índice de cada pedaço custava até 12 ms quando o fogo chegava nele.
func test_the_blast_brings_the_plant_index_of_each_chunk_ready() -> void:
	var impact: Impact = _blast_at(Vector3(150.0, 0.0, 0.0))
	var chunk: WildsChunk
	var lazy: WildsFloraIndex

	_breakables.take_world_impact(impact, _spell)
	_breakables.flush_jobs()
	assert_gt(_breakables._index_by_chunk.size(), 3)

	for coords in _breakables._index_by_chunk:
		chunk = _streamer._views[coords].chunk
		lazy = WildsFloraIndex.new(chunk.flora, chunk.origin())

		for plant in lazy.plants_near(chunk.area()):
			assert_has(_breakables._index_by_chunk[coords].plants_near(chunk.area()), plant)


## O chão de cratera move a planta desenhada e não a de verdade: a deitada fica no chão movido.
func test_a_plant_on_moved_ground_is_laid_on_it() -> void:
	var view: WildsChunkView = (
		_streamer.views_in(Rect2(_spawn.x + 60.0, _spawn.z, 0.0, 0.0).grow(1.0))[0]
	)
	var shift: Vector3 = Vector3.DOWN * 0.5
	var laid: int = 0

	for key: int in view.chunk.flora:
		_move_drawn(view.content(), key, shift)

	_breakables.take_world_impact(_blast_at(Vector3(200.0, 0.0, 0.0)), _spell)
	_breakables.flush_jobs()

	for plant: Vector2i in _breakables.damage_of(view.chunk.coords):
		var base: Transform3D = view.content().base_transform(plant.x, plant.y)
		var group: MultiMeshInstance3D = view.content().groups_of(plant.x)[0]

		if base.basis != WildsChunkContent.NOTHING.basis:
			laid += 1
			assert_almost_eq(
				view.content().placed_transform(group, plant.y).origin,
				base.origin + shift,
				Vector3.ONE * 0.001
			)

	assert_gt(laid, 3)


## Cada espécie vem em células do tamanho dela: com o tamanho errado, a árvore ficava de pé.
func test_a_blow_looks_into_the_cell_of_every_plant_it_reaches() -> void:
	var checked: int = 0

	for view in _streamer.views_in(Rect2(_spawn.x, _spawn.z, 0.0, 0.0).grow(100.0)):
		checked += view.chunk.flora.size()
		view.chunk.flora.keys().map(_check_first_plant_is_near.bind(view))

	assert_gt(checked, 20)


func test_each_tree_falls_when_the_wind_gets_to_it() -> void:
	var impact: Impact = _blast_at(Vector3(150.0, 0.0, 0.0))
	var starts_by_group: Dictionary[MultiMeshInstance3D, Array] = {}
	var longest_wait: float = 0.0

	_breakables.take_world_impact(impact, _spell)
	_breakables.flush_jobs()

	for view in _streamer.views_in(Rect2(-1.0e4, -1.0e4, 2.0e4, 2.0e4)):
		starts_by_group.merge(_fall_starts(view, impact.origin))

	# Só dentro do grupo: flush_jobs põe segundos de trabalho num quadro, com o relógio parado.
	for starts: Array in starts_by_group.values():
		var by_distance: Array = starts.duplicate()
		var by_instant: Array = starts.duplicate()

		by_distance.sort()
		by_instant.sort_custom(func(one: Vector2, other: Vector2) -> bool: return one.y < other.y)
		longest_wait = maxf(longest_wait, by_instant[-1].y - by_instant[0].y)
		assert_almost_eq(by_distance[-1].y, by_instant[-1].y, 0.001, "a de longe cai por último")
		assert_almost_eq(by_distance[0].y, by_instant[0].y, 0.001, "a de perto cai primeiro")

	assert_gt(starts_by_group.size(), 3)
	assert_gt(longest_wait, 0.05)


func test_the_blast_uses_the_sweep_that_foresaw_it() -> void:
	var sweep: WildsFloraSweep

	_breakables.foresee_world_impact(_blast_at(Vector3.ZERO), _spell)
	sweep = _sweeps()[0]
	_breakables.foresee_world_impact(_blast_at(Vector3.ZERO), _spell)
	assert_eq(_sweeps().size(), 1, "a mesma previsão não é feita duas vezes")

	_breakables.take_world_impact(_blast_at(Vector3(0.1, 0.0, 0.0), ALMOST_STRONG), _spell)
	assert_true(_breakables._jobs._held_for.has(sweep.task))
	assert_true(_breakables._foresight.is_empty())


func test_a_bolt_during_the_charge_leaves_the_forecast_alone() -> void:
	var sweep: WildsFloraSweep

	_breakables.foresee_world_impact(_blast_at(Vector3.ZERO), _spell)
	sweep = _sweeps()[0]
	_breakables.take_world_impact(_blast_at(Vector3(5.0, 0.0, 0.0), 500.0), null)
	_breakables.take_world_impact(_blast_at(Vector3.ZERO), _spell)

	assert_true(_breakables._jobs._held_for.has(sweep.task))


func test_a_blast_somewhere_else_is_swept_again() -> void:
	var sweep: WildsFloraSweep

	_breakables.foresee_world_impact(_blast_at(Vector3.ZERO), _spell)
	sweep = _sweeps()[0]
	_breakables.take_world_impact(_blast_at(Vector3(5.0, 0.0, 0.0)), _spell)

	assert_false(_breakables._jobs._held_for.has(sweep.task))
	assert_true(_breakables._foresight.is_empty(), "a previsão errada é largada")


func test_what_broke_after_the_forecast_stays_broken() -> void:
	var impact: Impact = _blast_at(Vector3(8.0, 0.0, 8.0))
	var between: Dictionary

	_breakables.foresee_world_impact(impact, _spell)
	_breakables.burn_at(impact.origin + Vector3.RIGHT * 4.0, 10.0)
	_breakables._jobs.flush()
	between = _gone_plants()
	_breakables.take_world_impact(impact, _spell)
	_breakables.flush_jobs()

	assert_gt(between.size(), 0, "o fogo levou algumas depois da conta")
	assert_gt(_gone_plants().size(), between.size())
	assert_true(_gone_plants().has_all(between.keys()), "nenhuma volta")


## O raio que cai na carga tira troncos que a conta da explosão ainda via em pé.
func test_every_plant_that_goes_takes_only_its_own_post() -> void:
	var impact: Impact = _blast_at(Vector3(40.0, 0.0, 0.0))
	var views: Array[WildsChunkView] = _streamer.views_in(Rect2(-1.0e4, -1.0e4, 2.0e4, 2.0e4))
	var whole: int = _count_posts(views)
	var wooded: int = views.find_custom(
		func(view: WildsChunkView) -> bool: return view.chunk.obstacles.size() > 0
	)
	var post: Vector3 = views[wooded].chunk.origin() + views[wooded].chunk.obstacles[0]
	var after_bolt: int

	post.y = _streamer.height_at(post.x, post.z)
	_breakables.foresee_world_impact(impact, _spell)
	_breakables.take_world_impact(Impact.new(post, Vector3.DOWN, 3.0, STRONG), null)
	_breakables.flush_jobs()
	after_bolt = _count_posts(views)
	assert_lt(after_bolt, whole)

	_breakables.take_world_impact(impact, _spell)
	_breakables.flush_jobs()
	assert_lt(_count_posts(views), after_bolt)
	views.map(_check_posts)

	Destruction.restore_world(get_tree())
	await wait_process_frames(2)
	assert_eq(_count_posts(views), whole)
	views.map(_check_posts)


func test_the_charging_spell_warns_the_world_once_the_aim_rests() -> void:
	var listener: Node = add_child_autoqfree(ForeseeListener.new())

	_spell.aim_from = _spell
	_spell.set_physics_process(false)
	_spell.begin_charge()
	_spell.charge_seconds = ExplosionSpell.FULL_CHARGE_SECONDS
	_spell._foresee(0.1)
	assert_eq(listener.impacts.size(), 0, "acabou de parar")

	for step in 10:
		_spell._foresee(0.1)

	assert_eq(listener.impacts.size(), 2, "avisa uma vez só, o de agora e o próximo")
	assert_eq(listener.impacts[0].energy, ExplosionSpell.MAX_ENERGY)

	_spell._effect.global_position += Vector3.RIGHT * 0.5

	for step in 10:
		_spell._foresee(0.1)

	assert_eq(listener.impacts.size(), 2, "a mira só tremeu")

	_spell._effect.global_position += Vector3.RIGHT * 5.0

	for step in 10:
		_spell._foresee(0.1)

	assert_eq(listener.impacts.size(), 4, "a mira mudou: avisa de novo")
	_spell.cancel()


func test_letting_go_on_the_bell_of_a_circle_uses_a_blast_already_foreseen() -> void:
	var listener: Node = add_child_autoqfree(ForeseeListener.new())

	_spell.aim_from = _spell
	_spell.set_physics_process(false)
	_spell.begin_charge()

	for closed in range(1, ChargeCircles.COUNT):
		_charge_to(ChargeCircles.closes_at(closed - 1) + ChargeCircles.NEXT_SECONDS * 0.5)
		_charge_to(ChargeCircles.closes_at(closed))
		_spell._effect.global_position = _spell.aim_point()

		var impact: Impact = ExplosionSpell._impact_at(
			_spell._effect.global_position, ExplosionSpell.energy_for(_spell.charge_seconds)
		)

		assert_true(listener.foresaw(impact), "círculo %d" % (closed + 1))

	_spell.cancel()


func test_the_world_keeps_the_forecast_of_now_and_of_the_next_circle() -> void:
	var first: WildsFloraSweep

	_breakables.foresee_world_impact(_blast_at(Vector3.ZERO, 1000.0), _spell)
	first = _sweeps()[0]
	_breakables.foresee_world_impact(_blast_at(Vector3.ZERO, 1200.0), _spell)
	assert_eq(_sweeps().size(), 2)
	_breakables.foresee_world_impact(_blast_at(Vector3.ZERO, 1400.0), _spell)
	assert_eq(_sweeps().size(), 2, "a mais velha sai")
	assert_false(_sweeps().has(first))

	_breakables.take_world_impact(_blast_at(Vector3.ZERO, 1200.0), _spell)
	assert_true(_breakables._foresight.is_empty(), "a usada e a que sobrou")


## Anda a carga até seconds, com a previsão olhando no meio do caminho.
func _charge_to(seconds: float) -> void:
	var step: float = (seconds - _spell.charge_seconds) / 20.0

	for tick in 20:
		_spell.charge_seconds += step
		_spell._effect.global_position = _spell.aim_point()
		_spell._foresee(step)


## As contas prontas deixam de valer, como se alguém tivesse mexido nos grupos depois delas.
func _make_stale(jobs: FrameJobs) -> void:
	while jobs.is_held():
		OS.delay_msec(1)

	jobs.run(0)

	for job in jobs._jobs.slice(jobs._next):
		if job.get_method() == &"_sweep_away":
			(job.get_bound_arguments()[0] as WildsSweptGroup).before = PackedFloat32Array([0.0])


func _count_posts(views: Array[WildsChunkView]) -> int:
	return views.reduce(
		func(sum: int, view: WildsChunkView) -> int: return sum + view.chunk.obstacles.size(), 0
	)


## Há um poste por árvore, pedra e toco em pé do pedaço, com o pé no dela, e o corpo só tem esses.
func _check_posts(view: WildsChunkView) -> void:
	var feet: PackedVector2Array = PackedVector2Array()
	var standing: Dictionary[Vector2, bool] = {}

	for obstacle in view.chunk.obstacles:
		feet.append(Vector2(obstacle.x, obstacle.z))

	for plant in WildsFloraIndex.new(view.chunk.flora, Vector3.ZERO).plants_near(
		Rect2(Vector2.ZERO, Vector2.ONE * WildsChunk.SIZE)
	):
		var foot: Vector3 = view.content().base_transform(plant.x, plant.y).origin

		standing[Vector2(foot.x, foot.z)] = true

	for remnant: Node3D in view.content().remnants.get_children():
		standing[Vector2(remnant.position.x, remnant.position.z)] = true

	assert_eq(view.chunk.obstacle_feet, feet)
	assert_true(standing.has_all(Array(feet)), "nenhum poste sem planta")

	if view.content().is_solid():
		assert_eq(view.content()._body.get_shape_owners().size(), feet.size())


func _check_first_plant_is_near(key: int, view: WildsChunkView) -> void:
	var corner: Vector3 = view.chunk.origin()
	var foot: Vector3 = corner + view.content().base_transform(key, 0).origin
	var touched: Rect2 = Rect2(foot.x, foot.z, 0.0, 0.0).grow(0.1)

	assert_true(WildsFloraSweep._cell_is_near(key, Vector2(corner.x, corner.z), touched))


func _move_drawn(content: WildsChunkContent, key: int, shift: Vector3) -> void:
	var count: int = content.chunk().flora[key].size() / WildsChunk.TRANSFORM_FLOATS

	for group: MultiMeshInstance3D in content.groups_of(key):
		for index in count:
			content.place(group, index, content.base_transform(key, index).translated(shift))


func _count_damage(damage: WildsBreakables.Damage) -> int:
	var count: int = 0

	for coords in _breakables._damage_by_chunk:
		count += _breakables.damage_of(coords).values().count(damage)

	return count


## (distância do estouro, instante em que começa a cair) de cada árvore tombada do pedaço.
## Por malha do pedaço, a distância até center e o instante da queda de cada árvore deitada.
func _fall_starts(view: WildsChunkView, center: Vector3) -> Dictionary[MultiMeshInstance3D, Array]:
	var starts: Dictionary[MultiMeshInstance3D, Array] = {}
	var damage: Dictionary = _breakables.damage_of(view.chunk.coords)

	for plant: Vector2i in damage:
		var group: MultiMeshInstance3D = view.content().groups_of(plant.x)[0]
		var foot: Vector3 = view.chunk.origin()

		if damage[plant] != WildsBreakables.Damage.FELLED:
			continue

		foot += view.content().base_transform(plant.x, plant.y).origin
		foot.y = center.y
		starts.get_or_add(group, []).append(
			Vector2(foot.distance_to(center), view.content()._falling.fall_of(group, plant.y).z)
		)

	return starts


func _sweeps() -> Array:
	return _breakables._foresight.foreseen_by(_spell.get_instance_id())


func _blast_at(spot: Vector3, energy: float = STRONG) -> Impact:
	var ground: Vector3 = _spawn + spot

	# Fora dos pedaços carregados não há chão (NAN): o estouro de longe fica na altura de quem joga.
	ground.y = _streamer.height_at(ground.x, ground.z)
	ground.y = ground.y if is_finite(ground.y) else _spawn.y

	return Impact.new(ground, Vector3.DOWN, ExplosionSpell.radius_for(energy), energy)


## Plantas, obstáculos e estrago de todos os pedaços.
func _world() -> Dictionary:
	var world: Dictionary = {}

	for view in _streamer.views_in(Rect2(-1.0e4, -1.0e4, 2.0e4, 2.0e4)):
		world[view.chunk.coords] = [
			view.chunk.flora.duplicate(true),
			view.chunk.obstacles.size(),
			_breakables.damage_of(view.chunk.coords).duplicate(),
		]

	return world


## Vector3i(pedaço, e a planta) de tudo o que some.
func _gone_plants() -> Dictionary:
	var gone: Dictionary = {}

	for coords in _breakables._damage_by_chunk:
		gone.merge(_gone_in(coords))

	return gone


func _gone_in(coords: Vector2i) -> Dictionary:
	var damage: Dictionary = _breakables.damage_of(coords)
	var gone: Dictionary = {}

	for plant: Vector2i in damage:
		if damage[plant] == WildsBreakables.Damage.GONE:
			gone[Vector4i(coords.x, coords.y, plant.x, plant.y)] = true

	return gone


class ForeseeListener:
	extends Node
	var impacts: Array[Impact] = []

	func _ready() -> void:
		add_to_group(Destruction.WORLD_IMPACT_GROUP)

	func foresee_world_impact(impact: Impact, _context: Node3D) -> void:
		impacts.append(impact)

	func foresaw(impact: Impact) -> bool:
		for foreseen in impacts:
			if impact.is_like(foreseen, WildsFloraSweep.ORIGIN_SLACK):
				return true

		return false

	func take_world_impact(_impact: Impact, _context: Node3D) -> void:
		pass
