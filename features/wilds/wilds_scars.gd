class_name WildsScars
extends Node3D
## Deixa o mundo gerado ser cavado e queimado: abre um chão de cratera (WildsScar), fura só os
## pedaços embaixo (wilds_ground.tres com cutout_rects; os demais seguem opacos), afunda a colisão
## (WildsScarCollision), esconde a água (WildsCraterWater) e executa o trabalho em fatias
## (FrameJobs). Chões vizinhos se juntam; sarado sai; respeita WildsClearing.

## O fogo de todos os chões de cratera apagou (o som do fogo da magia para).
signal fire_died

const MAX_SCARS: int = 6
const JOB_BUDGET_USEC: int = 2000
## Folga (metros) em volta da pegada do talho para acertar as plantas: a altura entre amostras do
## chão é interpolada, então a amostra cavada mexe até uma célula do chão largo (2 m) para fora.
## Número do Claude, dono não escolheu (não muda o que se vê).
const TRENCH_PLANT_MARGIN: float = 3.0

@export var streamer: WildsStreamer
## Grama alta do mundo gerado (null sem ela).
var grass: WildsGrass
## Detalhe miúdo próximo ao jogador (null sem ele).
var clutter: WildsNearClutter

## Quem fica de fora do queimado e do fogo (a conjuradora) e a folga em volta, como no BlastGround.
var keep_clear_of: Node3D
var keep_clear_radius: float = 0.0
## As plantas em cima dos chões de cratera (WildsScarPlants): quem mexe no chão pede o acerto.
var plants: WildsScarPlants = WildsScarPlants.new(self)

var _scars: Array[WildsScar] = []
var _views: Dictionary[Vector2i, WildsChunkView] = {}
var _collision: WildsScarCollision = WildsScarCollision.new()
var _jobs: FrameJobs = FrameJobs.new()
## Chões que já saíram da cena: só são apagados com a fila vazia, porque ela ainda pode falar deles.
var _closed: Array[WildsScar] = []
## Fogos pedidos que ainda esperam a cratera na fila (contam como acesos para a magia).
var _pending_fires: int = 0
## Os chões das explosões que devem vir.
var _drafts: WildsScarDrafts = WildsScarDrafts.new(self)
var _is_warm: bool = false
var _marks: WildsSpellMarks = WildsSpellMarks.new()


func _ready() -> void:
	add_to_group(&"blast_ground")
	add_to_group(&"fire_grid")
	add_to_group(Destruction.RESTORABLE_GROUP)
	streamer.breakables.harm.ground_height = height_at
	streamer.chunk_loaded.connect(_on_chunk_loaded)
	streamer.chunk_unloaded.connect(_on_chunk_unloaded)
	_marks.scars = self
	add_child(_marks)
	_update_cutouts()
	WildsGroundCutouts.show_town(town())
	set_process(false)


func _process(delta: float) -> void:
	_jobs.run(FrameJobs.share_of(JOB_BUDGET_USEC, delta))
	plants.retry_late()

	if _jobs.is_empty() and not _jobs.is_held():
		_free_closed()
		set_process(false)


func _exit_tree() -> void:
	_drafts.clear()
	_jobs.clear()
	_free_closed()
	WildsGroundCutouts.clear()
	WildsCraterWater.clear()


## Uma explosão assim deve vir de caster: o chão dela já vai ficando pronto, depois do estrago que
## ainda está na fila.
func foresee_blast(center: Vector3, fireball: float, caster: Node3D) -> void:
	push(_drafts.add.bind(center, fireball, caster))


## A explosão vai cair em center (o raio de lava está descendo): já abre o chão do tamanho dela.
func prepare_blast(world_center: Vector3, fireball: float) -> void:
	var scar: WildsScar = _scar_for(world_center, fireball)

	if scar != null and _is_placed(scar):
		scar.fire.expect_fire()


## A explosão cava aqui: acha ou abre o chão de cratera do tamanho dela e põe a cratera na fila.
func dig_crater(world_center: Vector3, radius: float, depth: float) -> void:
	var scar: WildsScar = _scar_for(world_center, radius / ExplosionSpell.CRATER_SHARE)
	var fitted: float = WildsTownEdge.fit_crater(town(), world_center, radius)

	if scar == null or fitted == 0.0:
		return

	WildsCraterWater.add(world_center, fitted * BlastGround.RIM_REACH)

	if scar.draft != null and scar.draft.digs(fitted, depth):
		_drafts.show(scar)
		plants.conform_soon(scar)

		return

	scar.forget_draft()
	scar.keep_clear(keep_clear_of, keep_clear_radius)

	for slice in WildsScarArea.slices_for(scar, fitted * BlastGround.RIM_REACH):
		push(_on_placed.bind(scar, scar.ground.dig_crater.bind(world_center, fitted, depth, slice)))

	plants.conform_soon(scar)


func scorch(world_center: Vector3, radius: float, amount: float) -> void:
	var scar: WildsScar = _scar_at(world_center)

	if scar == null:
		return

	# O queimado da explosão prevista veio com a cratera dela.
	if scar.draft != null and scar.draft.scorches(radius):
		_drafts.spend(scar)

		return

	scar.forget_draft()
	scar.keep_clear(keep_clear_of, keep_clear_radius)

	for slice in WildsScarArea.slices_for(scar, radius):
		push(_on_placed.bind(scar, scar.ground.scorch.bind(world_center, radius, amount, slice)))

	plants.conform_soon(scar)
	_drafts.renew()


## O trecho impact do corte whole abre o talho dele na encosta (WildsScarGround.cut_trench), no
## chão de cratera que já cobre a lâmina (aberto antes com prepare_blast).
func cut_trench(impact: Impact, whole: Impact) -> void:
	var scar: WildsScar = _scar_at(impact.origin)

	if scar == null:
		return

	scar.forget_draft()
	scar.ground.water_level = streamer.water_level_at

	for slice in WildsScarArea.slices_under(scar, CutTrench.footprint(impact)):
		push(_on_placed.bind(scar, scar.ground.cut_trench.bind(impact, whole, slice)))

	plants.conform_soon(scar, CutTrench.footprint(impact).grow(TRENCH_PLANT_MARGIN))


## Acende o fogo do chão de cratera em center depois da cratera e do queimado que estão na fila.
func ignite(world_center: Vector3, radius: float, is_queued: bool = false) -> void:
	var scar: WildsScar = _scar_at(world_center)

	if scar == null:
		return

	scar.keep_clear(keep_clear_of, keep_clear_radius)
	_pending_fires += 1
	push(_light_fire.bind(scar, world_center, radius, is_queued))


## Há mundo gerado carregado embaixo do ponto (fora da pegada das cenas fixas)?
func covers(world_point: Vector3) -> bool:
	return (
		streamer.chunk_at(world_point.x, world_point.z) != null
		and not WildsTownEdge.contains(town(), Vector2(world_point.x, world_point.z))
	)


## Um estouro pequeno em center abre (ou junta) um chão pequeno? Na beira da cratera de uma explosão
## cheia ele refaria as centenas de metros dela.
func opens_small(center: Vector3, fireball: float) -> bool:
	var needed: Rect2 = WildsScarArea.covering(center, fireball)
	var joined: Rect2 = WildsScarArea.joining(WildsScarArea.touching(_scars, needed), needed)

	return joined.size.x <= WildsScar.FINE_SIDE


## Altura do chão (y do mundo) embaixo do ponto, com a cratera que houver ali.
func height_at(world_point: Vector3) -> float:
	var scar: WildsScar = _scar_at(world_point)

	if scar != null and _is_placed(scar):
		return scar.ground.height_at(world_point)

	return streamer.height_at(world_point.x, world_point.z)


func burning_cell_count() -> int:
	var burning: int = _pending_fires

	for scar in _scars:
		burning += scar.fires.burning_cell_count()

	return burning


## Faz agora tudo o que está na fila (teste, medida).
func flush_jobs() -> void:
	_jobs.flush()

	while plants.retry_late():
		_jobs.flush()


## Fecha todos os chões de cratera agora e esquece o que ainda ia ser cavado e aceso.
func restore() -> void:
	_drafts.clear()
	_jobs.clear()
	plants.clear()
	_pending_fires = 0

	for scar in _scars.duplicate():
		_close_scar(scar)

	WildsCraterWater.clear()
	_report_if_fire_died()


## O quadrado do chão novo que a explosão abre; vazio se ela não abre nenhum.
func area_to_open(center: Vector3, fireball: float) -> Rect2:
	if _is_fixed_ground_at(center):
		return Rect2()

	return WildsScarArea.to_open(_scars, center, fireball)


## Um chão de cratera em area, ainda fora da cena; null sem pedaço embaixo dele todo.
func make_scar(area: Rect2) -> WildsScar:
	var scar: WildsScar = WildsScar.create(area, _views, town()) if area.has_area() else null

	if scar != null:
		scar.stay_out_of(town())

	return scar


## Joga fora um chão que nem entrou na cena, quando a thread task acabar a conta dele.
func discard(scar: WildsScar, task: int) -> void:
	_jobs.hold_for(task)
	_closed.append(scar)
	set_process(true)


## A vista do pedaço carregado em coords (null sem ele).
func view_at(coords: Vector2i) -> WildsChunkView:
	return _views.get(coords)


func town() -> WildsClearing:
	return streamer.terrain.clearing if streamer.terrain else null


func scars() -> Array[WildsScar]:
	return _scars


## Os furos que o chão dos pedaços tem agora (WildsGroundCutouts.of).
func cutouts() -> PackedVector4Array:
	return WildsGroundCutouts.of(_placed_scars())


## Chão de cratera que já cobre a explosão inteira, um novo juntando os que ela encosta, ou null
## (sem pedaço embaixo, na pegada de uma cena fixa ou num chão fixo, como o do campo de ruínas).
func _scar_for(center: Vector3, fireball: float) -> WildsScar:
	var area: Rect2 = area_to_open(center, fireball)
	var replaced: Array[WildsScar] = WildsScarArea.touching(_scars, area)
	var draft: WildsScarDraft = _drafts.take(center, fireball)
	var scar: WildsScar = draft.scar if draft != null else make_scar(area)

	if scar == null:
		return null if _is_fixed_ground_at(center) else _scar_at(center)

	scar.draft = draft
	# ponytail: o quadrado juntado pode pegar só parte de um terceiro chão; o estrago dele fora
	# do quadrado se perde. Raro (explosões fortes coladas); resolver crescendo até fechar.
	_open_scar(
		scar, replaced, draft.task if draft != null else OwnThreads.start(scar.ground.prepare)
	)

	return scar


## O chão novo já vale para as ordens seguintes; pôr na cena e pegar cada pedaço vão na fila, depois
## que a thread task fizer as contas dele.
func _open_scar(scar: WildsScar, replaced: Array[WildsScar], task: int) -> void:
	var under: Array[Vector2i] = _chunks_under(scar.rect)

	_jobs.hold_for(task)
	_jobs.hold_for(scar.ground.adopt_ahead(replaced.filter(_is_placed), task))
	_scars.append(scar)
	scar.last_damage_msec = Time.get_ticks_msec()
	push(_place_scar.bind(scar, replaced))

	# As plantas antes da colisão, que afunda um pedaço por quadro: as threads contam enquanto
	# isso, e o estouro (0,4 s depois de soltar) já acha todas contadas para ele.
	for coords in under:
		push(plants.track.bind(scar, coords))

	for coords in under:
		push(_sink_chunk.bind(scar, coords))


func _place_scar(scar: WildsScar, replaced: Array[WildsScar]) -> void:
	var placed: Array[WildsScar] = replaced.filter(_is_placed)

	if not _scars.has(scar):
		return

	add_child(scar)

	# Chão de explosão prevista: o fogo dela vem no estouro, daqui a um instante.
	if scar.draft != null:
		scar.fire.expect_fire()

	scar.ground.adopt_damage_of(placed)

	for old in placed:
		scar.fires.adopt(old.fires)
		_close_scar(old, scar)

	if grass:
		grass.lay_on_ground(scar.rect, scar.ground)

	if clutter:
		clutter.exclude_scar(scar.rect)

	scar.healed.connect(_close_scar, CONNECT_DEFERRED)
	scar.fires.follow(streamer.breakables, _report_if_fire_died)
	_make_room(scar)
	_update_cutouts()

	for coords in _chunks_under(scar.rect):
		_views[coords].show_scar(scar)


## Afunda a colisão do pedaço que acabou de entrar debaixo do chão e entrega as plantas dele.
func _settle_chunk(scar: WildsScar, coords: Vector2i) -> void:
	_sink_chunk(scar, coords)
	push(plants.track.bind(scar, coords))


func _sink_chunk(scar: WildsScar, coords: Vector2i) -> void:
	if _is_placed(scar) and _views.has(coords):
		_resink_chunk(_views[coords])


## Tira o chão de cratera (sarou, foi juntado ou cedeu o lugar): plantas, colisão e chão voltam.
## Juntado em cover, a colisão debaixo dele fica para _settle_chunk, um pedaço por vez.
func _close_scar(scar: WildsScar, cover: WildsScar = null) -> void:
	var was_placed: bool = _is_placed(scar)

	_scars.erase(scar)
	_closed.append(scar)
	set_process(true)

	if not was_placed:
		return

	if grass:
		grass.lift_off_ground(scar.rect)

	if clutter:
		clutter.restore_scar(scar.rect)

	# O chão que cobre este todo já leva cada planta de onde está (metade do tranco da troca).
	if cover == null or cover.draft != null or not cover.rect.encloses(scar.rect):
		scar.restore_flora()

	scar.fires.restore()
	WildsCraterWater.remove_inside(scar.rect)
	remove_child(scar)
	_update_cutouts()

	for coords in _chunks_under(scar.rect):
		if cover == null or not _views[coords].chunk.area().intersects(cover.rect):
			_resink_chunk(_views[coords])


func _free_closed() -> void:
	while not _closed.is_empty():
		_closed.pop_back().queue_free()


## Passou do teto: sai o chão quieto há mais tempo (nunca o que acabou de abrir).
func _make_room(opened: WildsScar) -> void:
	var placed: Array[WildsScar] = _placed_scars()

	if placed.size() > MAX_SCARS:
		_close_scar(WildsScar.quietest_of(placed, opened))


## Uma parte do estrago (job) no chão de cratera, se ele ainda estiver na cena.
func _on_placed(scar: WildsScar, job: Callable) -> void:
	if _is_placed(scar):
		job.call()


func _light_fire(scar: WildsScar, center: Vector3, radius: float, is_queued: bool = false) -> void:
	_pending_fires -= 1

	if _is_placed(scar):
		var grid: FireGrid = scar.fires.for_radius(radius)

		if is_queued:
			grid.queue_ignite(center, radius)
		else:
			grid.ignite(center, radius)

	_report_if_fire_died()


func _report_if_fire_died() -> void:
	if burning_cell_count() == 0:
		fire_died.emit()


## Põe job no fim da fila.
func push(job: Callable) -> void:
	_jobs.push(job)
	set_process(true)


func _is_placed(scar: WildsScar) -> bool:
	return is_instance_valid(scar) and scar.get_parent() == self


## O chão mais novo que tem o ponto (um chão juntado entra depois dos que ele vai substituir).
func _scar_at(world_point: Vector3) -> WildsScar:
	for index in range(_scars.size() - 1, -1, -1):
		if _scars[index].rect.has_point(Vector2(world_point.x, world_point.z)):
			return _scars[index]

	return null


func _is_fixed_ground_at(world_point: Vector3) -> bool:
	if WildsTownEdge.contains(town(), Vector2(world_point.x, world_point.z)):
		return true

	for ground in get_tree().get_nodes_in_group(&"blast_ground"):
		if ground is BlastGround and ground.covers(world_point):
			return true

	return false


func _update_cutouts() -> void:
	WildsGroundCutouts.show(_placed_scars())


func _placed_scars() -> Array[WildsScar]:
	return _scars.filter(_is_placed)


## Refaz a colisão do pedaço: a original, afundada debaixo de cada chão de cratera posto na cena.
func _resink_chunk(view: WildsChunkView) -> void:
	var rects: Array[Rect2] = []
	var area: Rect2 = view.chunk.area()
	var over: WildsScar = null

	for scar in _scars.filter(_is_placed):
		rects.append(scar.rect)
		over = scar if over == null and area.intersects(scar.rect) else over

	_collision.sink(view, rects, town())
	view.show_scar(over)


func _chunks_under(area: Rect2) -> Array[Vector2i]:
	var under: Array[Vector2i] = []

	for coords in _views:
		if _views[coords].chunk.area().intersects(area):
			under.append(coords)

	return under


func _on_chunk_loaded(chunk: WildsChunk, view: WildsChunkView) -> void:
	if not _is_warm and is_instance_valid(streamer.focus):
		_is_warm = true
		WildsScar.prewarm_under(streamer.focus, self)

	_views[chunk.coords] = view
	_collision.forget(chunk.coords)

	for scar in WildsScarArea.touching(_scars, chunk.area()):
		push(_settle_chunk.bind(scar, chunk.coords))


func _on_chunk_unloaded(coords: Vector2i) -> void:
	_views.erase(coords)
	_collision.forget(coords)

	for scar in _scars:
		scar.forget_flora(coords)
