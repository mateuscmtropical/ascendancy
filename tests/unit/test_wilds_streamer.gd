extends GutTest
## Carga dos pedaços do mundo gerado em volta de um foco (features/wilds/wilds_streamer.gd).

const WORLD_SEED: int = 4242
const VIEW_RADIUS: int = 2
const SETTLE_SECONDS: float = 20.0
const RAY_REACH: float = 50.0
const GROUND_TOLERANCE: float = 0.3

var _streamer: WildsStreamer
var _focus: Node3D
var _spawn: Vector3


func before_each() -> void:
	_streamer = add_child_autoqfree(WildsStreamer.new())
	_focus = add_child_autoqfree(Node3D.new())
	_streamer.view_radius = VIEW_RADIUS
	_streamer.open_world(WORLD_SEED)
	_spawn = Wilds.find_spawn(_streamer.terrain)
	_focus.global_position = _spawn
	_streamer.focus = _focus
	_streamer.load_around(_spawn)


func test_player_is_born_with_solid_ground_under_the_feet() -> void:
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		_spawn + Vector3.UP * RAY_REACH, _spawn + Vector3.DOWN * RAY_REACH
	)
	var hit: Dictionary

	await wait_physics_frames(2)

	hit = _streamer.get_world_3d().direct_space_state.intersect_ray(query)

	assert_false(hit.is_empty(), "o chão do nascimento tem colisão")
	assert_almost_eq(hit.get("position", Vector3.INF).y, _spawn.y, GROUND_TOLERANCE)


func test_every_chunk_in_reach_ends_up_loaded() -> void:
	var side: int = VIEW_RADIUS * 2 + 1

	await wait_until(_streamer.is_settled, SETTLE_SECONDS)

	assert_eq(_streamer.loaded_chunk_count(), side * side)
	assert_eq(_streamer.complete_rings(), VIEW_RADIUS)


## Teletransporte para perto: o pedaço dobrado ficava por cima da cratera cavada no outro.
func test_loading_around_again_does_not_double_the_chunks() -> void:
	var views: int = 0

	_streamer.load_around(_spawn)
	_streamer.load_around(_spawn)
	await wait_until(_streamer.is_settled, SETTLE_SECONDS)

	for child in _streamer.get_children():
		views += int(child is WildsChunkView)

	assert_eq(views, _streamer.loaded_chunk_count())


## Teletransporte com um pedaço ainda em montagem: duas threads mexeriam no mesmo relevo.
func test_loading_around_waits_for_the_chunk_being_built() -> void:
	var side: int = VIEW_RADIUS * 2 + 1

	await wait_until(func() -> bool: return _streamer._task >= 0, SETTLE_SECONDS)
	_streamer.load_around(_spawn)

	assert_eq(_streamer._task, -1, "nada em montagem enquanto a principal monta")

	await wait_until(_streamer.is_settled, SETTLE_SECONDS)

	assert_eq(_streamer.loaded_chunk_count(), side * side, "o descartado voltou para a fila")


func test_chunks_left_behind_are_dropped() -> void:
	var side: int = VIEW_RADIUS * 2 + 1

	await wait_until(_streamer.is_settled, SETTLE_SECONDS)

	_focus.global_position += Vector3(WildsChunk.SIZE * (side + 2), 0.0, 0.0)

	await wait_process_frames(2)
	await wait_until(_streamer.is_settled, SETTLE_SECONDS)

	assert_eq(_streamer.loaded_chunk_count(), side * side)
	assert_true(is_nan(_streamer.height_at(_spawn.x, _spawn.z)), "o pedaço antigo foi solto")


## Soltar uma fileira inteira de pedaços, com dezenas de nós cada um, no quadro em que o jogador
## cruza a divisa dava uma travada.
func test_chunks_left_behind_leave_the_scene_one_per_frame() -> void:
	var far: Vector2i = WildsChunk.coords_of(_spawn.x, _spawn.z) + Vector2i.RIGHT * VIEW_RADIUS * 4
	var left: Array[WildsChunkView]

	await wait_until(_streamer.is_settled, SETTLE_SECONDS)
	left = _streamer._views.values()
	_streamer.set_process(false)
	_streamer._plan_around(far)

	assert_eq(_streamer.loaded_chunk_count(), 0, "ninguém mais conta com eles")
	assert_false(left.any(_is_leaving), "esperam a vez")

	_streamer._drop_jobs.run(0)
	assert_eq(left.filter(_is_leaving).size(), 1)

	_streamer._drop_jobs.flush()
	assert_true(left.all(_is_leaving))


## O foco volta para um pedaço que ainda esperava a vez de ser solto: o novo toma o lugar do antigo
## na hora, e nunca há dois pedaços na mesma coordenada.
func test_a_chunk_that_comes_back_before_being_freed_is_not_loaded_twice() -> void:
	var coords: Vector2i = WildsChunk.coords_of(_spawn.x, _spawn.z)
	var far: Vector2i = coords + Vector2i.RIGHT * VIEW_RADIUS * 4
	var old_view: WildsChunkView
	var unloaded: Array[Vector2i] = []

	await wait_until(_streamer.is_settled, SETTLE_SECONDS)
	_streamer.set_process(false)
	old_view = _streamer._views[coords]
	_streamer.chunk_unloaded.connect(unloaded.append)
	_streamer._plan_around(far)
	_streamer._show_chunk(old_view.chunk)

	assert_eq(_views_at(coords).size(), 1, "um pedaço só na coordenada")
	assert_false(_views_at(coords).has(old_view), "o antigo saiu da cena")
	assert_eq(unloaded.count(coords), 1, "descarregou uma vez só")

	_streamer._drop_jobs.flush()
	assert_eq(_views_at(coords).size(), 1, "soltar a fila não leva o novo")
	assert_false(_streamer._views[coords].is_queued_for_deletion())


func _views_at(coords: Vector2i) -> Array[WildsChunkView]:
	var found: Array[WildsChunkView] = []

	for child in _streamer.get_children():
		if child is WildsChunkView and not child.is_queued_for_deletion():
			if child.chunk.coords == coords:
				found.append(child)

	return found


func _is_leaving(view: WildsChunkView) -> bool:
	return view.is_queued_for_deletion()


## Trocar as copas de dezenas de pedaços no quadro em que o jogador cruza a divisa dava uma travada.
func test_crowns_follow_the_focus_a_few_chunks_per_frame() -> void:
	var next: Vector2i = WildsChunk.coords_of(_spawn.x, _spawn.z) + Vector2i.RIGHT * VIEW_RADIUS

	await wait_until(_streamer.is_settled, SETTLE_SECONDS)
	_streamer._plan_around(next)

	assert_false(_streamer._crown_jobs.is_empty(), "esperam a vez")

	_streamer._focus_coords = next
	_streamer._crown_jobs.flush()

	for view: WildsChunkView in _streamer._views.values():
		var away: Vector2i = (view.chunk.coords - next).abs()
		var use: WildsThinCrown.Use = WildsThinCrown.use_at(maxi(away.x, away.y))

		assert_eq(view.content()._crown, use, str(away))


## O motor conferia a cada quadro milhares de grupos de relva e flor longe demais para aparecer.
func test_ground_plants_are_in_the_scene_only_around_the_camera() -> void:
	var camera: Camera3D
	var aside: Vector3 = Vector3.RIGHT * WildsChunk.SIZE * VIEW_RADIUS
	var hidden_count: int = 0

	await wait_until(_streamer.is_settled, SETTLE_SECONDS)
	assert_eq(_hidden_ground_views().size(), 0, "sem câmera, vale o foco")

	# Só agora: a primeira câmera que entra na cena já vira a da vez, lá na origem.
	camera = add_child_autoqfree(Camera3D.new())
	camera.global_position = _spawn + aside
	camera.make_current()
	await wait_process_frames(2)

	for view: WildsChunkView in _streamer._views.values():
		var away: Vector2i = view.chunk.coords - WildsChunk.coords_of(_spawn.x + aside.x, _spawn.z)
		var is_far: bool = maxi(absi(away.x), absi(away.y)) > WildsStreamer.GROUND_RINGS

		assert_eq(view in _hidden_ground_views(), is_far, str(away))
		hidden_count += int(is_far)

	assert_gt(hidden_count, 0)
	camera.global_position = _spawn
	await wait_process_frames(2)
	assert_eq(_hidden_ground_views().size(), 0, "voltou")


func test_hidden_ground_plants_are_all_past_their_fade() -> void:
	var nearest: float = WildsStreamer.GROUND_RINGS * WildsChunk.SIZE

	for kind: WildsFlora.Kind in WildsFlora.Kind.values():
		if WildsChunkContent.reach_of(kind) == WildsChunkContent.Reach.GROUND:
			assert_lt(WildsPlantFade.window_of(kind).y, nearest)


func test_chunks_fully_hidden_under_town_are_never_loaded() -> void:
	var hub_streamer: WildsStreamer = add_child_autoqfree(WildsStreamer.new())
	var hub_focus: Node3D = add_child_autoqfree(Node3D.new())
	var clearing: WildsClearing = WildsClearing.hub_default()
	var hub_spawn: Vector3 = Vector3(-38.4, 0.0, -13.0)
	var side: int = VIEW_RADIUS * 2 + 1
	var hidden_city_chunks: int = 4
	var loaded_count: int
	var rings: int
	var center_height: float
	var spawn_height: float
	var outside_height: float

	hub_streamer.view_radius = VIEW_RADIUS
	hub_streamer.open_world(WORLD_SEED, 0, clearing)
	hub_focus.global_position = hub_spawn
	hub_streamer.focus = hub_focus
	hub_streamer.load_around(hub_spawn)

	await wait_until(hub_streamer.is_settled, SETTLE_SECONDS)

	loaded_count = hub_streamer.loaded_chunk_count()
	rings = hub_streamer.complete_rings()
	center_height = hub_streamer.height_at(0.0, 0.0)
	spawn_height = hub_streamer.height_at(-38.4, -13.0)
	outside_height = hub_streamer.height_at(-120.0, 0.0)

	assert_eq(
		loaded_count,
		side * side - hidden_city_chunks,
		"os 4 pedaços inteiramente sob a vila murada não são carregados"
	)
	assert_eq(rings, VIEW_RADIUS, "horizonte abre furo normalmente")
	assert_true(is_nan(center_height), "sem pedaço sob o calçadão")
	assert_true(is_nan(spawn_height), "sem pedaço sob o nascimento")
	assert_false(is_nan(outside_height), "fora do muro oeste carrega normal")


## Pedaços com todo o chão miúdo fora da cena e mais nada.
func _hidden_ground_views() -> Array:
	return _streamer._views.values().filter(
		func(view: WildsChunkView) -> bool:
			var groups: Array = view.content().flora_groups().keys()
			var hidden: Array = groups.filter(
				func(group: MultiMeshInstance3D) -> bool: return not group.visible
			)

			return not hidden.is_empty() and hidden == view._ground_plants
	)
