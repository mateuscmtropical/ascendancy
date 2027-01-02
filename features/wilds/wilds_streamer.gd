class_name WildsStreamer
extends Node3D
## Mantém carregados os pedaços do mundo gerado em volta de um nó (o jogador ou a câmera).
## Os dados de cada pedaço são calculados fora da thread principal, um por vez (o relevo guarda
## os rios já traçados e não é dividido entre threads); a thread principal só sobe para a cena no
## máximo um pedaço pronto por quadro, então andar não engasga. Pedaço longe demais é solto.
## Só os pedaços junto do foco têm colisão.

signal chunk_loaded(chunk: WildsChunk, view: WildsChunkView)
signal chunk_unloaded(coords: Vector2i)

## Tempo por quadro para trocar as copas quando o foco muda de pedaço (são dezenas de pedaços).
const CROWN_BUDGET_USEC: int = 500
## Anéis em volta da câmera em que o chão miúdo pode aparecer: some antes do canto mais próximo do
## anel seguinte.
const GROUND_RINGS: int = 2
## O mesmo tempo para pôr e tirar o chão miúdo quando a câmera muda de pedaço.
const GROUND_BUDGET_USEC: int = 500
## O mesmo tempo para montar, fora da cena, o pedaço que acabou de ser calculado.
const RAISE_BUDGET_USEC: int = 1000
## Nenhum chão gerado desce até aqui (m), e os salões da masmorra fechada (KeepDoor.DEPTH) ficam
## todos abaixo.
const UNDERWORLD: float = -150.0

## Pedaços carregados para cada lado do foco, e quantos deles têm colisão.
@export var view_radius: int = 6
@export var solid_radius: int = 1
## Anéis em volta do jogador cujas árvores e pedras fazem sombra (2 anéis passam dos 140 m da
## sombra do sol; além disso ela nem aparece e só custa).
@export var shadow_radius: int = 2
## Folga, em pedaços, antes de soltar um pedaço que saiu do alcance (evita carregar e soltar
## o mesmo pedaço quando o foco anda na divisa).
@export var unload_margin: int = 1

## O chão dos pedaços e o horizonte deste mundo recortam as mesmas crateras.
var ground_cutouts: WildsGroundCutouts = WildsGroundCutouts.new()

var terrain: WildsTerrain
var focus: Node3D
## Plantas e pedras que quebram (e o estrago delas, que dura enquanto o mundo existir).
var breakables: WildsBreakables = WildsBreakables.new()
## The bandits' camps and fort, which come down too.
var camp_breakables: WildsCampBreakables = WildsCampBreakables.new()
## Quem tem colisão: o anel do foco e os pedaços que seguram entulho solto (WildsDebrisGround).
var solid_chunks: WildsSolidChunks = WildsSolidChunks.new()
## Quem desenha juntas as plantas altas dos pedaços de longe.
var far_groves: WildsFarGroves = WildsFarGroves.new()

var _views: Dictionary[Vector2i, WildsChunkView] = {}
var _pending: Array[Vector2i] = []
## Mínimo do anel em cada prefixo da fila. Os pedidos saem apenas pelo fim.
var _pending_rings: PackedInt32Array = PackedInt32Array()
var _pending_rings_focus: Vector2i = Vector2i.MAX
var _crown_jobs: FrameJobs = FrameJobs.new()
var _ground_jobs: FrameJobs = FrameJobs.new()
## Pedaços que saíram do alcance: são uma fileira inteira de uma vez, com dezenas de nós cada um.
var _drop_jobs: FrameJobs = FrameJobs.new()
## Os que esperam a vez de _drop_jobs: seguem na cena, e se o pedaço volta antes disso o novo toma o
## lugar deles na hora (dois pedaços na mesma coordenada se sobrepunham).
var _dropping: Dictionary[Vector2i, WildsChunkView] = {}
var _focus_coords: Vector2i = Vector2i.MAX
var _heart: Vector3
## Pedaço da câmera, que pode estar longe do foco (a mira de cima, as cenas).
var _eye_coords: Vector2i
var _building_coords: Vector2i
var _task: int = -1
var _built: WildsChunk
## O pedaço já calculado que se monta aos poucos, ainda fora da cena.
var _raising: WildsChunkView


func _ready() -> void:
	breakables.name = "Breakables"
	breakables.streamer = self
	add_child(breakables)
	camp_breakables.name = "CampBreakables"
	camp_breakables.streamer = self
	add_child(camp_breakables)
	far_groves.name = "FarGroves"
	far_groves.follow(self)
	add_child(far_groves)


func _process(_delta: float) -> void:
	if terrain == null or focus == null:
		return

	var coords: Vector2i = WildsChunk.coords_of(heart().x, heart().z)

	if coords != _focus_coords:
		_focus_coords = coords
		_plan_around(coords)

	_resolidify_one()
	_crown_jobs.run(CROWN_BUDGET_USEC)
	_follow_eye()
	_ground_jobs.run(GROUND_BUDGET_USEC)
	_drop_jobs.run(0)
	_collect_built_chunk()
	_start_next_build()
	_raise_chunk()


func _exit_tree() -> void:
	if _task >= 0:
		OwnThreads.wait_for(_task)

	_drop_raising()


## Cria o relevo da semente. Ainda nada na cena: quem chama escolhe o ponto e chama load_around.
func open_world(world_seed: int, floor_index: int = 0, clearing: WildsClearing = null) -> void:
	terrain = WildsTerrain.new(world_seed, floor_index, clearing)
	WildsRoadMap.show_on_ground(clearing.road_map if clearing != null else null)
	WildsTrails.show_on_floor(terrain.clearing.trails if terrain.clearing != null else null)
	WildsFarGrass.open_world(world_seed, clearing)
	WildsFlora.rules()


## Carrega na hora, sem esperar, os pedaços em volta do ponto (os que têm colisão), para o
## jogador já nascer com chão; o resto do alcance vem aos poucos.
func load_around(spawn: Vector3) -> void:
	var center: Vector2i = WildsChunk.coords_of(spawn.x, spawn.z)
	var side: int = solid_radius * 2 + 1

	_drop_running_build()
	_heart = spawn
	_focus_coords = center
	_eye_coords = center

	for offset in side * side:
		@warning_ignore("integer_division")
		var step: Vector2i = Vector2i(offset % side, offset / side) - Vector2i.ONE * solid_radius
		var coords: Vector2i = center + step
		var built_chunk: WildsChunk

		if _is_hidden_chunk(coords):
			continue

		# Teletransporte: um pedaço que já está na cena ficaria dobrado, e a cratera só fura um.
		if _views.has(coords):
			_views[coords].set_solid(true)

			continue

		built_chunk = WildsChunkBuilder.build(terrain, coords)
		_show_chunk(built_chunk)

	_plan_around(center)


## O ponto está nos salões debaixo do mundo? As contas das magias no chão só olham x e z: sem
## isto, a explosão de dentro da masmorra abria cratera e derrubava árvore na mata de cima.
static func is_underworld(point: Vector3) -> bool:
	return point.y < UNDERWORLD


## Em volta de onde o mundo se monta: o foco ou, com ele nos salões, o lugar por onde desceu, para
## onde ele volta.
func heart() -> Vector3:
	if not is_underworld(focus.global_position):
		_heart = focus.global_position

	return _heart


## Tudo o que cabe no alcance já está na cena (prints e medidas esperam por isto).
func is_settled() -> bool:
	return _pending.is_empty() and _task < 0 and _raising == null


## Quantos anéis de pedaços em volta do foco já estão inteiros na cena (o relevo distante abre o
## furo dele só até aí).
func complete_rings() -> int:
	var rings: int = view_radius

	if not _pending.is_empty():
		if _pending_rings_focus == _focus_coords and _pending.size() <= _pending_rings.size():
			rings = mini(rings, _pending_rings[_pending.size() - 1] - 1)
		else:
			for coords in _pending:
				rings = mini(rings, _rings_from_focus(coords) - 1)

	if _task >= 0:
		rings = mini(rings, _rings_from_focus(_building_coords) - 1)

	if _raising != null:
		rings = mini(rings, _rings_from_focus(_raising.chunk.coords) - 1)

	return maxi(rings, 0)


func loaded_chunk_count() -> int:
	return _views.size()


## Se o ponto é água ou beira molhada, pelos pedaços carregados (dado do worker; não toca o
## WildsTerrain). Fora deles, falso.
func is_water_at(x: float, z: float) -> bool:
	var view: WildsChunkView = _views.get(WildsChunk.coords_of(x, z))

	return view != null and view.chunk.is_wet_at(x, z)


## Nível da água (rio ou lago) sobre o ponto; WildsRivers.NO_WATER sem ela (ou sem terreno).
func water_level_at(x: float, z: float) -> float:
	return terrain.water_level_at(x, z) if terrain else WildsRivers.NO_WATER


## Dados do pedaço carregado que contém o ponto; null onde ainda não há pedaço.
func chunk_at(x: float, z: float) -> WildsChunk:
	var view: WildsChunkView = _views.get(WildsChunk.coords_of(x, z))

	return view.chunk if view else null


## Pedaços carregados que encostam em area (x, z do mundo).
func views_in(area: Rect2) -> Array[WildsChunkView]:
	var first: Vector2i = WildsChunk.coords_of(area.position.x, area.position.y)
	var last: Vector2i = WildsChunk.coords_of(area.end.x, area.end.y)
	var span: Vector2i = last - first + Vector2i.ONE
	var found: Array[WildsChunkView] = []

	for offset in span.x * span.y:
		@warning_ignore("integer_division")
		var view: WildsChunkView = _views.get(first + Vector2i(offset % span.x, offset / span.x))

		if view:
			found.append(view)

	return found


## Troncos e pedras de pé a até `radius` do ponto (x, z), nos pedaços carregados: (x, z, raio) de
## cada um, no mundo.
func obstacles_near(x: float, z: float, radius: float) -> PackedVector3Array:
	var around: Rect2 = Rect2(x - radius, z - radius, radius * 2.0, radius * 2.0)
	var near: PackedVector3Array = PackedVector3Array()

	for view in views_in(around):
		near.append_array(_circles_within(view.chunk.world_obstacles(), Vector2(x, z), radius))

	return near


## Altura do chão no ponto pelos pedaços carregados; NAN onde ainda não há pedaço.
func height_at(x: float, z: float) -> float:
	var view: WildsChunkView = _views.get(WildsChunk.coords_of(x, z))

	return view.chunk.height_at(x, z) if view else NAN


## (x, z) -> altura do chão pelos pedaços que encostam em area agora (NAN fora deles): pode ser
## chamada de uma thread, mesmo depois de eles saírem.
func ground_of(area: Rect2) -> Callable:
	var chunks: Dictionary[Vector2i, WildsChunk] = {}

	for view in views_in(area):
		chunks[view.chunk.coords] = view.chunk

	return _height_in.bind(chunks)


static func _height_in(x: float, z: float, chunks: Dictionary[Vector2i, WildsChunk]) -> float:
	var chunk: WildsChunk = chunks.get(WildsChunk.coords_of(x, z))

	return chunk.height_at(x, z) if chunk else NAN


## Refaz a fila do que falta carregar (o mais perto primeiro), solta o que ficou longe e acerta
## quem tem colisão.
func _plan_around(center: Vector2i) -> void:
	var side: int = view_radius * 2 + 1

	_pending.clear()
	solid_chunks.clear_queue()
	_crown_jobs.clear()

	for offset in side * side:
		@warning_ignore("integer_division")
		var coords: Vector2i = (
			center + Vector2i(offset % side, offset / side) - Vector2i.ONE * view_radius
		)

		if _is_hidden_chunk(coords):
			continue

		if not _views.has(coords) and not _is_on_the_way(coords):
			_pending.append(coords)

	_pending.sort_custom(_is_nearer_focus)
	_pending_rings_focus = center
	_pending_rings.resize(_pending.size())
	var nearest: int = 2147483647
	for index in _pending.size():
		nearest = mini(nearest, _rings_between(_pending[index], center))
		_pending_rings[index] = nearest

	for coords: Vector2i in _views.keys():
		_keep_or_drop(coords, center)


## Já está sendo calculado ou montado.
func _is_on_the_way(coords: Vector2i) -> bool:
	var is_building: bool = _task >= 0 and coords == _building_coords

	return is_building or (_raising != null and coords == _raising.chunk.coords)


func _rings_from_focus(coords: Vector2i) -> int:
	return _rings_between(coords, _focus_coords)


static func _rings_between(first: Vector2i, second: Vector2i) -> int:
	var away: Vector2i = (first - second).abs()

	return maxi(away.x, away.y)


func _is_nearer_focus(first: Vector2i, second: Vector2i) -> bool:
	return (first - _focus_coords).length_squared() > (second - _focus_coords).length_squared()


func _keep_or_drop(coords: Vector2i, center: Vector2i) -> void:
	var away: Vector2i = (coords - center).abs()
	var rings: int = maxi(away.x, away.y)

	if rings > view_radius + unload_margin:
		_dropping[coords] = _views[coords]
		_drop_jobs.push(_free_dropped.bind(coords))
		_views.erase(coords)
		chunk_unloaded.emit(coords)

		return

	_views[coords].set_shadowed(rings <= shadow_radius)
	_crown_jobs.push(_dress.bind(coords))

	if _views[coords].is_solid() != solid_chunks.wants(coords, _focus_coords, solid_radius):
		solid_chunks.queue(coords)


## As copas do pedaço pelas que bastam à distância dele.
func _dress(coords: Vector2i) -> void:
	if _views.has(coords):
		_views[coords].set_crown(WildsThinCrown.use_at(_rings_from_focus(coords)))


## O chão miúdo acompanha a câmera. Num corte ele troca no mesmo quadro: aos poucos, daria para ver.
func _follow_eye() -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	var eye: Vector3 = camera.global_position if camera else focus.global_position
	var coords: Vector2i = WildsChunk.coords_of(eye.x, eye.z)
	var is_cut: bool = _rings_between(coords, _eye_coords) > 1

	if coords == _eye_coords or is_underworld(eye):
		return

	_eye_coords = coords
	_ground_jobs.clear()

	for view_coords in _views:
		_ground_jobs.push(_lay_ground.bind(view_coords))

	if is_cut:
		_ground_jobs.flush()


func _lay_ground(coords: Vector2i) -> void:
	if _views.has(coords):
		_views[coords].show_ground_plants(_rings_between(coords, _eye_coords) <= GROUND_RINGS)


func _resolidify_one() -> void:
	var view: WildsChunkView = _views.get(solid_chunks.take_next())

	if view:
		view.set_solid(solid_chunks.wants(view.chunk.coords, _focus_coords, solid_radius))


func _start_next_build() -> void:
	if _task >= 0 or _pending.is_empty():
		return

	_building_coords = _pending.pop_back()
	_task = OwnThreads.start(_build_in_background.bind(_building_coords))


## Roda fora da thread principal: só toca no relevo e no pedaço novo.
func _build_in_background(coords: Vector2i) -> void:
	_built = WildsChunkBuilder.build(terrain, coords)
	WildsFarGrass.prepare(_built)


## Espera e joga fora o pedaço em montagem: o relevo não é dividido entre threads, e quem vai montar
## na principal (load_around) leria os rios que a outra ainda escreve. _plan_around o repõe na fila.
func _drop_running_build() -> void:
	_drop_raising()

	if _task < 0:
		return

	OwnThreads.wait_for(_task)
	_task = -1
	_built = null


func _collect_built_chunk() -> void:
	if _task < 0 or _raising != null or not OwnThreads.is_done(_task):
		return

	OwnThreads.wait_for(_task)
	_task = -1

	if _is_wanted(_built.coords):
		_raising = WildsChunkView.begin(
			_built, WildsThinCrown.use_at(_rings_from_focus(_built.coords))
		)

	_built = null


## Mais um pouco do pedaço em montagem; inteiro, entra na cena.
func _raise_chunk() -> void:
	var started_usec: int = Time.get_ticks_usec()
	var is_whole: bool = false
	var view: WildsChunkView = _raising

	if view == null:
		return

	while not is_whole and Time.get_ticks_usec() - started_usec < RAISE_BUDGET_USEC:
		is_whole = view.raise_one()

	if not is_whole:
		return

	_raising = null

	if _is_wanted(view.chunk.coords):
		_show_view(view)
	else:
		WildsChunkView.discard(view)


func _drop_raising() -> void:
	if _raising != null:
		WildsChunkView.discard(_raising)
		_raising = null


## Dentro do alcance (o jogador pode ter andado enquanto o pedaço era feito) e ainda fora da cena.
func _is_wanted(coords: Vector2i) -> bool:
	return _rings_from_focus(coords) <= view_radius + unload_margin and not _views.has(coords)


## Solta o pedaço de coords que saiu do alcance, se ainda não foi solto.
func _free_dropped(coords: Vector2i) -> void:
	var view: WildsChunkView = _dropping.get(coords)

	_dropping.erase(coords)

	if view != null:
		view.queue_free()


## Tira da cena agora o pedaço que esperava para ser solto em coords: o novo vai ocupar o lugar.
func _clear_dropping(coords: Vector2i) -> void:
	var view: WildsChunkView = _dropping.get(coords)

	if view == null:
		return

	remove_child(view)
	_free_dropped(coords)


func _show_chunk(chunk: WildsChunk) -> void:
	_show_view(WildsChunkView.build(chunk, WildsThinCrown.use_at(_rings_from_focus(chunk.coords))))


func _show_view(view: WildsChunkView) -> void:
	var chunk: WildsChunk = view.chunk
	var rings: int = _rings_from_focus(chunk.coords)

	_clear_dropping(chunk.coords)
	_views[chunk.coords] = view
	_lay_ground(chunk.coords)
	add_child(view)
	# O anel dele pode ter mudado durante a montagem.
	view.set_crown(WildsThinCrown.use_at(rings))
	view.set_solid(solid_chunks.wants(chunk.coords, _focus_coords, solid_radius))
	view.set_shadowed(rings <= shadow_radius)
	chunk_loaded.emit(chunk, view)


func _is_hidden_chunk(coords: Vector2i) -> bool:
	var size: Vector2 = Vector2(WildsChunk.SIZE, WildsChunk.SIZE)
	var area: Rect2 = Rect2(Vector2(coords) * WildsChunk.SIZE, size)

	return terrain != null and terrain.is_area_hidden(area)


static func _circles_within(
	circles: PackedVector3Array, center: Vector2, radius: float
) -> PackedVector3Array:
	var within: PackedVector3Array = PackedVector3Array()

	for circle in circles:
		if Vector2(circle.x, circle.y).distance_to(center) < radius + circle.z:
			within.append(circle)

	return within
