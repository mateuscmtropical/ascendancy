extends Node3D
## Palco leve da rua de Glasshaven e da fazenda de Westfold (--place=westfold), com a luz do jogo e
## só o chão do mundo em volta: serve para ver uma peça sozinha ou o lugar inteiro pelo Vulkan por
## software. Argumentos (depois de --):
## --shot-out=<png> --eyes=<nome:x,norte,altura,alvo x,alvo norte,alvo altura;...> nos eixos da
## planta (metros a partir do portão; em Westfold, do meio do elo, de frente para ele)
## [--models=<peça,peça> [--art=<pasta de art/>]] [--time-of-day=<0 a 1>]. Sem --models monta o
## lugar com o chão, a gente e as luzes, e --around=<x,norte> escolhe o meio do chão mostrado.
## --place=camp ou fort mostra o acampamento ou o forte dos bandidos, com os bandos nas barracas e a
## casa do líder, nos eixos dela (norte = para dentro); --open a deixa aberta e --camp=<0 a 4>
## escolhe qual dos acampamentos. --span=<pedaços> é o lado do chão mostrado.
## --contact liga a sombra de contato e --ssr o reflexo de tela.
## Imprime desenhos e triângulos de cada vista.

const OFFSCREEN_POSITION: Vector2i = Vector2i(-20000, -20000)
const MODEL_PATH: String = "res://art/%s/%s.gltf"
const SETTLE_FRAMES: int = 30
const CAMP_BY_NAME: Dictionary[String, WildsPlace.Kind] = {
	"camp": WildsPlace.Kind.CAMP, "fort": WildsPlace.Kind.STRONGHOLD
}

## Os eixos da planta no mundo (sem o lugar montado, a origem).
var _frame: Transform3D = Transform3D.IDENTITY
## Guardado aqui: o lugar só tem o Callable da altura, e ele não segura o terreno vivo.
var _terrain: WildsTerrain = WildsTerrain.new(Wilds.DEFAULT_SEED, 0, WildsClearing.hub_default())

@onready var _camera: Camera3D = $Camera


func _ready() -> void:
	var models: PackedStringArray = _argument("--models=", "").split(",", false)
	var folder: String = _argument("--art=", "glasshaven")

	DisplayServer.window_set_position(OFFSCREEN_POSITION)
	add_child(WorldCompositor.new($WorldEnvironment, $DayNight.sun))
	ContactShadow.set_on("--contact" in OS.get_cmdline_user_args())
	$WorldEnvironment.environment.ssr_enabled = "--ssr" in OS.get_cmdline_user_args()

	for model in models:
		add_child((load(MODEL_PATH % [folder, model]) as PackedScene).instantiate())

	if models.is_empty():
		_build_place()
	else:
		add_child(_field())

	_run.call_deferred()


## O lugar inteiro, com gente, luzes e o chão do mundo em volta dele.
func _build_place() -> void:
	var around: PackedFloat64Array = _argument("--around=", "0,60").split_floats(",")
	var wanted: String = _argument("--place=", "")
	var smoke: ChimneySmoke = ChimneySmoke.new()
	var span: int = int(_argument("--span=", "6"))

	WildsFarGrass.open_world(Wilds.DEFAULT_SEED, _terrain.clearing)

	if wanted == "westfold":
		_raise_farm()
	elif wanted in CAMP_BY_NAME:
		_raise_camp(CAMP_BY_NAME[wanted])
	else:
		_raise_street()

	_camera.position = _frame.origin

	for index in span * span:
		@warning_ignore("integer_division")
		var chunk: Vector2i = (
			WildsChunk.coords_of(_frame.origin.x + around[0], _frame.origin.z - around[1])
			+ Vector2i(index % span, index / span)
			- Vector2i.ONE * (span / 2)
		)
		var view: WildsChunkView = WildsChunkView.build(WildsChunkBuilder.build(_terrain, chunk))

		add_child(view)
		view.set_shadowed(true)

	smoke.day_night = $DayNight
	add_child(smoke)


func _raise_street() -> void:
	var place: WildsPlace = GlasshavenSite.place_among(_terrain.clearing.pads.places)
	var street: Glasshaven = Glasshaven.new(place, $DayNight, _camera)

	_frame.origin = street.position
	add_child(street)
	add_child(ArchesView.new(_terrain.height_at, $DayNight, _camera))


## A fazenda com os bichos dela parados onde nascem (sem herói, ninguém acorda).
func _raise_farm() -> void:
	var farm: Westfold = Westfold.new(_terrain.height_at, $DayNight, _camera)

	_frame = farm.transform
	add_child(farm)

	for pen in farm.beast_pens(_terrain.height_at):
		for index in pen.spots.size():
			_stand_beast(pen, index)


## Os bandos parados onde nascem, cada um virado para a fogueira.
func _raise_camp(kind: WildsPlace.Kind) -> void:
	var camps: Array[WildsPlace] = CampBands.camps_among(_terrain.clearing.pads.places).filter(
		func(place: WildsPlace) -> bool: return place.kind == kind
	)
	var camp: WildsPlace = camps[int(_argument("--camp=", "0"))]
	var house: CampHouse = CampHouse.make(camp, _terrain.height_at)

	_frame = house.transform
	add_child(house)

	if "--open" in OS.get_cmdline_user_args():
		for leaf in house._leaves:
			leaf.rotation_degrees.y = CampHouse.OPEN_DEGREES * leaf.get_meta(&"side")

	for band in CampBands.bands_of(camp):
		for index in band.headcount:
			var man: Creature = Creature.new()
			var is_chief: bool = band.has_leader and index == 0
			var at: Vector2 = (
				Vector2(band.spot.x, band.spot.z)
				+ Vector2.from_angle(TAU * index / band.headcount) * band.spread
			)

			man.species = Creature.Species.BANDIT_CHIEF if is_chief else band.species
			man.ground = _terrain.height_at
			man.position = Vector3(at.x, _terrain.height_at(at.x, at.y), at.y)
			man.rotation.y = WildsPlaceSink.yaw_toward(camp.center - at) + PI
			add_child(man)


func _stand_beast(pen: CreaturePen, index: int) -> void:
	var beast: Creature = Creature.new()
	var at: Vector2 = pen.spots[index]

	beast.species = pen.species
	beast.ground = pen.floor_at
	beast.tactics = ArmorTactics.of_role(pen.roles[index])
	beast.position = Vector3(at.x, pen.floor_at(at.x, at.y), at.y)
	beast.rotation_degrees.y = pen.facings[index] if not pen.facings.is_empty() else index * 80.0
	add_child(beast)


func _run() -> void:
	var output: String = _argument("--shot-out=", "user://haven.png").trim_suffix(".png")

	for eye in _argument("--eyes=", "").split(";", false):
		var parts: PackedStringArray = eye.split(":")

		await _shoot(parts[1].split_floats(","), output + "_%s.png" % parts[0])

	get_tree().quit()


func _shoot(numbers: PackedFloat64Array, path: String) -> void:
	_camera.look_at_from_position(
		_frame * Vector3(numbers[0], numbers[2], -numbers[1]),
		_frame * Vector3(numbers[3], numbers[5], -numbers[4])
	)

	for _frame in SETTLE_FRAMES:
		await get_tree().process_frame

	await RenderingServer.frame_post_draw

	print(
		(
			"SHOT %s draws=%d triangles=%d"
			% [
				path.get_file(),
				RenderingServer.get_rendering_info(
					RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME
				),
				RenderingServer.get_rendering_info(
					RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME
				)
			]
		)
	)
	get_viewport().get_texture().get_image().save_png(path)


func _field() -> MeshInstance3D:
	var field: MeshInstance3D = MeshInstance3D.new()
	var plane: PlaneMesh = PlaneMesh.new()
	var grass: StandardMaterial3D = StandardMaterial3D.new()

	grass.albedo_color = Color(0.3, 0.5, 0.2)
	plane.size = Vector2(900.0, 900.0)
	plane.material = grass
	field.mesh = plane
	field.position.y = -0.7

	return field


func _argument(prefix: String, fallback: String) -> String:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with(prefix):
			return argument.trim_prefix(prefix)

	return fallback
