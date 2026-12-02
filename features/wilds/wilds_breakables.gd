class_name WildsBreakables
extends Node3D
## Deixa as plantas e pedras do mundo gerado quebrarem com golpe e magia como os pedaços da cidade.
## Fica no grupo Destruction.WORLD_IMPACT_GROUP: Destruction.strike passa cada impacto para cá, e
## cada planta dos pedaços carregados que ele alcança reage pela energia que chega nela
## (WildsFloraBreaker diz o tipo e guarda as malhas, uma espécie por quadro no começo):
## - árvore: quebra no toco e a copa tomba (perto demais sai inteira, arrancada; fruta cai);
##   magia de fogo que não quebra deixa o tronco pelado e preto;
## - moita: pancada amassa (no corte o topo voa); fogo queima;
## - pedra e pináculo: estouram em cacos;
## - miúdo de chão (relva, flor, seixo): some no corte e no fogo.
## Na magia de explosão o que acontece depende do anel (BlastZones): no meio tudo evapora, depois a
## árvore voa em chamas, depois só tomba para longe do centro (WildsTreeFalls) e além só balança.
## Só vira peça física (BreakablePiece) o que quebrou, na hora. O estrago fica guardado por planta
## (pedaço, chave de chunk.flora, índice) aqui, que vive com o mundo: pedaço que volta à cena
## recebe tocos, troncos queimados, moitas amassadas e buracos de novo (chunk.flora já sem elas).

enum Damage { STUMP, CHARRED, FLAT, GONE, FELLED }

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
## A moita amassada fica com esta escala (deitada e espalhada).
const FLAT_SCALE: Vector3 = Vector3(1.25, 0.3, 1.25)
## O topo cortado da moita: o modelo achatado assim, posto no alto dela.
const SHRUB_TOP_SCALE: Vector3 = Vector3(1.0, 0.55, 1.0)
const FLOATS: int = WildsChunk.TRANSFORM_FLOATS
const JOB_BUDGET_USEC: int = 3000
## Até onde, do meio de uma célula de fogo que acende, a chama pega nas plantas (metros).
const SPREAD_BURN_REACH: float = 1.5
const ORIGIN_X: int = 3
const ORIGIN_Z: int = 11
const HIDDEN: Transform3D = Transform3D(
	Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO), Vector3.ZERO
)

@export var streamer: WildsStreamer

## Pedaço -> Vector2i(chave de chunk.flora, índice da planta) -> Damage.
var _damage_by_chunk: Dictionary[Vector2i, Dictionary] = {}
var _index_by_chunk: Dictionary[Vector2i, WildsFloraIndex] = {}
var _unprepared_kinds: Array = WildsFlora.Kind.values()
## Pedaço -> Vector2i(chave, índice) -> Transform3D (no pedaço) da árvore deitada (Damage.FELLED).
var _lying_by_chunk: Dictionary[Vector2i, Dictionary] = {}
var _jobs: FrameJobs = FrameJobs.new()
var _debris: WildsFloraDebris = WildsFloraDebris.new()
var _falls: WildsTreeFalls = WildsTreeFalls.new()
var _sort_handlers: Dictionary[WildsFloraBreaker.Sort, Callable] = {
	WildsFloraBreaker.Sort.TREE: _hit_tree,
	WildsFloraBreaker.Sort.SHRUB: _hit_shrub,
	WildsFloraBreaker.Sort.STONE: _hit_stone,
	WildsFloraBreaker.Sort.LOW: _hit_low,
}
var _shows_by_damage: Dictionary[Damage, Callable] = {
	Damage.STUMP: _show_stump,
	Damage.CHARRED: _show_charred,
	Damage.FLAT: _show_flat,
	Damage.GONE: _show_gone,
	Damage.FELLED: _show_gone,
}


func _ready() -> void:
	add_to_group(Destruction.WORLD_IMPACT_GROUP)
	_debris.name = "Debris"
	add_child(_debris)
	_falls.name = "TreeFalls"
	add_child(_falls)
	streamer.chunk_loaded.connect(_on_chunk_loaded)
	streamer.chunk_unloaded.connect(_on_chunk_unloaded)


## O estrago de um golpe vai em tarefas curtas no orçamento de JOB_BUDGET_USEC por quadro: primeiro
## acha o que ele alcança, uma espécie por vez, e depois quebra do centro para fora, uma árvore,
## moita ou pedra por vez (viram peça física: num estouro são centenas). Sem fila, uma espécie por
## quadro fica pronta para quebrar (a primeira quebra de cada uma não engasga).
func _process(_delta: float) -> void:
	if not _jobs.is_empty():
		_jobs.run(JOB_BUDGET_USEC)
	elif not _unprepared_kinds.is_empty():
		WildsFloraBreaker.prepare(_unprepared_kinds.pop_back())

	set_process(not _jobs.is_empty() or not _unprepared_kinds.is_empty())


## Um golpe ou magia chegou (Destruction.strike): cada planta no alcance reage.
func take_world_impact(impact: Impact, context: Node3D) -> void:
	var hit: WildsFloraHit = WildsFloraHit.new(impact, _fire_reach_of(impact, context))

	if context is ExplosionSpell:
		hit.blast_radius = ExplosionEffect.blast_radius_of(impact.energy)

	_queue_hit(hit, hit.standing_reach())


## O fogo que corre no chão (célula da grade de um chão de cratera acendendo) queima o que está em
## pé em cima dela: a árvore vira tronco preto em chamas, a moita some (verde em chão preto, não).
func burn_at(world_point: Vector3, fire_cell: float = 1.0) -> void:
	var reach: float = SPREAD_BURN_REACH * fire_cell
	var flames: Impact = Impact.new(world_point, Vector3.DOWN, reach, 0.0)
	var hit: WildsFloraHit = WildsFloraHit.new(flames, reach)
	var area: Rect2 = _reach_area(flames, reach)

	for view in streamer.views_in(area):
		_jobs.push(_burn_plants.bind(view, hit, area))

	set_process(true)


func _queue_hit(hit: WildsFloraHit, reach: float) -> void:
	var area: Rect2 = _reach_area(hit.impact, reach)

	for view in streamer.views_in(area):
		_jobs.push(_hit_chunk.bind(view, hit, reach))

	# Vai duas vezes para o fim da fila: depois dos pedaços e depois das espécies que eles puserem.
	_jobs.push(_jobs.push.bind(_break_outward.bind(hit)))
	set_process(true)


## O pé da árvore em pé mais alta até uns reach metros de point; Vector3.INF se não há nenhuma.
func tallest_tree_near(point: Vector3, reach: float) -> Vector3:
	var area: Rect2 = Rect2(point.x, point.z, 0.0, 0.0).grow(reach)
	var trees: Array[Vector4] = []
	var tallest: Vector4 = Vector4(INF, INF, INF, 0.0)

	for view in streamer.views_in(area):
		trees.append_array(_standing_trees(view.content(), area))

	for tree in trees:
		tallest = tree if tree.w > tallest.w else tallest

	return Vector3(tallest.x, tallest.y, tallest.z)


## Faz agora o estrago que ainda estava na fila (teste e medida).
func flush_jobs() -> void:
	_jobs.flush()


## Estrago guardado do pedaço (Vector2i(chave, índice) -> Damage).
func damage_of(coords: Vector2i) -> Dictionary:
	return _damage_by_chunk.get(coords, {})


## Até onde a magia de fogo queima as plantas (o fogo da explosão vai além do estouro).
func _fire_reach_of(impact: Impact, context: Node3D) -> float:
	if context is ExplosionSpell:
		return ExplosionEffect.blast_radius_of(impact.energy) * ExplosionSpell.FIRE_SHARE

	if context is Fireball:
		return impact.radius

	return 0.0


func _reach_area(impact: Impact, reach: float) -> Rect2:
	var start: Vector2 = Vector2(impact.origin.x, impact.origin.z)
	var finish: Vector3 = impact.origin + impact.direction * impact.length
	var area: Rect2 = Rect2(start, Vector2.ZERO).expand(Vector2(finish.x, finish.z))

	return area.grow(reach)


## Uma tarefa por espécie do pedaço (se ele ainda está na cena) que o golpe pode alcançar.
func _hit_chunk(view: WildsChunkView, hit: WildsFloraHit, reach: float) -> void:
	var low_area: Rect2 = _reach_area(hit.impact, hit.low_reach())
	var content: WildsChunkContent = view.content() if is_instance_valid(view) else null
	var chunk: WildsChunk = content.chunk() if content else null
	var corner: Vector2 = Vector2(chunk.coords) * WildsChunk.SIZE if chunk else Vector2.ZERO

	if chunk == null:
		return

	for key: int in chunk.flora.keys():
		if _cell_is_near(key, corner, low_area):
			_jobs.push(_hit_group.bind(view, key, hit, reach))


func _break_outward(hit: WildsFloraHit) -> void:
	for job in hit.jobs_outward():
		_jobs.push(job)


## As plantas do pedaço encostadas numa célula de fogo que acendeu.
func _burn_plants(view: WildsChunkView, hit: WildsFloraHit, area: Rect2) -> void:
	var content: WildsChunkContent = view.content() if is_instance_valid(view) else null
	var chunk: WildsChunk = content.chunk() if content else null

	if chunk == null:
		return

	for plant in _index_of(chunk).plants_near(area):
		var placed: Vector3 = _world_transform(content, plant.x, plant.y).origin

		if hit.reaches(Vector2(placed.x, placed.z), hit.impact.radius):
			_hit_plant(content, plant.x, plant.y, hit)


func _index_of(chunk: WildsChunk) -> WildsFloraIndex:
	if not _index_by_chunk.has(chunk.coords):
		_index_by_chunk[chunk.coords] = WildsFloraIndex.new(chunk)

	return _index_by_chunk[chunk.coords]


## Pé (x, y, z do mundo) e altura (w) de cada árvore inteira do pedaço dentro de area.
func _standing_trees(content: WildsChunkContent, area: Rect2) -> Array[Vector4]:
	var chunk: WildsChunk = content.chunk() if content else null
	var plants: Array[Vector2i] = []
	var trees: Array[Vector4] = []

	if chunk != null:
		plants = _index_of(chunk).plants_near(area)

	for plant in plants:
		var kind: WildsFlora.Kind = WildsFlora.kind_of(plant.x)
		var is_tree: bool = WildsFloraBreaker.sort_of(kind) == WildsFloraBreaker.Sort.TREE
		var placed: Transform3D = _world_transform(content, plant.x, plant.y)
		var foot: Vector3 = placed.origin

		if not is_tree or not area.has_point(Vector2(foot.x, foot.z)):
			continue

		if not damage_of(chunk.coords).has(plant):
			trees.append(Vector4(foot.x, foot.y, foot.z, WildsFloraDebris.height_of(kind, placed)))

	return trees


## Junta em hit o que ele alcança desta espécie, por anel (o miúdo do anel vai numa tarefa só).
@warning_ignore("integer_division")
func _hit_group(view: WildsChunkView, key: int, hit: WildsFloraHit, reach: float) -> void:
	var content: WildsChunkContent = view.content() if is_instance_valid(view) else null
	var chunk: WildsChunk = content.chunk() if content else null
	var buffer: PackedFloat32Array = chunk.flora[key] if chunk else PackedFloat32Array()
	var corner: Vector2 = Vector2(chunk.coords) * WildsChunk.SIZE if chunk else Vector2.ZERO
	var is_low: bool = (
		WildsFloraBreaker.sort_of(WildsFlora.kind_of(key)) == WildsFloraBreaker.Sort.LOW
	)
	var low_by_ring: Dictionary[int, Array] = {}
	var group_reach: float = minf(reach, hit.low_reach()) if is_low else reach

	for index in buffer.size() / FLOATS:
		var offset: int = index * FLOATS
		var spot: Vector2 = corner + Vector2(buffer[offset + ORIGIN_X], buffer[offset + ORIGIN_Z])

		if not hit.reaches(spot, group_reach):
			continue

		if is_low:
			low_by_ring.get_or_add(hit.ring_of(spot), []).append(index)
		else:
			hit.add_job(hit.ring_of(spot), _hit_plants.bind(view, key, [index], hit))

	for ring in low_by_ring:
		hit.add_low_job(ring, _hit_plants.bind(view, key, low_by_ring[ring], hit))


func _hit_plants(view: WildsChunkView, key: int, indices: Array, hit: WildsFloraHit) -> void:
	if not is_instance_valid(view):
		return

	for index: int in indices:
		_hit_plant(view.content(), key, index, hit)


## Miúdo de chão vem em células de 16 m: só as que o alcance encosta.
@warning_ignore("integer_division")
func _cell_is_near(key: int, corner: Vector2, reach_area: Rect2) -> bool:
	var cells: int = WildsFlora.GROUND_CELLS
	var cell_size: float = WildsChunk.SIZE / cells
	var cell: int = key / WildsFlora.Kind.size() - 1
	var area: Rect2 = Rect2(
		corner + Vector2(cell % cells, cell / cells) * cell_size, Vector2.ONE * cell_size
	)

	return cell < 0 or area.intersects(reach_area)


func _hit_plant(content: WildsChunkContent, key: int, index: int, hit: WildsFloraHit) -> void:
	var placed: Transform3D = content.base_transform(key, index)
	var kind: WildsFlora.Kind = WildsFlora.kind_of(key)

	if placed.basis == HIDDEN.basis:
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
	var is_uprooted: bool = (
		is_lying or (energy > resistance * UPROOT_SHARE and not hit.impact.is_cut())
	)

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

	_set_damage(content, key, index, Damage.GONE if is_uprooted else Damage.STUMP)
	_debris.throw_tree(placed, kind, hit)
	_debris.drop_fruit(placed, kind)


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
	_falls.start(content, plant, standing, lying, size.z)


func _hit_shrub(content: WildsChunkContent, key: int, index: int, hit: WildsFloraHit) -> void:
	var placed: Transform3D = _world_transform(content, key, index)
	var kind: WildsFlora.Kind = WildsFlora.kind_of(key)
	var energy: float = hit.energy_on(placed, WildsFloraDebris.height_of(kind, placed))
	var is_strong: bool = (
		energy > RESISTANCE_BY_SORT[WildsFloraBreaker.Sort.SHRUB] or hit.fells(placed.origin)
	)
	var is_untouched: bool = _damage(content, key, index) < 0

	if hit.burns(placed.origin):
		_set_damage(content, key, index, Damage.GONE)
	elif is_strong and is_untouched:
		_set_damage(content, key, index, Damage.FLAT)
		_cut_top_off(placed, kind, hit)


## No corte o topo da moita voa (o resto fica amassado): o modelo achatado, na altura do corte.
func _cut_top_off(placed: Transform3D, kind: WildsFlora.Kind, hit: WildsFloraHit) -> void:
	var height: float = WildsFloraDebris.height_of(kind, placed)
	var top: Transform3D = Transform3D(
		placed.basis * Basis.from_scale(SHRUB_TOP_SCALE),
		placed.origin + Vector3.UP * height * (1.0 - SHRUB_TOP_SCALE.y)
	)

	if not hit.impact.is_cut():
		return

	_debris.throw(WildsFloraBreaker.whole(kind), top, kind, hit)
	_debris.drop_fruit(placed, kind)


func _hit_stone(content: WildsChunkContent, key: int, index: int, hit: WildsFloraHit) -> void:
	var placed: Transform3D = _world_transform(content, key, index)
	var kind: WildsFlora.Kind = WildsFlora.kind_of(key)
	var energy: float = hit.energy_on(placed, WildsFloraDebris.height_of(kind, placed))

	if energy <= RESISTANCE_BY_SORT[WildsFloraBreaker.Sort.STONE]:
		return

	_set_damage(content, key, index, Damage.GONE)

	for shard: Transform3D in WildsFloraBreaker.shards(kind):
		_debris.throw(WildsFloraBreaker.whole(kind), placed * shard, kind, hit)


func _hit_low(content: WildsChunkContent, key: int, index: int, hit: WildsFloraHit) -> void:
	var placed: Transform3D = _world_transform(content, key, index)
	var kind: WildsFlora.Kind = WildsFlora.kind_of(key)
	var energy: float = hit.energy_on(placed, WildsFloraDebris.height_of(kind, placed))

	if hit.burns(placed.origin) or energy > RESISTANCE_BY_SORT[WildsFloraBreaker.Sort.LOW]:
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

	if placed.basis == HIDDEN.basis:
		return

	_shows_by_damage[damage].call(content, WildsFlora.kind_of(key), placed)

	if damage == Damage.FELLED:
		content.set_base(key, index, _lying_by_chunk[content.chunk().coords][Vector2i(key, index)])
	else:
		content.set_base(key, index, _left_standing(damage, placed))


func _show_stump(content: WildsChunkContent, kind: WildsFlora.Kind, placed: Transform3D) -> void:
	content.add_remnant(
		WildsFloraBreaker.stump(kind), placed * WildsFloraBreaker.stump_offset(), null
	)


func _show_charred(content: WildsChunkContent, kind: WildsFlora.Kind, placed: Transform3D) -> void:
	content.add_remnant(WildsFloraBreaker.bark(kind), placed, BreakablePiece.soot_material())


## Sem nada em pé, o tronco ou a pedra para de barrar quem anda.
func _show_gone(content: WildsChunkContent, _kind: WildsFlora.Kind, placed: Transform3D) -> void:
	content.remove_obstacle_at(Vector2(placed.origin.x, placed.origin.z))


func _show_flat(_content: WildsChunkContent, _kind: WildsFlora.Kind, _placed: Transform3D) -> void:
	pass


## Como a planta fica no MultiMesh: amassada, ou fora dele (o resto parado é outro nó).
func _left_standing(damage: Damage, placed: Transform3D) -> Transform3D:
	if damage != Damage.FLAT:
		return HIDDEN

	placed.basis = placed.basis * Basis.from_scale(FLAT_SCALE)

	return placed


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
