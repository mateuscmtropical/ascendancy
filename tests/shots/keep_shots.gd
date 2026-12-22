extends Node3D
## Prints da masmorra das armaduras vivas (DungeonKeep) fora do mundo: o morro da planta, o céu e as
## armaduras paradas nos postos. Argumentos (depois de --): --shot-out=<png>, [--regions=ABH],
## --views=nome:x,y,z,giro,inclinação;... com os pés em metros da planta (o olho fica EYE_HEIGHT
## acima) e os ângulos em graus. A vista "topo" é de cima, sem perspectiva: x, altura, z e o tamanho
## em metros no lugar do giro. Imprime o peso da masmorra e os desenhos e triângulos de cada vista.
## --world=x,z põe o terreno do mundo no lugar do morro da planta (o capim ao longe sai no céu: o
## shader dele lê a posição no mundo, e aqui o mundo é que foi trazido até a planta).

const STATUE_SCENE: PackedScene = preload("res://features/mobs/living_armor_model.tscn")
const KNIGHT_SCENE: PackedScene = preload("res://features/floor/knight_model.tscn")
const SITTING: AnimationLibrary = preload("res://art/animations/ual1.glb")
const KNIGHT_SIZE: float = 1.35
## Os pés do cavaleiro sentado, à frente do meio do trono.
const KNIGHT_AHEAD: float = 0.75
const EYE_HEIGHT: float = 1.6
const SETTLE_SECONDS: float = 1.0
const TOP_VIEW: String = "topo"
## Com --world=x,z: quantos pedaços do terreno para cada lado do ponto.
const WORLD_RINGS: int = 2

var _arguments: Dictionary[String, String] = {}
var _keep: DungeonKeep

@onready var _camera: Camera3D = $Camera


func _ready() -> void:
	for argument in OS.get_cmdline_user_args():
		_arguments[argument.get_slice("=", 0)] = argument.substr(argument.find("=") + 1)

	_keep = DungeonKeep.make(_arguments.get("--regions", "ABH"))
	add_child(_keep)

	if not _is_built():
		# Sem isto a foto sai só com grama e gasta a rodada (a k2 saiu assim).
		print("SHOT FALHOU: a masmorra nao foi montada, nenhuma foto tirada")
		get_tree().quit(1)
		return

	if _arguments.has("--world"):
		_lay_world(_arguments["--world"].split_floats(","))
	else:
		_add_ground(Rect2(-600, -600, 1600, 1600), 0.0)
		_keep.plan.data["ground"].map(_add_hill)

	_keep.plan.data["posts"].map(_add_armors)
	_seat_knight()
	_print_weight()
	_run.call_deferred()


## Cada trecho pedido tem peças desenhadas e corpo sólido, e o trono está lá se a arena está.
func _is_built() -> bool:
	var wanted: String = _arguments.get("--regions", "ABH")

	return (
		_keep.regions.size() == wanted.length()
		and _keep.regions.values().all(_is_raised)
		and ("H" not in wanted or _keep.regions["H"].has_node(^"Throne"))
	)


static func _is_raised(region: Node3D) -> bool:
	var drawn: Array[Node] = region.find_children("*", "MultiMeshInstance3D", false, false)
	var body: StaticBody3D = region.get_node(^"Solid")

	return drawn.size() > 1 and not body.get_shape_owners().is_empty()


## O terreno de verdade do lugar em volta do ponto (x, z da planta), trazido para as medidas dela.
func _lay_world(middle: PackedFloat64Array) -> void:
	var terrain: WildsTerrain = WildsTerrain.new(Wilds.DEFAULT_SEED, 0, null)
	var places: Array[WildsPlace] = terrain.clearing.pads.places
	var place: WildsPlace = places[places.find_custom(
		func(one: WildsPlace) -> bool: return one.boss_id == &"boss_2"
	)]
	var origin: Vector2 = DungeonCatalog.origin_of(place.boss_id, place.center)
	var spot: Vector2 = origin - Vector2(middle[0], middle[1])
	var chunk: Vector2i = WildsChunk.coords_of(spot.x, spot.y)
	var side: int = WORLD_RINGS * 2 + 1
	var world: Node3D = Node3D.new()

	world.transform = (
		Transform3D(
			Basis(Vector3.UP, PI), Vector3(origin.x, place.levels[0] + Dungeon.LIFT, origin.y)
		)
		. affine_inverse()
	)
	add_child(world)

	for index in side * side:
		@warning_ignore("integer_division")
		var coords: Vector2i = (
			chunk + Vector2i(index % side - WORLD_RINGS, index / side - WORLD_RINGS)
		)

		world.add_child(WildsChunkView.build(WildsChunkBuilder.build(terrain, coords)))


func _add_hill(at: Array) -> void:
	var area: Rect2 = Rect2(
		Vector2(at[0], at[1]) * KeepPlan.TILE, Vector2(at[2], at[3]) * KeepPlan.TILE
	)

	_add_ground(area, at[4] * KeepPlan.LEVEL)


func _add_ground(area: Rect2, top: float) -> void:
	var ground: CSGBox3D = CSGBox3D.new()
	var tall: float = top + 1.0

	ground.material = DungeonSurfaces.cold(DungeonSurfaces.of("soil"))
	ground.size = Vector3(area.size.x, tall, area.size.y)
	ground.position = Vector3(area.get_center().x, top - tall * 0.5 - 0.06, area.get_center().y)
	add_child(ground)


func _add_armors(post: Dictionary) -> void:
	var room: Dictionary = _keep.plan.room_named(post["room"])

	if not room.is_empty():
		post["who"].map(_add_armor.bind(room["level"]))


func _add_armor(who: Array, level: int) -> void:
	var armor: LivingArmorModel = STATUE_SCENE.instantiate()

	armor.role = who[1]
	armor.rest_pose = who[3] if who.size() > 3 else ""
	armor.position = KeepPlan.spot_of(KeepPlan.to_cell(who[0], level))
	armor.basis = KeepRooms.turn_to(Vector2(who[2][0], who[2][1]))
	add_child(armor)


## O chefe à espera, só na foto: no jogo quem o põe ali é o catálogo.
func _seat_knight() -> void:
	if not _keep.regions.has("H"):
		return

	var throne: Node3D = _keep.regions["H"].get_node(^"Throne")
	var knight: Node3D = KNIGHT_SCENE.instantiate()

	knight.transform = throne.transform.translated_local(Vector3(0.0, 0.2, KNIGHT_AHEAD))
	knight.scale = Vector3.ONE * KNIGHT_SIZE
	add_child(knight)

	var player: AnimationPlayer = knight.get_node(^"AnimationPlayer")

	player.get_animation_library(&"").add_animation(&"Sit", SITTING.get_animation(&"Sitting_Idle"))
	player.play(&"Sit")


## Peças, triângulos, desenhos e luzes do que foi montado (basta --headless, com --views=).
func _print_weight() -> void:
	var drawn: Array[Node] = _keep.find_children("*", "MultiMeshInstance3D", true, false)
	var triangles: int = 0
	var pieces: int = 0
	var draws: int = 0

	for shown: MultiMeshInstance3D in drawn:
		@warning_ignore("integer_division")
		triangles += shown.multimesh.instance_count * shown.multimesh.mesh.get_faces().size() / 3
		pieces += shown.multimesh.instance_count
		draws += shown.multimesh.mesh.get_surface_count()

	print(
		(
			"MEASURE pieces=%d triangles=%d draws=%d lights=%d statues=%d"
			% [
				pieces,
				triangles,
				draws,
				_keep.find_children("*", "Light3D", true, false).size(),
				_keep.find_children("*", "LivingArmorModel", true, false).size(),
			]
		)
	)


func _run() -> void:
	for view in _arguments.get("--views", "").split(";", false):
		await _shoot(view.get_slice(":", 0), view.get_slice(":", 1).split_floats(","))

	get_tree().quit()


func _shoot(view: String, eye: PackedFloat64Array) -> void:
	var path: String = _arguments["--shot-out"].get_basename() + "_" + view + ".png"
	var is_top: bool = view.begins_with(TOP_VIEW)

	_camera.projection = (
		Camera3D.PROJECTION_ORTHOGONAL if is_top else Camera3D.PROJECTION_PERSPECTIVE
	)
	_camera.position = Vector3(eye[0], eye[1] + (0.0 if is_top else EYE_HEIGHT), eye[2])
	_camera.rotation_degrees = Vector3(-90, 0, 0) if is_top else Vector3(eye[4], eye[3], 0)

	if is_top:
		_camera.size = eye[3]

	await get_tree().create_timer(SETTLE_SECONDS).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	print(
		(
			"SHOT %s calls=%d tris_m=%.2f"
			% [
				view,
				Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
				Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000000.0,
			]
		)
	)
