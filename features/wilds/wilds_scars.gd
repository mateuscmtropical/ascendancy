class_name WildsScars
extends Node3D
## Deixa o mundo gerado ser cavado e queimado como o campo de ruínas. Nos grupos `blast_ground` e
## `fire_grid` faz as vezes de BlastGround e FireGrid: onde a explosão cai abre um chão de cratera
## (WildsScar) no lugar do chão dos pedaços, que somem ali por furos (cutout_rects), com a colisão
## afundada (WildsScarCollision) e a água escondida nas crateras (WildsCraterWater). O trabalho
## pesado vai aos poucos (FrameJobs): pôr o chão, colisão e plantas de cada pedaço, cavar e
## queimar em faixas, depois o fogo; prepare_blast já abre o chão antes do estrondo. Chões que se
## encostam se juntam; sarado sai; no máximo MAX_SCARS. Grama lê o estrago, fogo que corre queima
## árvores (WildsBreakables.burn_at), bola de fogo e corte marcam o chão (WildsSpellMarks). Na
## pegada da WildsClearing não aparece nem pega fogo, e a cratera encolhe para não chegar lá.

## O fogo de todos os chões de cratera apagou (o som do fogo da magia para).
signal fire_died

## Quanto o chão de cratera passa do alcance do fogo da explosão: o fogo que se espalha morre
## antes de chegar na borda.
const FIRE_MARGIN: float = 8.0
const MAX_SIDE: float = 128.0
const MAX_SCARS: int = 6
## Tamanho do vetor cutout_rects em wilds_ground.gdshader.
const SHADER_CUTOUTS: int = 8
## O furo no chão dos pedaços fica um tico para dentro do chão de cratera: sem fresta na emenda.
const CUTOUT_INSET: float = 0.05
## Tempo da fila por quadro e quantas amostras do chão cada faixa de cratera ou queimado pega.
const JOB_BUDGET_USEC: int = 3000
const SAMPLES_PER_SLICE: int = 1000
const PLANTS_PER_JOB: int = 300
## Cratera menor que isto (encolhida pela pegada de uma cena fixa) nem é cavada.
const MIN_CRATER_RADIUS: float = 0.5
const CELL: float = WildsChunk.CELL
const GROUND_MATERIAL: ShaderMaterial = preload("res://art/materials/wilds_ground.tres")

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
## Fogos pedidos que ainda esperam a cratera na fila (contam como acesos para a magia).
var _pending_fires: int = 0
var _is_warm: bool = false
var _marks: WildsSpellMarks = WildsSpellMarks.new()


func _ready() -> void:
	add_to_group(&"blast_ground")
	add_to_group(&"fire_grid")
	streamer.chunk_loaded.connect(_on_chunk_loaded)
	streamer.chunk_unloaded.connect(_on_chunk_unloaded)
	_marks.scars = self
	add_child(_marks)
	_update_cutouts()
	_show_town_rects()
	set_process(false)


func _process(_delta: float) -> void:
	_jobs.run(JOB_BUDGET_USEC)

	if _jobs.is_empty():
		set_process(false)


func _exit_tree() -> void:
	GROUND_MATERIAL.set_shader_parameter(&"cutout_count", 0)
	GROUND_MATERIAL.set_shader_parameter(&"town_rect_count", 0)
	WildsCraterWater.clear()


## Quadrado (cantos na grade de 2 m dos pedaços) que cobre a cratera, o queimado e o fogo de uma
## explosão com bola de fogo de raio fireball (ExplosionEffect.blast_radius_of) em center.
static func area_for(center: Vector3, fireball: float) -> Rect2:
	var reach: float = fireball * ExplosionSpell.FIRE_SHARE + FIRE_MARGIN
	var first: Vector2 = (Vector2(center.x, center.z) - Vector2.ONE * reach) / CELL
	var last: Vector2 = (Vector2(center.x, center.z) + Vector2.ONE * reach) / CELL
	var corner: Vector2 = first.floor() * CELL
	var size: Vector2 = last.ceil() * CELL - corner

	return Rect2(corner, Vector2.ONE * maxf(size.x, size.y))


## A explosão vai cair em center (o raio de lava está descendo): já abre o chão do tamanho dela.
func prepare_blast(world_center: Vector3, fireball: float) -> void:
	_scar_for(world_center, fireball)


## A explosão cava aqui: acha ou abre o chão de cratera do tamanho dela e põe a cratera na fila.
func dig_crater(world_center: Vector3, radius: float, depth: float) -> void:
	var scar: WildsScar = _scar_for(world_center, radius / ExplosionSpell.CRATER_SHARE)
	var fitted: float = WildsTownEdge.fit_crater(_town(), world_center, radius)
	var slices: int = _slice_count(fitted * BlastGround.RIM_REACH)

	if scar == null or fitted < MIN_CRATER_RADIUS:
		return

	WildsCraterWater.add(world_center, fitted * BlastGround.RIM_REACH)
	_pass_keep_clear(scar)

	for slice in slices:
		_push(_dig_slice.bind(scar, world_center, Vector2(fitted, depth), Vector2i(slice, slices)))

	_conform_soon(scar)


func scorch(world_center: Vector3, radius: float, amount: float) -> void:
	var scar: WildsScar = _scar_at(world_center)
	var slices: int = _slice_count(radius)

	if scar == null:
		return

	_pass_keep_clear(scar)

	for slice in slices:
		_push(
			_scorch_slice.bind(scar, world_center, Vector2(radius, amount), Vector2i(slice, slices))
		)

	_conform_soon(scar)


## Acende o fogo do chão de cratera em center depois da cratera e do queimado que estão na fila.
func ignite(world_center: Vector3, radius: float) -> void:
	var scar: WildsScar = _scar_at(world_center)

	if scar == null:
		return

	_pass_keep_clear(scar)
	_pending_fires += 1
	_push(_light_fire.bind(scar, world_center, radius))


func burning_cell_count() -> int:
	var burning: int = _pending_fires

	for scar in _scars:
		burning += scar.fire.burning_cell_count()

	return burning


## Faz agora tudo o que está na fila (teste, medida).
func flush_jobs() -> void:
	_jobs.flush()


func scars() -> Array[WildsScar]:
	return _scars


## Os furos que o chão dos pedaços tem agora (x mínimo, z mínimo, x máximo, z máximo): os chões
## de cratera já postos na cena.
func cutouts() -> PackedVector4Array:
	var rects: PackedVector4Array = PackedVector4Array()

	for scar in _scars.filter(_is_placed):
		var inner: Rect2 = scar.rect.grow(-CUTOUT_INSET)

		rects.append(Vector4(inner.position.x, inner.position.y, inner.end.x, inner.end.y))

	return rects


## Chão de cratera que já cobre a explosão inteira, um novo juntando os que ela encosta, ou null
## (sem chão dos pedaços embaixo, dentro da pegada de uma cena fixa, ou um chão fixo como o do
## campo de ruínas já cuida dali).
func _scar_for(center: Vector3, fireball: float) -> WildsScar:
	var needed: Rect2 = area_for(center, fireball)
	var touched: Array[WildsScar] = _scars_touching(needed)
	var merged: Rect2 = _square_around(touched, needed)
	var scar: WildsScar

	if _is_fixed_ground_at(center):
		return null

	if touched.size() == 1 and touched[0].rect.encloses(_ignition_area(center, fireball)):
		return touched[0]

	if merged.size.x > MAX_SIDE:
		return _scar_at(center)

	scar = WildsScar.create(merged, _views)

	if scar == null:
		return _scar_at(center)

	scar.stay_out_of(_town())
	# ponytail: o quadrado juntado pode pegar só parte de um terceiro chão; o estrago dele fora
	# do quadrado se perde. Raro (explosões fortes coladas); resolver crescendo até fechar.
	_open_scar(scar, _scars_touching(merged))

	return scar


## Onde a explosão acende o fogo (sem a folga para ele se espalhar): cabendo num chão que já
## existe, a explosão usa esse chão.
func _ignition_area(center: Vector3, fireball: float) -> Rect2:
	var reach: float = fireball * ExplosionSpell.FIRE_SHARE

	return Rect2(center.x - reach, center.z - reach, reach * 2.0, reach * 2.0)


## Quadrado que contém needed e os chões que ele encosta (e os que o quadrado maior encostar).
func _square_around(touched: Array[WildsScar], needed: Rect2) -> Rect2:
	var bounds: Rect2 = needed

	for scar in touched:
		bounds = bounds.merge(scar.rect)

	return Rect2(bounds.position, Vector2.ONE * maxf(bounds.size.x, bounds.size.y))


## O chão novo já vale para as ordens seguintes; pôr na cena e pegar cada pedaço vão na fila.
func _open_scar(scar: WildsScar, replaced: Array[WildsScar]) -> void:
	_scars.append(scar)
	scar.last_damage_msec = Time.get_ticks_msec()
	_push(
		_place_scar.bind(
			scar,
			replaced,
			WorkerThreadPool.add_task(
				scar.ground.relief.cell_heights.bind(roundi(scar.rect.size.x) + 1)
			)
		)
	)

	for coords in _chunks_under(scar.rect):
		_push(_settle_chunk.bind(scar, coords))


## Põe o chão na cena; relief_task é o relevo da colisão dele, feito numa thread.
func _place_scar(scar: WildsScar, replaced: Array[WildsScar], relief_task: int) -> void:
	WorkerThreadPool.wait_for_task_completion(relief_task)

	if not _scars.has(scar):
		return

	add_child(scar)

	for old in replaced.filter(_is_placed):
		scar.ground.adopt_damage(old.ground)
		scar.fire.adopt_fire(old.fire)
		_close_scar(old)

	if grass:
		grass.lay_on_ground(scar.rect, scar.ground)

	if clutter:
		clutter.exclude_scar(scar.rect)

	scar.healed.connect(_close_scar, CONNECT_DEFERRED)
	scar.fire.fire_died.connect(_report_if_fire_died)
	scar.fire.cell_ignited.connect(streamer.breakables.burn_at)
	_make_room(scar)
	_update_cutouts()


## Afunda a colisão do pedaço debaixo do chão novo e entrega as plantas dele ao chão (a altura
## delas se acerta numa tarefa depois).
func _settle_chunk(scar: WildsScar, coords: Vector2i) -> void:
	if not _is_placed(scar) or not _views.has(coords):
		return

	_resink_chunk(_views[coords])
	_push(_track_chunk_flora.bind(scar, coords))


func _track_chunk_flora(scar: WildsScar, coords: Vector2i) -> void:
	if _is_placed(scar) and _views.has(coords):
		scar.track_flora(_views[coords])
		_push_conform(scar, coords)


## Acerta as plantas do pedaço em partes de até PLANTS_PER_JOB.
func _push_conform(scar: WildsScar, coords: Vector2i) -> void:
	var parts: int = maxi(ceili(scar.plant_count_of(coords) / float(PLANTS_PER_JOB)), 1)

	for part in parts:
		_push(scar.conform_chunk_flora.bind(coords, Vector2i(part, parts)))


## Tira o chão de cratera (sarou, foi juntado num maior ou cedeu o lugar): as plantas, a colisão
## e o chão dos pedaços voltam.
func _close_scar(scar: WildsScar) -> void:
	var was_placed: bool = _is_placed(scar)

	_scars.erase(scar)

	if not was_placed:
		scar.queue_free()

		return

	if grass:
		grass.lift_off_ground(scar.rect)

	if clutter:
		clutter.restore_scar(scar.rect)

	scar.restore_flora()
	scar.fire.restore()
	WildsCraterWater.remove_inside(scar.rect)
	remove_child(scar)
	scar.queue_free()
	_update_cutouts()
	_sink_collision_under(scar.rect)


## Passou do teto: sai o chão que levou estrago há mais tempo (nunca o que acabou de abrir).
func _make_room(opened: WildsScar) -> void:
	var placed: Array[WildsScar] = []
	var quietest: WildsScar = opened

	placed.assign(_scars.filter(_is_placed))

	if placed.size() <= MAX_SCARS:
		return

	for scar in placed:
		if scar == opened:
			continue

		if quietest == opened or scar.last_damage_msec < quietest.last_damage_msec:
			quietest = scar

	_close_scar(quietest)


func _dig_slice(scar: WildsScar, center: Vector3, size: Vector2, slice: Vector2i) -> void:
	if _is_placed(scar):
		scar.ground.dig_crater(center, size.x, size.y, slice)


func _scorch_slice(scar: WildsScar, center: Vector3, strength: Vector2, slice: Vector2i) -> void:
	if _is_placed(scar):
		scar.ground.scorch(center, strength.x, strength.y, slice)


func _light_fire(scar: WildsScar, center: Vector3, radius: float) -> void:
	_pending_fires -= 1

	if _is_placed(scar):
		scar.fire.ignite(center, radius)

	_report_if_fire_died()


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


## Faixas em que se cava uma área de raio reach (metros) na grade dos chões de cratera.
func _slice_count(reach: float) -> int:
	var samples_per_side: float = reach * 2.0 * WildsScar.VERTICES_PER_METER

	return maxi(ceili(samples_per_side * samples_per_side / SAMPLES_PER_SLICE), 1)


func _push(job: Callable) -> void:
	_jobs.push(job)
	set_process(true)


func _is_placed(scar: WildsScar) -> bool:
	return is_instance_valid(scar) and scar.get_parent() == self


func _scars_touching(area: Rect2) -> Array[WildsScar]:
	var touching: Array[WildsScar] = []

	for scar in _scars:
		if scar.rect.intersects(area):
			touching.append(scar)

	return touching


## O chão mais novo que tem o ponto (um chão juntado entra depois dos que ele vai substituir).
func _scar_at(world_point: Vector3) -> WildsScar:
	for index in range(_scars.size() - 1, -1, -1):
		if _scars[index].rect.has_point(Vector2(world_point.x, world_point.z)):
			return _scars[index]

	return null


func _is_fixed_ground_at(world_point: Vector3) -> bool:
	if WildsTownEdge.contains(_town(), Vector2(world_point.x, world_point.z)):
		return true

	for ground in get_tree().get_nodes_in_group(&"blast_ground"):
		if ground is BlastGround and ground.covers(world_point):
			return true

	return false


func _town() -> WildsClearing:
	return streamer.terrain.clearing if streamer.terrain else null


func _pass_keep_clear(scar: WildsScar) -> void:
	scar.ground.keep_clear_of = keep_clear_of
	scar.ground.keep_clear_radius = keep_clear_radius
	scar.fire.keep_clear_of = keep_clear_of
	scar.fire.keep_clear_radius = keep_clear_radius


func _update_cutouts() -> void:
	var rects: PackedVector4Array = cutouts()

	GROUND_MATERIAL.set_shader_parameter(&"cutout_count", rects.size())
	rects.resize(SHADER_CUTOUTS)
	GROUND_MATERIAL.set_shader_parameter(&"cutout_rects", rects)


## A pegada das cenas fixas para o shader do chão dos pedaços: lá dentro ele não fura.
func _show_town_rects() -> void:
	GROUND_MATERIAL.set_shader_parameter(&"town_rects", WildsTownEdge.shader_rects(_town()))
	GROUND_MATERIAL.set_shader_parameter(
		&"town_rect_count", WildsTownEdge.shader_rect_count(_town())
	)


## Refaz a colisão dos pedaços carregados que area toca: a original, afundada debaixo de cada
## chão de cratera posto na cena.
func _sink_collision_under(area: Rect2) -> void:
	for coords in _chunks_under(area):
		_resink_chunk(_views[coords])


func _resink_chunk(view: WildsChunkView) -> void:
	var rects: Array[Rect2] = []

	for scar in _scars.filter(_is_placed):
		rects.append(scar.rect)

	_collision.sink(view, rects, _town())


func _chunks_under(area: Rect2) -> Array[Vector2i]:
	var under: Array[Vector2i] = []

	for coords in _views:
		if _views[coords].chunk.area().intersects(area):
			under.append(coords)

	return under


## Um chão de cratera minúsculo vive um instante enterrado sob quem anda (EffectPrewarm): o
## primeiro estrondo não compila o shader do chão de cratera nem o do fogo.
func _prewarm_scar() -> void:
	var warm: WildsScar = WildsScar.for_prewarm()

	_is_warm = true
	add_child(warm)
	warm.global_position = streamer.focus.global_position + Vector3.DOWN * EffectPrewarm.DEPTH
	get_tree().create_timer(EffectPrewarm.SECONDS).timeout.connect(warm.queue_free)


func _on_chunk_loaded(chunk: WildsChunk, view: WildsChunkView) -> void:
	if not _is_warm and is_instance_valid(streamer.focus):
		_prewarm_scar()

	_views[chunk.coords] = view
	_collision.forget(chunk.coords)

	for scar in _scars_touching(chunk.area()):
		_push(_settle_chunk.bind(scar, chunk.coords))


func _on_chunk_unloaded(coords: Vector2i) -> void:
	_views.erase(coords)
	_collision.forget(coords)

	for scar in _scars:
		scar.forget_flora(coords)
