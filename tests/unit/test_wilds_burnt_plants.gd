extends GutTest
## As plantas que o fogo do chão de cratera queima, achadas em levas por uma thread
## (WildsBurntPlants): somem as mesmas de quando cada quadro procurava por elas, quase na mesma
## hora, e o grupo em que o golpe já tirou as que queimam não sobe de novo para a placa.

const WORLD_SEED: int = 4242
const FIREBALL: float = 34.0
const STEP: float = 1.0 / 60.0
## Segundos de fogo: as primeiras células já apagaram, e o carvão delas alcança mais longe.
const SECONDS: float = 6.0
const FIRE_SEEDS: Array[int] = [7, 11, 23]
## Quadros a mais entre a célula acender e as plantas dela sumirem, contra a procura no quadro: a
## leva sai para a thread quando a célula acende e volta no quadro seguinte, como era.
const MOST_LATE: int = 0

var _streamer: WildsStreamer
var _scars: WildsScars
var _spawn: Vector3
var _scar: WildsScar
## As células que acenderam no quadro.
var _lit: PackedVector3Array = PackedVector3Array()
## O sumiço que a procura no próprio quadro daria: o de cada pedaço agora e, de cada quadro, as
## plantas que somem nele (o pedaço e a entrada).
var _wanted: Dictionary = {}
var _wanted_by_frame: Array[Dictionary] = []
## Grupos e floats que sobem para a placa: procurando no próprio quadro (x, y) e por levas.
var _sent_by_frame: Vector2i = Vector2i.ZERO
var _sent_by_batch: Vector2i = Vector2i.ZERO


func before_each() -> void:
	_streamer = add_child_autofree(WildsStreamer.new())
	_streamer.open_world(WORLD_SEED)
	_scars = WildsScars.new()
	_scars.streamer = _streamer
	add_child_autofree(_scars)
	_spawn = Wilds.find_spawn(_streamer.terrain)
	_streamer.load_around(_spawn)
	_scars.prepare_blast(_spawn, FIREBALL)
	_scars.flush_jobs()
	_scar = _scars._scar_at(_spawn)


## A thread lê os grupos dos pedaços, que o teste solta antes do chão de cratera.
func after_each() -> void:
	_scars.restore()
	_scars.flush_jobs()


func test_the_same_plants_burn_as_when_each_frame_looked_for_them(
	fire_seed: int = use_parameters(FIRE_SEEDS)
) -> void:
	var burnt_before: int

	_scar.fire._cells.random.seed = fire_seed
	_strike()
	_light_the_crater()
	_wanted = _hidden_now()
	burnt_before = _hidden_count(_wanted)
	_scar.fire.cells_ignited.connect(
		func(points: PackedVector3Array) -> void: _lit.append_array(points)
	)

	for frame in roundi(SECONDS / STEP):
		_burn_a_frame()

	for frame in MOST_LATE:
		_pass_scar_frame()

	assert_gt(_hidden_count(_wanted), burnt_before + 100, "o fogo queimou plantas")
	assert_true(_hidden_now() == _wanted, "as mesmas, e nenhuma a mais")
	assert_lt(_sent_by_batch.x, _sent_by_frame.x, "menos grupos sobem")
	assert_lt(_sent_by_batch.y, _sent_by_frame.y, "e menos floats")
	gut.p("grupos e floats: %s por quadro, %s por leva" % [_sent_by_frame, _sent_by_batch])


## O golpe da explosão já tirou quase toda a relva que o fogo alcança: queimá-la de novo reenviava o
## grupo inteiro para ficar igual.
func test_a_plant_the_blow_already_took_sends_nothing_again() -> void:
	var view: WildsChunkView = _streamer.views_in(Rect2(_spawn.x, _spawn.z, 1.0, 1.0))[0]
	var content: WildsChunkContent = view.content()
	var flora: WildsScarFlora = _scar.flora_of(view.chunk.coords)
	var taken: int = range(flora.plant_count()).filter(flora.burns)[0]
	var standing: int = range(flora.plant_count()).filter(flora.burns)[-1]

	content.set_base(flora._keys[taken], flora._instance_indices[taken], WildsChunkContent.NOTHING)
	content._upload_dirty_groups()

	flora.hide(PackedInt32Array([taken]))
	assert_true(content._dirty_groups.is_empty(), "nada sobe")
	assert_eq(flora._hidden[taken], 1, "mas fica anotada como queimada")

	flora.hide(PackedInt32Array([standing]))
	assert_eq(content._dirty_groups.size(), 1)
	assert_true(flora.is_hidden(standing))


## O pedaço que saiu e voltou enquanto a thread procurava tem outras plantas nas mesmas entradas.
func test_plants_found_in_a_chunk_that_left_hide_nothing_in_the_new_one() -> void:
	var view: WildsChunkView = _streamer.views_in(Rect2(_spawn.x, _spawn.z, 1.0, 1.0))[0]
	var coords: Vector2i = view.chunk.coords
	var flora: WildsScarFlora = _scar.flora_of(coords)
	var grass: int = range(flora.plant_count()).filter(flora.burns)[0]

	_scar.ground.scorch(flora.spot_of(grass), 3.0, 1.0)
	_scar._burn_flora(PackedVector3Array([flora.spot_of(grass)]))
	_scar.track_flora(view)
	_scar.flora_of(coords).finish()
	_wait_for_the_thread()
	_scar._process(STEP)

	assert_eq(Array(_scar.flora_of(coords)._hidden).count(1), 0)
	assert_false(_scar.is_processing())


## O golpe da explosão: a relva em volta do meio sai na hora, e o fogo passa depois por onde ela
## estava.
func _strike() -> void:
	var reach: float = FIREBALL * ExplosionSpell.IMPACT_SHARE

	_streamer.breakables.take_world_impact(
		Impact.new(_spawn, Vector3.DOWN, reach, ExplosionSpell.MAX_BOOM_ENERGY), null
	)
	_streamer.breakables.flush_jobs()


## Cratera, queimado e fogo da explosão, com as plantas já acertadas.
func _light_the_crater() -> void:
	_scars.dig_crater(_spawn, FIREBALL * ExplosionSpell.CRATER_SHARE, 6.0)
	_scars.scorch(_spawn, FIREBALL * ExplosionSpell.SCORCH_SHARE, 1.0)
	_scars.ignite(_spawn, FIREBALL * ExplosionSpell.FIRE_SHARE)
	_scars.flush_jobs()
	_send_dirty()


func _burn_a_frame() -> void:
	var changed: Dictionary[MultiMeshInstance3D, int] = {}

	_lit.clear()
	_scar.fire.advance(STEP)
	_wanted_by_frame.append({})

	for bin in _bins_of(_lit):
		_burn_bin(bin, changed)

	_sent_by_frame += Vector2i(changed.size(), changed.values().reduce(_sum, 0))
	_pass_scar_frame()

	if _wanted_by_frame.size() > MOST_LATE:
		assert_true(_wanted_by_frame[-1 - MOST_LATE].keys().all(_is_gone), "somem logo")


func _pass_scar_frame() -> void:
	_wait_for_the_thread()
	_scar._process(STEP)
	_sent_by_batch += _send_dirty()


func _wait_for_the_thread() -> void:
	while _scar._burn_thread.is_busy():
		OS.delay_msec(1)


func _bins_of(points: PackedVector3Array) -> Array:
	var bins: Dictionary[Vector2i, bool] = {}

	for point in points:
		_for_each_bin(point, func(bin: Vector2i) -> void: bins[bin] = true)

	return bins.keys()


func _for_each_bin(point: Vector3, take: Callable) -> void:
	WildsScarFlora.bins_near(point, _scar.fire.cell_size).map(take)


## A procura de antes: planta por planta da caixa, no queimado do chão na cena.
func _burn_bin(bin: Vector2i, changed: Dictionary[MultiMeshInstance3D, int]) -> void:
	var coords: Vector2i = WildsScarFlora.chunk_of_bin(bin)
	var flora: WildsScarFlora = _scar.flora_of(coords)

	if flora == null:
		return

	for entry: int in flora._bins.get(bin, PackedInt32Array()):
		var group: MultiMeshInstance3D = flora._group_of(entry)
		var burn: float = _scar.ground.burn_at(flora._spots[entry])

		if burn > WildsScarFlora.HIDDEN_BURN and _wanted[coords][entry] == 0:
			_wanted[coords][entry] = 1
			_wanted_by_frame[-1][[coords, entry]] = true
			changed[group] = flora._content._live_by_group[group].size()


func _hidden_now() -> Dictionary:
	var hidden: Dictionary = {}

	for coords in _scar._flora_by_chunk:
		hidden[coords] = _scar._flora_by_chunk[coords]._hidden.duplicate()

	return hidden


func _is_gone(plant: Array) -> bool:
	return _scar.flora_of(plant[0])._hidden[plant[1]] == 1


func _hidden_count(hidden: Dictionary) -> int:
	return hidden.values().map(func(of: PackedByteArray) -> int: return of.count(1)).reduce(_sum, 0)


func _send_dirty() -> Vector2i:
	var sent: Vector2i = Vector2i.ZERO

	for view in _streamer.views_in(Rect2(_spawn.x, _spawn.z, 0.0, 0.0).grow(1.0e4)):
		var content: WildsChunkContent = view.content()
		var sizes: Array = content._dirty_groups.keys().map(
			func(group: MultiMeshInstance3D) -> int: return content._live_by_group[group].size()
		)

		sent += Vector2i(sizes.size(), sizes.reduce(_sum, 0))
		content._upload_dirty_groups()

	return sent


func _sum(some: int, others: int) -> int:
	return some + others
