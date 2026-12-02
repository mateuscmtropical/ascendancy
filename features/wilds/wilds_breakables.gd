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
## Só vira peça física (BreakablePiece) o que quebrou, na hora. O estrago fica guardado por planta
## (pedaço, chave de chunk.flora, índice) aqui, que vive com o mundo: pedaço que volta à cena
## recebe tocos, troncos queimados, moitas amassadas e buracos de novo (chunk.flora já sem elas).

enum Damage { STUMP, CHARRED, FLAT, GONE }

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
const FRUIT_COUNT: int = 5
const FRUIT_HEIGHT: Vector2 = Vector2(1.8, 3.2)
const FRUIT_SPREAD: float = 1.6
const FLOATS: int = WildsChunk.TRANSFORM_FLOATS
const JOB_BUDGET_USEC: int = 3000
## Fuligem do que o fogo lança (inteira, a copa vira uma mancha preta).
const THROWN_SCORCH: float = 0.5
## Giro (rad/s) com que o que quebrou tomba.
const TOPPLE_SPIN: float = 1.6
## Até onde, do meio de uma célula de fogo que acende, a chama pega nas plantas (metros).
const SPREAD_BURN_REACH: float = 1.5
## Árvores queimadas que seguem em chamas ao mesmo tempo e por quanto tempo (s, mínimo e máximo).
const MAX_TREE_FIRES: int = 24
const TREE_FIRE_SECONDS: Vector2 = Vector2(10.0, 22.0)
const ORIGIN_X: int = 3
const ORIGIN_Z: int = 11
const HIDDEN: Transform3D = Transform3D(
	Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO), Vector3.ZERO
)

@export var streamer: WildsStreamer

## Pedaço -> Vector2i(chave de chunk.flora, índice da planta) -> Damage.
var _damage_by_chunk: Dictionary[Vector2i, Dictionary] = {}
var _random: RandomNumberGenerator = RandomNumberGenerator.new()
var _index_by_chunk: Dictionary[Vector2i, WildsFloraIndex] = {}
var _unprepared_kinds: Array = WildsFlora.Kind.values()
var _jobs: FrameJobs = FrameJobs.new()
var _tree_fires: int = 0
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
}


func _ready() -> void:
	add_to_group(Destruction.WORLD_IMPACT_GROUP)
	streamer.chunk_loaded.connect(_on_chunk_loaded)
	streamer.chunk_unloaded.connect(_on_chunk_unloaded)


## O estrago de um golpe vai um pedaço por vez (centenas de plantas num estouro), no orçamento de
## JOB_BUDGET_USEC por quadro; sem fila, uma espécie por quadro fica pronta para quebrar (a
## primeira quebra de cada uma não engasga).
func _process(_delta: float) -> void:
	if not _jobs.is_empty():
		_jobs.run(JOB_BUDGET_USEC)
	elif not _unprepared_kinds.is_empty():
		WildsFloraBreaker.prepare(_unprepared_kinds.pop_back())

	set_process(not _jobs.is_empty() or not _unprepared_kinds.is_empty())


## Um golpe ou magia chegou (Destruction.strike): cada planta no alcance reage.
func take_world_impact(impact: Impact, context: Node3D) -> void:
	var fire_reach: float = _fire_reach_of(impact, context)

	_queue_hit(WildsFloraHit.new(impact, fire_reach), maxf(impact.radius, fire_reach))


## O fogo que corre no chão (célula da grade de um chão de cratera acendendo) queima o que está em
## pé em cima dela: a árvore vira tronco preto em chamas, a moita some (verde em chão preto, não).
func burn_at(world_point: Vector3) -> void:
	var flames: Impact = Impact.new(world_point, Vector3.DOWN, SPREAD_BURN_REACH, 0.0)

	var hit: WildsFloraHit = WildsFloraHit.new(flames, SPREAD_BURN_REACH)
	var area: Rect2 = _reach_area(flames, SPREAD_BURN_REACH)

	for view in streamer.views_in(area):
		_jobs.push(_burn_plants.bind(view, hit, area))

	set_process(true)


func _queue_hit(hit: WildsFloraHit, reach: float) -> void:
	var area: Rect2 = _reach_area(hit.impact, reach)

	for view in streamer.views_in(area):
		_jobs.push(_hit_chunk.bind(view, hit, reach, area))

	set_process(true)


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


## As plantas do pedaço (se ele ainda está na cena) que o golpe alcança.
func _hit_chunk(view: WildsChunkView, hit: WildsFloraHit, reach: float, area: Rect2) -> void:
	var content: WildsChunkContent = view.content() if is_instance_valid(view) else null
	var chunk: WildsChunk = content.chunk() if content else null
	var corner: Vector2 = Vector2(chunk.coords) * WildsChunk.SIZE if chunk else Vector2.ZERO

	if chunk == null:
		return

	for key: int in chunk.flora.keys():
		if _cell_is_near(key, corner, area):
			_hit_group(content, key, hit, reach)


## As plantas do pedaço encostadas numa célula de fogo que acendeu.
func _burn_plants(view: WildsChunkView, hit: WildsFloraHit, area: Rect2) -> void:
	var content: WildsChunkContent = view.content() if is_instance_valid(view) else null
	var chunk: WildsChunk = content.chunk() if content else null

	if chunk == null:
		return

	if not _index_by_chunk.has(chunk.coords):
		_index_by_chunk[chunk.coords] = WildsFloraIndex.new(chunk)

	for plant in _index_by_chunk[chunk.coords].plants_near(area):
		var placed: Vector3 = _world_transform(content, plant.x, plant.y).origin

		if hit.reaches(Vector2(placed.x, placed.z), SPREAD_BURN_REACH):
			_hit_plant(content, plant.x, plant.y, hit)


@warning_ignore("integer_division")
func _hit_group(content: WildsChunkContent, key: int, hit: WildsFloraHit, reach: float) -> void:
	var buffer: PackedFloat32Array = content.chunk().flora[key]
	var corner: Vector2 = Vector2(content.chunk().coords) * WildsChunk.SIZE

	for index in buffer.size() / FLOATS:
		var offset: int = index * FLOATS
		var spot: Vector2 = corner + Vector2(buffer[offset + ORIGIN_X], buffer[offset + ORIGIN_Z])

		if hit.reaches(spot, reach):
			_hit_plant(content, key, index, hit)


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

	_sort_handlers[WildsFloraBreaker.sort_of(kind)].call(content, key, index, hit)


func _hit_tree(content: WildsChunkContent, key: int, index: int, hit: WildsFloraHit) -> void:
	var placed: Transform3D = _world_transform(content, key, index)
	var kind: WildsFlora.Kind = WildsFlora.kind_of(key)
	var energy: float = hit.energy_on(placed, _height_of(kind, placed))
	var resistance: float = RESISTANCE_BY_SORT[WildsFloraBreaker.Sort.TREE]
	var is_uprooted: bool = energy > resistance * UPROOT_SHARE and not hit.impact.is_cut()

	if energy <= resistance and not hit.burns(placed.origin):
		return

	if energy <= resistance:
		_set_damage(content, key, index, Damage.CHARRED)
		_keep_burning(self, placed, kind, hit)

		return

	_set_damage(content, key, index, Damage.GONE if is_uprooted else Damage.STUMP)
	_throw_tree(placed, kind, hit)
	_drop_fruit(placed, kind)


## A árvore quebrada voa e tomba; no fogo da magia a copa queima na hora e só o tronco preto e em
## chamas voa (copa verde inteira no fundo da cratera parecia árvore que sobreviveu).
func _throw_tree(placed: Transform3D, kind: WildsFlora.Kind, hit: WildsFloraHit) -> void:
	var is_burning: bool = hit.burns(placed.origin)
	var mesh: Mesh = WildsFloraBreaker.bark(kind) if is_burning else WildsFloraBreaker.whole(kind)
	var piece: BreakablePiece = _throw(mesh, placed, kind, hit)

	if is_burning:
		piece.scorch(1.0)

	_keep_burning(piece, placed, kind, hit)


func _hit_shrub(content: WildsChunkContent, key: int, index: int, hit: WildsFloraHit) -> void:
	var placed: Transform3D = _world_transform(content, key, index)
	var kind: WildsFlora.Kind = WildsFlora.kind_of(key)
	var energy: float = hit.energy_on(placed, _height_of(kind, placed))
	var is_strong: bool = energy > RESISTANCE_BY_SORT[WildsFloraBreaker.Sort.SHRUB]
	var is_untouched: bool = _damage(content, key, index) < 0

	if hit.burns(placed.origin):
		_set_damage(content, key, index, Damage.GONE)
	elif is_strong and is_untouched:
		_set_damage(content, key, index, Damage.FLAT)
		_cut_top_off(placed, kind, hit)


## No corte o topo da moita voa (o resto fica amassado): o modelo achatado, na altura do corte.
func _cut_top_off(placed: Transform3D, kind: WildsFlora.Kind, hit: WildsFloraHit) -> void:
	var height: float = _height_of(kind, placed)
	var top: Transform3D = Transform3D(
		placed.basis * Basis.from_scale(SHRUB_TOP_SCALE),
		placed.origin + Vector3.UP * height * (1.0 - SHRUB_TOP_SCALE.y)
	)

	if not hit.impact.is_cut():
		return

	_throw(WildsFloraBreaker.whole(kind), top, kind, hit)
	_drop_fruit(placed, kind)


func _hit_stone(content: WildsChunkContent, key: int, index: int, hit: WildsFloraHit) -> void:
	var placed: Transform3D = _world_transform(content, key, index)
	var kind: WildsFlora.Kind = WildsFlora.kind_of(key)
	var energy: float = hit.energy_on(placed, _height_of(kind, placed))

	if energy <= RESISTANCE_BY_SORT[WildsFloraBreaker.Sort.STONE]:
		return

	_set_damage(content, key, index, Damage.GONE)

	for shard: Transform3D in WildsFloraBreaker.shards(kind):
		_throw(WildsFloraBreaker.whole(kind), placed * shard, kind, hit)


func _hit_low(content: WildsChunkContent, key: int, index: int, hit: WildsFloraHit) -> void:
	var placed: Transform3D = _world_transform(content, key, index)
	var kind: WildsFlora.Kind = WildsFlora.kind_of(key)
	var energy: float = hit.energy_on(placed, _height_of(kind, placed))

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


## Peça solta da planta (malha do modelo em placed, do mundo) jogada pelo golpe; fogo deixa preta.
func _throw(
	mesh: Mesh, placed: Transform3D, kind: WildsFlora.Kind, hit: WildsFloraHit
) -> BreakablePiece:
	var substance: Destruction.Substance = WildsFloraBreaker.SUBSTANCE_BY_SORT[
		WildsFloraBreaker.sort_of(kind)
	]
	var piece: BreakablePiece = WildsFloraBreaker.make_piece(mesh, placed, substance, self)
	var center: Vector3 = piece.global_transform * piece.local_bounds().get_center()
	var velocity: Vector3 = hit.fling_velocity(
		center, hit.energy_on(placed, _height_of(kind, placed))
	)

	piece.break_free()
	piece.linear_velocity = velocity
	# Tomba para onde voa: o topo vai na frente.
	piece.angular_velocity = (
		Vector3.UP.cross(Vector3(velocity.x, 0.0, velocity.z).normalized()) * (TOPPLE_SPIN)
	)

	if hit.burns(placed.origin):
		piece.scorch(THROWN_SCORCH)

	return piece


## Árvore no fogo da magia (de pé, queimada, ou voando e caída) segue em chamas por um tempo,
## presa a parent (este nó ou a peça solta); no máximo MAX_TREE_FIRES de uma vez.
func _keep_burning(
	parent: Node3D, placed: Transform3D, kind: WildsFlora.Kind, hit: WildsFloraHit
) -> void:
	var seconds: float = 0.0
	var fire: WildsTreeFire = null

	if not hit.burns(placed.origin) or _tree_fires >= MAX_TREE_FIRES:
		return

	_random.seed = hash(placed.origin)
	seconds = _random.randf_range(TREE_FIRE_SECONDS.x, TREE_FIRE_SECONDS.y)
	fire = WildsTreeFire.light(parent, placed.origin, _height_of(kind, placed), seconds)
	_tree_fires += 1
	fire.tree_exited.connect(func() -> void: _tree_fires -= 1)


## A fruta da árvore ou moita que quebrou cai solta em volta da copa.
func _drop_fruit(placed: Transform3D, kind: WildsFlora.Kind) -> void:
	var fruit_mesh: Mesh = WildsFloraBreaker.fruit(kind)
	var height: Vector2 = FRUIT_HEIGHT * placed.basis.get_scale().y

	if fruit_mesh == null:
		return

	_random.seed = hash(placed.origin)

	for fruit in FRUIT_COUNT:
		var offset: Vector3 = Vector3(
			_random.randf_range(-FRUIT_SPREAD, FRUIT_SPREAD),
			_random.randf_range(height.x, height.y),
			_random.randf_range(-FRUIT_SPREAD, FRUIT_SPREAD)
		)
		var spot: Transform3D = Transform3D(Basis.IDENTITY, placed.origin + offset)

		(
			WildsFloraBreaker
			. make_piece(fruit_mesh, spot, Destruction.Substance.WOOD, self)
			. break_free()
		)


## Altura da planta em placed (o modelo inteiro, com a escala dela).
func _height_of(kind: WildsFlora.Kind, placed: Transform3D) -> float:
	return WildsFloraBreaker.whole(kind).get_aabb().end.y * placed.basis.get_scale().y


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
