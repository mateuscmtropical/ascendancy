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
const PLANTS_PER_JOB: int = 300

@export var streamer: WildsStreamer
## Grama alta do mundo gerado (null sem ela).
var grass: WildsGrass
## Detalhe miúdo próximo ao jogador (null sem ele).
var clutter: WildsNearClutter

## Quem fica de fora do queimado e do fogo (a conjuradora) e a folga em volta, como no BlastGround.
var keep_clear_of: Node3D
var keep_clear_radius: float = 0.0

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
	streamer.breakables.ground_height = height_at
	streamer.chunk_loaded.connect(_on_chunk_loaded)
	streamer.chunk_unloaded.connect(_on_chunk_unloaded)
	_marks.scars = self
	add_child(_marks)
	_update_cutouts()
	WildsGroundCutouts.show_town(town())
	set_process(false)


func _process(_delta: float) -> void:
	_jobs.run(JOB_BUDGET_USEC)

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
	_push(_drafts.add.bind(center, fireball, caster))


## A explosão vai cair em center (o raio de lava está descendo): já abre o chão do tamanho dela.
func prepare_blast(world_center: Vector3, fireball: float) -> void:
	_scar_for(world_center, fireball)


## A explosão cava aqui: acha ou abre o chão de cratera do tamanho dela e põe a cratera na fila.
func dig_crater(world_center: Vector3, radius: float, depth: float) -> void:
	var scar: WildsScar = _scar_for(world_center, radius / ExplosionSpell.CRATER_SHARE)
	var fitted: float = WildsTownEdge.fit_crater(town(), world_center, radius)

	if scar == null or fitted == 0.0:
		return

	WildsCraterWater.add(world_center, fitted * BlastGround.RIM_REACH)

	if scar.draft != null and scar.draft.digs(fitted, depth):
		_show_draft(scar)
		_conform_soon(scar)

		return

	scar.draft = null
	scar.keep_clear(keep_clear_of, keep_clear_radius)

	for slice in WildsScarArea.slices_for(scar, fitted * BlastGround.RIM_REACH):
		_push(
			_on_placed.bind(scar, scar.ground.dig_crater.bind(world_center, fitted, depth, slice))
		)

	_conform_soon(scar)


func scorch(world_center: Vector3, radius: float, amount: float) -> void:
	var scar: WildsScar = _scar_at(world_center)

	if scar == null:
		return

	# O queimado da explosão prevista veio com a cratera dela.
	if scar.draft != null and scar.draft.scorches(radius):
		scar.draft = null

		return

	scar.draft = null
	scar.keep_clear(keep_clear_of, keep_clear_radius)

	for slice in WildsScarArea.slices_for(scar, radius):
		_push(_on_placed.bind(scar, scar.ground.scorch.bind(world_center, radius, amount, slice)))

	_conform_soon(scar)
	_drafts.renew()


## O trecho impact do corte whole abre o talho dele na encosta (WildsScarGround.cut_trench), no
## chão de cratera que já cobre a lâmina (aberto antes com prepare_blast).
func cut_trench(impact: Impact, whole: Impact) -> void:
	var scar: WildsScar = _scar_at(impact.origin)
	var reach: float = CutTrench.footprint(impact).size.length() / 2.0

	if scar == null:
		return

	scar.draft = null

	for slice in WildsScarArea.slices_for(scar, reach):
		_push(_on_placed.bind(scar, scar.ground.cut_trench.bind(impact, whole, slice)))

	_conform_soon(scar)


## Acende o fogo do chão de cratera em center depois da cratera e do queimado que estão na fila.
func ignite(world_center: Vector3, radius: float) -> void:
	var scar: WildsScar = _scar_at(world_center)

	if scar == null:
		return

	scar.keep_clear(keep_clear_of, keep_clear_radius)
	_pending_fires += 1
	_push(_light_fire.bind(scar, world_center, radius))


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
		burning += scar.fire.burning_cell_count()

	return burning


## Faz agora tudo o que está na fila (teste, medida).
func flush_jobs() -> void:
	_jobs.flush()


## Fecha todos os chões de cratera agora e esquece o que ainda ia ser cavado e aceso.
func restore() -> void:
	_drafts.clear()
	_jobs.clear()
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
	var scar: WildsScar = WildsScar.create(area, _views) if area.has_area() else null

	if scar != null:
		scar.stay_out_of(town())

	return scar


## Joga fora um chão que nem entrou na cena, quando a thread task acabar a conta dele.
func discard(scar: WildsScar, task: int) -> void:
	_jobs.hold_for(task)
	_closed.append(scar)
	set_process(true)


func town() -> WildsClearing:
	return streamer.terrain.clearing if streamer.terrain else null


func scars() -> Array[WildsScar]:
	return _scars


## Os furos que o chão dos pedaços tem agora (x mínimo, z mínimo, x máximo, z máximo): os chões
## de cratera já postos na cena.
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
		scar,
		replaced,
		draft.task if draft != null else WorkerThreadPool.add_task(scar.ground.prepare, true)
	)

	return scar


## O chão novo já vale para as ordens seguintes; pôr na cena e pegar cada pedaço vão na fila, depois
## que a thread task fizer as contas dele.
func _open_scar(scar: WildsScar, replaced: Array[WildsScar], task: int) -> void:
	_jobs.hold_for(task)
	_scars.append(scar)
	scar.last_damage_msec = Time.get_ticks_msec()
	_push(_place_scar.bind(scar, replaced))

	for coords in _chunks_under(scar.rect):
		_push(_settle_chunk.bind(scar, coords))


func _place_scar(scar: WildsScar, replaced: Array[WildsScar]) -> void:
	if not _scars.has(scar):
		return

	add_child(scar)

	for old in replaced.filter(_is_placed):
		scar.ground.adopt_damage(old.ground)
		scar.fire.adopt_fire(old.fire)
		_close_scar(old, scar)

	if grass:
		grass.lay_on_ground(scar.rect, scar.ground)

	if clutter:
		clutter.exclude_scar(scar.rect)

	scar.healed.connect(_close_scar, CONNECT_DEFERRED)
	scar.fire.fire_died.connect(_report_if_fire_died)
	scar.fire.cell_ignited.connect(streamer.breakables.burn_at.bind(scar.fire.cell_size))
	_make_room(scar)
	_update_cutouts()

	for coords in _chunks_under(scar.rect):
		_views[coords].show_scar(scar)


## Afunda a colisão do pedaço debaixo do chão novo e entrega as plantas dele ao chão.
func _settle_chunk(scar: WildsScar, coords: Vector2i) -> void:
	if not _is_placed(scar) or not _views.has(coords):
		return

	_resink_chunk(_views[coords])
	_push(_track_chunk_flora.bind(scar, coords))


func _track_chunk_flora(scar: WildsScar, coords: Vector2i) -> void:
	if not _is_placed(scar) or not _views.has(coords):
		return

	scar.track_flora(_views[coords])

	# No chão ainda liso elas já estão na altura certa; no da explosão prevista, o estouro as acerta.
	if scar.ground.is_damaged() and scar.draft == null:
		_push_conform(scar, coords)


## Acerta as plantas do pedaço em partes de até PLANTS_PER_JOB.
func _push_conform(scar: WildsScar, coords: Vector2i) -> void:
	var parts: int = maxi(ceili(scar.plant_count_of(coords) / float(PLANTS_PER_JOB)), 1)

	for part in parts:
		_push(scar.conform_chunk_flora.bind(coords, Vector2i(part, parts)))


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

	scar.restore_flora()
	scar.fire.restore()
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


func _light_fire(scar: WildsScar, center: Vector3, radius: float) -> void:
	_pending_fires -= 1

	if _is_placed(scar):
		scar.fire.ignite(center, radius)

	_report_if_fire_died()


## A cratera já está cavada: aparece na hora do estouro, sem esperar as plantas na fila.
func _show_draft(scar: WildsScar) -> void:
	if _is_placed(scar):
		scar.ground.show_blast(scar.draft)
	else:
		_push(_on_placed.bind(scar, scar.ground.show_blast.bind(scar.draft)))


func _report_if_fire_died() -> void:
	if burning_cell_count() == 0:
		fire_died.emit()


## Acerta as plantas com o chão depois do que já está na fila (uma vez por leva de estrago).
func _conform_soon(scar: WildsScar) -> void:
	if scar.mark_flora_dirty():
		_push(_conform_each_chunk.bind(scar))


func _conform_each_chunk(scar: WildsScar) -> void:
	for coords in scar.take_dirty_flora():
		_push_conform(scar, coords)


func _push(job: Callable) -> void:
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
		_push(_settle_chunk.bind(scar, chunk.coords))


func _on_chunk_unloaded(coords: Vector2i) -> void:
	_views.erase(coords)
	_collision.forget(coords)

	for scar in _scars:
		scar.forget_flora(coords)
