class_name WildsBreakables
extends Node3D
## Deixa as plantas e pedras do mundo gerado quebrarem com golpe e magia como os pedaços da cidade.
## Fica no grupo Destruction.WORLD_IMPACT_GROUP: Destruction.strike passa cada impacto para cá, e
## cada planta dos pedaços carregados que ele alcança reage pela energia que chega nela
## (WildsFloraBreaker diz o tipo e guarda as malhas, uma espécie por quadro no começo):
## - árvore: quebra no toco e a copa tomba (perto demais sai inteira, arrancada; fruta cai); a
##   lâmina a parte onde passou (WildsTreeCut);
##   magia de fogo que não quebra deixa o tronco pelado e preto;
## - moita: pancada amassa (no corte o topo voa); fogo queima;
## - pedra e pináculo: estouram em cacos;
## - miúdo de chão (relva, flor, seixo): some no corte e no fogo.
## Na magia de explosão o que acontece depende do anel (BlastZones): no meio tudo evapora, depois a
## árvore voa em chamas, depois só tomba para longe do centro (WildsTreeFalls) e além só balança.
## Só vira peça física (BreakablePiece) o que quebrou, na hora. O estrago fica guardado por planta
## (pedaço, chave de chunk.flora, índice) aqui, que vive com o mundo: pedaço que volta à cena
## recebe tocos, troncos queimados, moitas amassadas e buracos de novo (chunk.flora já sem elas).

enum Damage { STUMP, CHARRED, FLAT, GONE, FELLED, CUT }

## Energia (Impact.energy_at no pé da planta) que cada tipo aguenta. Soco não derruba árvore.
const RESISTANCE_BY_SORT: Dictionary[WildsFloraBreaker.Sort, float] = {
	WildsFloraBreaker.Sort.TREE: 300.0,
	WildsFloraBreaker.Sort.SHRUB: 80.0,
	WildsFloraBreaker.Sort.STONE: 450.0,
	WildsFloraBreaker.Sort.LOW: 40.0,
}
## Acima disto vezes o que aguenta a árvore sai inteira, arrancada (sem toco).
const UPROOT_SHARE: float = 4.0
## Altura do golpe medida acima do pé da planta (o tronco, não a raiz).
const STRIKE_HEIGHT: float = 1.0
## Folga (m) em volta do golpe em que se lê o chão: a árvore da beira deita para fora dele.
const FALL_ROOM: float = 40.0
const JOB_BUDGET_USEC: int = 2000
## Até onde, do meio de uma célula de fogo que acende, a chama pega nas plantas (metros).
const SPREAD_BURN_REACH: float = 1.5

@export var streamer: WildsStreamer
## Altura do chão de agora embaixo de um ponto do mundo (WildsScars); vazio onde nada o cava.
var ground_height: Callable

## Pedaço -> Vector2i(chave de chunk.flora, índice da planta) -> Damage.
var _damage_by_chunk: Dictionary[Vector2i, Dictionary] = {}
var _index_by_chunk: Dictionary[Vector2i, WildsFloraIndex] = {}
var _unprepared_kinds: Array = WildsFlora.Kind.values()
## Pedaço -> Vector2i(chave, índice) -> Transform3D (no pedaço) da árvore deitada (Damage.FELLED).
var _lying_by_chunk: Dictionary[Vector2i, Dictionary] = {}
## Pedaço -> Vector2i(chave, índice) -> WildsTreeCut da árvore que a lâmina partiu (Damage.CUT).
var _cuts_by_chunk: Dictionary[Vector2i, Dictionary] = {}
var _foresight: WildsForesight = WildsForesight.new()
var _jobs: FrameJobs = FrameJobs.new()
var _debris: WildsFloraDebris = WildsFloraDebris.new()
var _falls: WildsTreeFalls = WildsTreeFalls.new()
var _sort_handlers: Dictionary[WildsFloraBreaker.Sort, Callable] = {
	WildsFloraBreaker.Sort.TREE: _hit_tree,
	WildsFloraBreaker.Sort.SHRUB: _hit_shrub,
	WildsFloraBreaker.Sort.STONE: _hit_stone,
	WildsFloraBreaker.Sort.LOW: _hit_low_plant,
}
var _shows_by_damage: Dictionary[Damage, Callable] = {
	Damage.STUMP: _show_stump,
	Damage.CHARRED: _show_charred,
	Damage.CUT: _show_cut,
	Damage.GONE: _show_gone,
	Damage.FELLED: _show_gone,
}


func _ready() -> void:
	add_to_group(Destruction.WORLD_IMPACT_GROUP)
	add_to_group(Destruction.RESTORABLE_GROUP)
	_debris.name = "Debris"
	add_child(_debris)
	_falls.name = "TreeFalls"
	add_child(_falls)
	streamer.chunk_loaded.connect(_on_chunk_loaded)
	streamer.chunk_unloaded.connect(_on_chunk_unloaded)


func _exit_tree() -> void:
	_foresight.clear()
	_jobs.clear()


## Uma thread acha o que o golpe alcança (WildsFloraSweep) e o estrago vai depois em tarefas curtas
## no orçamento de JOB_BUDGET_USEC por quadro, do centro para fora, uma planta em pé por vez.
## Sem fila, uma espécie por quadro fica pronta para quebrar (a primeira de cada não engasga).
func _process(_delta: float) -> void:
	if not _jobs.is_empty():
		_jobs.run(JOB_BUDGET_USEC)
	elif not _unprepared_kinds.is_empty():
		_falls.prepare(_unprepared_kinds.pop_back())

	set_process(not _jobs.is_empty() or not _unprepared_kinds.is_empty())


## Um golpe ou magia chegou (Destruction.strike): cada planta no alcance reage.
func take_world_impact(impact: Impact, context: Node3D) -> void:
	if context is ExplosionSpell and OS.get_environment("SEM") == "plantas":
		return

	var hit: WildsFloraHit = WildsFloraHit.of_spell(impact, context)
	var contents: Array[WildsChunkContent] = _contents_near(hit)
	var sweep: WildsFloraSweep = _foresight.take(hit, contents, _id_of(context))

	if sweep == null:
		sweep = _sweep(hit, contents)

	sweep.hit.struck_msec = Time.get_ticks_msec()
	_queue(sweep)
	contents.map(func(content: WildsChunkContent) -> void: _jobs.push(_wipe.bind(content, hit)))
	_debris.put_out(hit, self)


## Um golpe assim deve vir daqui a pouco (Destruction.foresee): a conta dele já vai sendo feita.
func foresee_world_impact(impact: Impact, context: Node3D) -> void:
	var hit: WildsFloraHit = WildsFloraHit.of_spell(impact, context)

	_foresight.foresee(hit, _contents_near(hit), _id_of(context), _sweep)


## O fogo que corre no chão (célula da grade de um chão de cratera acendendo) queima o que está em
## pé em cima dela: a árvore vira tronco preto em chamas, a moita some (verde em chão preto, não).
func burn_at(world_point: Vector3, fire_cell: float = 1.0) -> void:
	var reach: float = SPREAD_BURN_REACH * fire_cell
	var flames: Impact = Impact.new(world_point, Vector3.DOWN, reach, 0.0)
	var hit: WildsFloraHit = WildsFloraHit.new(flames, reach)
	var area: Rect2 = hit.area(reach)

	for view in streamer.views_in(area):
		_jobs.push(_burn_plants.bind(view, hit))

	set_process(true)


func _queue(sweep: WildsFloraSweep) -> void:
	_jobs.hold_for(sweep.task)
	# Só com a conta pronta as tarefas dela vão para a fila.
	_jobs.push(_break_outward.bind(sweep))
	set_process(true)


func _sweep(hit: WildsFloraHit, contents: Array[WildsChunkContent]) -> WildsFloraSweep:
	var damages: Array[Dictionary] = []

	# A thread só lê as malhas das espécies: têm de estar prontas.
	_unprepared_kinds.map(WildsFloraBreaker.whole)
	hit.ground = streamer.ground_of(hit.area(hit.standing_reach() + FALL_ROOM))

	for content in contents:
		damages.append(damage_of(content.chunk().coords))

	return WildsFloraSweep.new(hit, contents, damages, _hit_standing, _sweep_away)


static func _id_of(context: Node3D) -> int:
	return context.get_instance_id() if context != null else 0


func _contents_near(hit: WildsFloraHit) -> Array[WildsChunkContent]:
	var contents: Array[WildsChunkContent] = []

	for view in streamer.views_in(hit.area(hit.standing_reach())):
		if view.content() != null and view.content().chunk() != null:
			contents.append(view.content())

	return contents


## O pé da árvore em pé mais alta até uns reach metros de point; Vector3.INF se não há nenhuma.
func tallest_tree_near(point: Vector3, reach: float) -> Vector3:
	var area: Rect2 = Rect2(point.x, point.z, 0.0, 0.0).grow(reach)
	var trees: Array[Vector4] = []
	var tallest: Vector4 = Vector4(INF, INF, INF, 0.0)

	for view in streamer.views_in(area):
		var content: WildsChunkContent = view.content()

		if content != null and content.chunk() != null:
			var damage: Dictionary = damage_of(content.chunk().coords)

			trees.append_array(_index_of(content.chunk()).whole_trees(content, damage, area))

	for tree in trees:
		tallest = tree if tree.w > tallest.w else tallest

	return Vector3(tallest.x, tallest.y, tallest.z)


## Faz agora o estrago que ainda estava na fila (teste e medida).
func flush_jobs() -> void:
	_jobs.flush()


## Esquece o estrago e o que ainda ia quebrar (cada WildsChunkContent refaz as plantas dele).
func restore() -> void:
	_foresight.clear()
	_jobs.clear()
	_falls.clear()
	_debris.clear()
	_damage_by_chunk.clear()
	_lying_by_chunk.clear()
	_cuts_by_chunk.clear()
	_index_by_chunk.clear()


## Estrago guardado do pedaço (Vector2i(chave, índice) -> Damage).
func damage_of(coords: Vector2i) -> Dictionary:
	return _damage_by_chunk.get(coords, {})


func _break_outward(sweep: WildsFloraSweep) -> void:
	_index_by_chunk.merge(sweep.indexes)
	sweep.hit.jobs_outward().map(_jobs.push)


## As plantas do pedaço encostadas numa célula de fogo que acendeu (as vizinhas dela alcançam as
## mesmas: a que sumiu não é olhada de novo).
func _burn_plants(view: WildsChunkView, hit: WildsFloraHit) -> void:
	var center: Vector2 = Vector2(hit.impact.origin.x, hit.impact.origin.z)
	var content: WildsChunkContent = view.content() if is_instance_valid(view) else null
	var chunk: WildsChunk = content.chunk() if content else null
	var plants: Array[Vector2i]

	if chunk == null:
		return

	plants = _index_of(chunk).plants_within(center, hit.impact.radius)
	plants.map(func(id: Vector2i) -> void: _hit_plant(content, id.x, id.y, hit))
	_index_of(chunk).forget_gone(content, plants, center, hit.impact.radius)


func _index_of(chunk: WildsChunk) -> WildsFloraIndex:
	if not _index_by_chunk.has(chunk.coords):
		_index_by_chunk[chunk.coords] = WildsFloraIndex.new(chunk.flora, chunk.origin())

	return _index_by_chunk[chunk.coords]


func _hit_standing(content: WildsChunkContent, key: int, index: int, hit: WildsFloraHit) -> void:
	if is_instance_valid(content):
		_hit_plant(content, key, index, hit)


## O que some ou deita de uma vez: nada voa nem deixa resto. Se alguém quebrou alguma planta do
## grupo depois da conta, as que deitam são contadas de novo, uma a uma.
func _sweep_away(group: WildsSweptGroup, hit: WildsFloraHit) -> void:
	var content: WildsChunkContent = group.content
	var damage: Dictionary
	var is_current: bool

	if not is_instance_valid(content):
		return

	damage = _damage_by_chunk.get_or_add(content.chunk().coords, {})
	damage.merge(group.gone_damage, true)
	is_current = group.is_current(content.chunk())

	if is_current:
		damage.merge(group.laid_damage, true)
		_lying_by_chunk.get_or_add(content.chunk().coords, {}).merge(group.lying, true)
		_falls.start_swept(group, hit)

	content.take_out(group, is_current)

	if not is_current:
		Array(group.laid).map(func(index: int) -> void: _hit_plant(content, group.key, index, hit))


## Os tocos e troncos que golpes de antes deixaram somem com o que some agora.
func _wipe(content: WildsChunkContent, hit: WildsFloraHit) -> void:
	var taken: Dictionary[Vector2i, Vector3]

	if not is_instance_valid(content):
		return

	taken = content.remnants.take_out(hit)

	for plant in taken:
		_damage_by_chunk[content.chunk().coords][plant] = Damage.GONE
		content.remove_obstacle_at(Vector2(taken[plant].x, taken[plant].z))


func _hit_plant(content: WildsChunkContent, key: int, index: int, hit: WildsFloraHit) -> void:
	var placed: Transform3D = content.base_transform(key, index)
	var kind: WildsFlora.Kind = WildsFlora.kind_of(key)

	if placed.basis == WildsChunkContent.NOTHING.basis:
		return

	if hit.vaporizes(content.chunk().origin() + placed.origin):
		_set_damage(content, key, index, Damage.GONE)
		return

	_sort_handlers[WildsFloraBreaker.sort_of(kind)].call(content, key, index, hit)


func _hit_tree(content: WildsChunkContent, key: int, index: int, hit: WildsFloraHit) -> void:
	var placed: Transform3D = _world_transform(content, key, index)
	var kind: WildsFlora.Kind = WildsFlora.kind_of(key)
	var energy: float = hit.energy_on(placed, WildsFloraDebris.height_of(kind, placed))
	var resistance: float = RESISTANCE_BY_SORT[WildsFloraBreaker.Sort.TREE]
	var is_lying: bool = _damage(content, key, index) == Damage.FELLED
	var is_uprooted: bool = is_lying or energy > resistance * UPROOT_SHARE

	if hit.is_beyond_fire(placed.origin):
		if hit.fells(placed.origin) and not is_lying:
			_fell_tree(content, key, index, hit)

		return

	if energy <= resistance and not hit.burns(placed.origin):
		return

	if energy <= resistance and not hit.has_zones():
		_set_damage(content, key, index, Damage.CHARRED)
		_debris.keep_burning(self, placed, kind, hit)

		return

	if hit.slices(placed.origin) and not is_lying:
		_cut_tree(content, Vector2i(key, index), hit)

		return

	_set_damage(content, key, index, Damage.GONE if is_uprooted else Damage.STUMP)
	if not (hit.has_zones() and OS.get_environment("SEM") == "pecas"):
		_debris.throw_tree(placed, kind, hit)
		_debris.drop_fruit(placed, kind, hit)


## Uma thread parte a árvore no plano da lâmina; a fila espera por ela.
func _cut_tree(content: WildsChunkContent, plant: Vector2i, hit: WildsFloraHit) -> void:
	var placed: Transform3D = _world_transform(content, plant.x, plant.y)
	var blade: Plane = placed.affine_inverse() * hit.impact.blade_plane()
	var cut: WildsTreeCut = WildsTreeCut.new(WildsFlora.kind_of(plant.x), blade)

	_jobs.hold_for(OwnThreads.start(cut.slice))
	_jobs.push(_part_tree.bind(weakref(content), plant, hit, cut))


func _part_tree(
	content_ref: WeakRef, plant: Vector2i, hit: WildsFloraHit, cut: WildsTreeCut
) -> void:
	var content: WildsChunkContent = content_ref.get_ref()
	var kind: WildsFlora.Kind = WildsFlora.kind_of(plant.x)
	var placed: Transform3D

	if (
		content == null
		or content.base_transform(plant.x, plant.y).basis == WildsChunkContent.NOTHING.basis
	):
		return

	placed = _world_transform(content, plant.x, plant.y)
	cut.finish()

	if cut.loose == null:
		return

	_cuts_by_chunk.get_or_add(content.chunk().coords, {})[plant] = cut
	_set_damage(content, plant.x, plant.y, Damage.CUT)
	_debris.slide_off(cut, placed, kind, hit)
	_debris.drop_fruit(placed, kind, hit)


## O vento derruba a árvore inteira para longe do centro; ela fica deitada no terreno.
func _fell_tree(content: WildsChunkContent, key: int, index: int, hit: WildsFloraHit) -> void:
	var plant: Vector2i = Vector2i(key, index)
	var standing: Transform3D = content.base_transform(key, index)
	var placed: Transform3D = _world_transform(content, key, index)
	var kind: WildsFlora.Kind = WildsFlora.kind_of(key)
	var size: Vector3 = WildsFloraBreaker.size_of(kind, placed)
	var lying: Transform3D = WildsTreeFalls.lying(
		placed, hit.fall_direction(placed.origin), size, streamer.height_at
	)

	lying.origin -= content.chunk().origin()
	_lying_by_chunk.get_or_add(content.chunk().coords, {})[plant] = lying
	_set_damage(content, key, index, Damage.FELLED)
	_falls.start(content, plant, standing, lying, WildsTreeFalls.wind_delay(hit, placed.origin))


func _hit_shrub(content: WildsChunkContent, key: int, index: int, hit: WildsFloraHit) -> void:
	var placed: Transform3D = _world_transform(content, key, index)
	var kind: WildsFlora.Kind = WildsFlora.kind_of(key)
	var is_untouched: bool = _damage(content, key, index) < 0

	if hit.burns(placed.origin) or hit.undermines(placed.origin):
		_set_damage(content, key, index, Damage.GONE)
	elif is_untouched and (hit.fells(placed.origin) or hit.beats(placed, kind)):
		_set_damage(content, key, index, Damage.FLAT)
		_debris.cut_top_off(placed, kind, hit)


func _hit_stone(content: WildsChunkContent, key: int, index: int, hit: WildsFloraHit) -> void:
	var placed: Transform3D = _world_transform(content, key, index)
	var kind: WildsFlora.Kind = WildsFlora.kind_of(key)

	if not hit.beats(placed, kind):
		return

	_set_damage(content, key, index, Damage.GONE)

	for shard: Transform3D in WildsFloraBreaker.shards(kind):
		_debris.throw(WildsFloraBreaker.whole(kind), placed * shard, kind, hit)


## O miúdo de chão some: nada dele voa, barra quem anda ou deixa resto.
func _hit_low_plant(content: WildsChunkContent, key: int, index: int, hit: WildsFloraHit) -> void:
	var placed: Transform3D = _world_transform(content, key, index)

	if hit.burns(placed.origin) or hit.beats(placed, WildsFlora.kind_of(key)):
		_set_damage(content, key, index, Damage.GONE)


## Guarda o estrago e mostra (sem peça solta: quem chama joga as que quebraram).
func _set_damage(content: WildsChunkContent, key: int, index: int, damage: Damage) -> void:
	var coords: Vector2i = content.chunk().coords

	if not _damage_by_chunk.has(coords):
		_damage_by_chunk[coords] = {}

	_damage_by_chunk[coords][Vector2i(key, index)] = damage
	_show_damage(content, key, index, damage)


## Põe o estrago na cena: a planta sai do MultiMesh (ou fica amassada), o resto parado entra e o
## tronco ou a pedra para de barrar quem anda se não sobrou nada em pé.
func _show_damage(content: WildsChunkContent, key: int, index: int, damage: Damage) -> void:
	var placed: Transform3D = content.base_transform(key, index)
	var plant: Vector2i = Vector2i(key, index)
	var coords: Vector2i = content.chunk().coords
	var world: Vector3 = content.chunk().origin() + placed.origin
	var shift: float = 0.0

	if placed.basis == WildsChunkContent.NOTHING.basis:
		return

	if ground_height.is_valid():
		shift = ground_height.call(world) - streamer.height_at(world.x, world.z)

	if _shows_by_damage.has(damage):
		_shows_by_damage[damage].call(content, plant, placed)

	content.remnants.shift_plant(plant, shift)
	placed = (
		_lying_by_chunk[coords][plant]
		if damage == Damage.FELLED
		else _left_standing(damage, placed)
	)
	content.set_base(key, index, placed, shift)


func _show_stump(content: WildsChunkContent, plant: Vector2i, placed: Transform3D) -> void:
	var stump: Mesh = WildsFloraBreaker.stump(WildsFlora.kind_of(plant.x))

	content.remnants.add(plant, stump, placed * WildsFloraBreaker.stump_offset(), null)


func _show_charred(content: WildsChunkContent, plant: Vector2i, placed: Transform3D) -> void:
	var bark: Mesh = WildsFloraBreaker.bark(WildsFlora.kind_of(plant.x))

	content.remnants.add(plant, bark, placed, BreakablePiece.soot_material())


func _show_cut(content: WildsChunkContent, plant: Vector2i, placed: Transform3D) -> void:
	_cuts_by_chunk[content.chunk().coords][plant].stand_in(content, plant, placed)


## Sem nada em pé, o tronco ou a pedra para de barrar quem anda.
func _show_gone(content: WildsChunkContent, _plant: Vector2i, placed: Transform3D) -> void:
	content.remove_obstacle_at(Vector2(placed.origin.x, placed.origin.z))


## Como a planta fica no MultiMesh: amassada, ou fora dele (o resto parado é outro nó).
func _left_standing(damage: Damage, placed: Transform3D) -> Transform3D:
	return (
		WildsFloraBreaker.flattened(placed) if damage == Damage.FLAT else WildsChunkContent.NOTHING
	)


func _damage(content: WildsChunkContent, key: int, index: int) -> int:
	return damage_of(content.chunk().coords).get(Vector2i(key, index), -1)


func _world_transform(content: WildsChunkContent, key: int, index: int) -> Transform3D:
	var placed: Transform3D = content.base_transform(key, index)

	placed.origin += content.chunk().origin()

	return placed


func _on_chunk_unloaded(coords: Vector2i) -> void:
	_index_by_chunk.erase(coords)


## Pedaço que volta à cena (refeito da semente, com todas as plantas): o estrago guardado de novo.
func _on_chunk_loaded(chunk: WildsChunk, view: WildsChunkView) -> void:
	var damage: Dictionary = damage_of(chunk.coords)

	for plant: Vector2i in damage:
		_show_damage(view.content(), plant.x, plant.y, damage[plant])
