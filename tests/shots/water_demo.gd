class_name WaterDemo
extends RefCounted
## Cenas de conferência da água para os prints (tests/shots/wilds_shots.gd, --water-demo=nome):
## `hits` (batidas de várias forças), `debris` (madeira e pedra caindo no rio), `crater` (cratera
## cavada no rio que enche de volta) e `blast` (o choque de uma explosão). Roda no ponto da água
## a --demo-distance metros à frente da câmera.

const DEBRIS_HEIGHT: float = 3.0
const DEBRIS_SIZE: Vector3 = Vector3(1.6, 0.35, 0.5)
const CRATER_RADIUS: float = 9.0
const CRATER_DEPTH: float = 3.0
const BLAST_ENERGY: float = 3000.0
const BLAST_RADIUS: float = 14.0
## Quanto esperar (s) depois de cada cena, para o print pegar o meio do efeito.
const WAIT_BY_DEMO: Dictionary[String, float] = {
	"hits": 0.9,
	"debris": 4.0,
	"crater": 7.0,
	"blast": 0.8,
}


static func run(
	demo: String, world: OpenWorld, camera: Camera3D, arguments: Dictionary[String, String]
) -> void:
	var tree: SceneTree = camera.get_tree()
	var distance: float = arguments.get("--demo-distance", "12").to_float()
	var spot: Vector3

	_place_camera(world, camera, arguments)
	spot = _water_ahead(world, camera, distance)

	if is_nan(spot.y):
		print("WATERDEMO sem água a ", distance, " m")

		return

	match demo:
		"hits":
			_hits(world, spot)
		"debris":
			_debris(world, spot)
		"crater":
			world.scars.dig_crater(spot, CRATER_RADIUS, CRATER_DEPTH)
		"blast":
			world.water.shock_at(Impact.new(spot, Vector3.DOWN, BLAST_RADIUS, BLAST_ENERGY))

	await tree.create_timer(WAIT_BY_DEMO.get(demo, 0.3)).timeout


## --demo-eye-height=m põe a câmera a m metros do chão e --demo-pitch=graus a inclina.
static func _place_camera(
	world: OpenWorld, camera: Camera3D, arguments: Dictionary[String, String]
) -> void:
	var position: Vector3 = camera.global_position
	var rotation: Vector3 = camera.global_rotation

	if arguments.has("--demo-eye-height"):
		position.y = (
			world.streamer.height_at(position.x, position.z)
			+ arguments["--demo-eye-height"].to_float()
		)
		camera.global_position = position

	if arguments.has("--demo-pitch"):
		rotation.x = deg_to_rad(arguments["--demo-pitch"].to_float())
		camera.global_rotation = rotation


## O ponto da água distance metros à frente da câmera (y NAN onde não há água).
static func _water_ahead(world: OpenWorld, camera: Camera3D, distance: float) -> Vector3:
	var ahead: Vector3 = -camera.global_basis.z
	var flat: Vector2 = Vector2(ahead.x, ahead.z).normalized()
	var spot: Vector3 = camera.global_position + Vector3(flat.x, 0.0, flat.y) * distance
	var level: float = world.water.level_at(spot)

	spot.y = level if level != WildsRivers.NO_WATER else NAN

	return spot


static func _hits(world: OpenWorld, spot: Vector3) -> void:
	var strengths: PackedFloat32Array = PackedFloat32Array([0.4, 1.2, 2.2, 3.4])

	for index in strengths.size():
		world.water.splash_at(
			spot + Vector3(index * 3.0 - 4.0, 0.0, index % 2 * 2.0), strengths[index]
		)


static func _debris(world: OpenWorld, spot: Vector3) -> void:
	var wood: StandardMaterial3D = StandardMaterial3D.new()
	var stone: StandardMaterial3D = StandardMaterial3D.new()

	wood.albedo_color = Color(0.55, 0.36, 0.2)
	stone.albedo_color = Color(0.5, 0.5, 0.52)

	for index in 3:
		_drop(
			world,
			spot + Vector3(index * 1.6 - 3.0, DEBRIS_HEIGHT, 0.0),
			Destruction.Substance.WOOD,
			wood
		)
		_drop(
			world,
			spot + Vector3(index * 1.6 - 3.0, DEBRIS_HEIGHT, 2.0),
			Destruction.Substance.STONE,
			stone
		)


static func _drop(
	world: OpenWorld, at: Vector3, substance: Destruction.Substance, material: Material
) -> void:
	var piece: BreakablePiece = BreakablePiece.make_box(DEBRIS_SIZE, substance, material)

	world.add_child(piece)
	piece.global_position = at
	piece.break_free()
