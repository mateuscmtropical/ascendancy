class_name LinkBasket
extends LakeFerry
## O cesto do cabo que desce do alto do elo caído até o trapiche da ilha, por cima das árvores. Só
## se chama de baixo depois de alguém ter descido nele uma vez: quem sobe pela escada ganha o
## atalho, como nos elevadores de Dark Souls. Fica guardado no arquivo do progresso
## (BossLedger.path). Números do Claude.

const SECTION: String = "drowned_link"
const KEY: String = "basket"
const BASKET: PackedScene = preload("res://art/old_barrow/basket.gltf")
const PACE: float = 15.0
const HANGS: float = 3.42
const SAG: float = 5.0
const INSIDE: Vector3 = Vector3(1.1, 2.6, 1.1)
const WALL: float = 1.0
const ROPE_COLOR: Color = Color(0.48, 0.38, 0.24)
const ROPE_RADIUS: float = 0.045
const PIECES: int = 14

## Alguém já desceu nele: o sino de baixo passa a chamar.
var is_free: bool = false


## top e foot: onde ele para, no mundo.
func _init(top: Vector3, foot: Vector3, listener: Node3D) -> void:
	super([top, foot] as Array[Vector3], listener)
	name = "LinkBasket"
	speed = PACE
	deck = INSIDE
	sag = SAG
	# De costas para a descida: a boca do cesto dá para o tabuado do alto.
	facing = PI
	is_free = was_freed()
	add_child(BASKET.instantiate())
	_wall(Vector3(0.0, -0.08, 0.0), Vector3(2.0, 0.16, 2.0))
	_wall(Vector3(0.0, WALL * 0.5, -1.05), Vector3(1.8, WALL, 0.12))
	_wall(Vector3(-1.05, WALL * 0.5, 0.0), Vector3(0.12, WALL, 1.8))
	_wall(Vector3(1.05, WALL * 0.5, 0.0), Vector3(0.12, WALL, 1.8))
	add_child(_rope(Vector3(0.0, 1.0, 0.0), Vector3(0.0, HANGS, 0.0)))
	arrived.connect(_on_arrived)


static func was_freed() -> bool:
	var file: ConfigFile = ConfigFile.new()

	return file.load(BossLedger.path) == OK and file.get_value(SECTION, KEY, false)


## O cabo em que ele corre, no mundo (o dono o põe na cena).
func cable() -> Node3D:
	var whole: Node3D = Node3D.new()

	whole.name = "Cable"
	whole.top_level = true

	for index in PIECES:
		whole.add_child(
			_rope(
				spot_at(float(index) / PIECES) + Vector3.UP * HANGS,
				spot_at(float(index + 1) / PIECES) + Vector3.UP * HANGS
			)
		)

	return whole


func _on_arrived(at: int) -> void:
	if at == 1 and not is_free:
		is_free = true
		_keep()


func _keep() -> void:
	var file: ConfigFile = ConfigFile.new()

	file.load(BossLedger.path)
	file.set_value(SECTION, KEY, true)

	# Sem disco o jogo segue igual; só a lembrança se perde.
	if file.save(BossLedger.path) != OK:
		push_error("Could not save the basket to %s" % BossLedger.path)


func _wall(at: Vector3, size: Vector3) -> void:
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()

	box.size = size
	shape.shape = box
	shape.position = at
	add_child(shape)


static func _rope(from: Vector3, to: Vector3) -> MeshInstance3D:
	var shown: MeshInstance3D = MeshInstance3D.new()
	var line: CylinderMesh = CylinderMesh.new()
	var fiber: StandardMaterial3D = StandardMaterial3D.new()
	var span: Vector3 = to - from

	line.top_radius = ROPE_RADIUS
	line.bottom_radius = ROPE_RADIUS
	line.height = span.length()
	line.radial_segments = 6
	line.rings = 0
	fiber.albedo_color = ROPE_COLOR
	line.material = fiber
	shown.mesh = line
	shown.transform = Transform3D(
		Basis(Quaternion(Vector3.UP, span.normalized())), (from + to) * 0.5
	)

	return shown
