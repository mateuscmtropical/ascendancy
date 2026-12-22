class_name LinkmiteModel
extends Node3D
## Corpo do Linkmite: cabeça, PLATES placas e cauda (tools_src/westfold_mite.py) numa corrente que
## o código curva. Andando, as placas ondulam; na investida ele fecha em roda e rola; de costas,
## balança com as pernas para cima (LinkmiteTactics diz qual). Sem AnimationPlayer: a pose é conta.

const MODELS: String = "res://art/westfold/%s.gltf"
const PLATES: int = 6
const STEP: float = 0.235
const TAPER: Array[float] = [0.86, 0.98, 1.0, 0.98, 0.9, 0.78]
## Fechado, cada placa dobra este tanto sobre a de trás e a roda fica nesta altura.
const CURL: float = 0.86
const WHEEL_HEIGHT: float = 0.42
const CURL_SPEED: float = 5.0
const ROLL_RADIUS: float = 0.5
const FLIP_SPEED: float = 6.0

static var _meshes: Dictionary[String, Mesh] = {}

var _creature: Creature
var _rings: Array[Node3D] = []
var _wheel: Node3D = Node3D.new()
var _curl: float = 0.0
var _flip: float = 0.0
var _rolled: float = 0.0
var _seconds: float = 0.0
var _last_spot: Vector3


func _ready() -> void:
	_creature = CreatureShape.creature_above(self)
	add_child(_wheel)

	for index in PLATES + 2:
		var piece: String = "mite_plate"
		var ring: MeshInstance3D = MeshInstance3D.new()

		if index == 0 or index == PLATES + 1:
			piece = "mite_head" if index == 0 else "mite_tail"

		ring.mesh = _mesh_of(piece)
		ring.scale = Vector3.ONE * (TAPER[index - 1] if piece == "mite_plate" else 0.86)
		_wheel.add_child(ring)
		_rings.append(ring)

	_pose()


func _process(delta: float) -> void:
	var tactics: LinkmiteTactics = _creature.tactics as LinkmiteTactics if _creature else null
	var is_balled: bool = tactics != null and tactics.is_balled()
	var is_flipped: bool = tactics != null and tactics.is_flipped(_creature)
	var moved: float = global_position.distance_to(_last_spot)

	_last_spot = global_position
	_seconds += delta * (1.0 + moved / maxf(delta, 0.001) * 1.6)
	_curl = move_toward(_curl, 1.0 if is_balled else 0.0, delta * CURL_SPEED)
	_flip = move_toward(_flip, 1.0 if is_flipped else 0.0, delta * FLIP_SPEED)
	_rolled = _rolled + moved / ROLL_RADIUS if is_balled else 0.0

	if _creature != null and _creature.vitals.is_dead():
		_flip = move_toward(_flip, 1.0, delta * FLIP_SPEED * 2.0)

	_pose()


## A corrente de placas no plano y-z, do meio para as pontas; fechada, vira roda.
func _pose() -> void:
	var bend: float = CURL * smoothstep(0.0, 1.0, _curl)
	var spot: Vector2 = Vector2.ZERO
	var heading: float = -bend * (PLATES + 1) * 0.5
	var sum: Vector2 = Vector2.ZERO
	var line: Array[Vector3] = []

	for index in _rings.size():
		line.append(Vector3(spot.x, spot.y, heading))
		sum += spot
		heading += bend
		spot += Vector2(cos(heading - bend * 0.5), -sin(heading - bend * 0.5)) * -STEP

	sum /= _rings.size()

	for index in _rings.size():
		var ripple: float = sin(_seconds * 7.0 - index * 0.9) * (1.0 - _curl)

		_rings[index].position = Vector3(
			ripple * 0.012, line[index].y - sum.y + 0.02 * ripple, line[index].x - sum.x
		)
		_rings[index].rotation = Vector3(line[index].z, 0.0, ripple * 0.06)

	_wheel.position.y = WHEEL_HEIGHT * _curl + 0.62 * sin(_flip * PI * 0.5)
	_wheel.rotation = Vector3(_rolled, 0.0, _flip * (PI + 0.12 * sin(_seconds * 9.0)))


static func _mesh_of(piece: String) -> Mesh:
	if not _meshes.has(piece):
		var model: Node = (load(MODELS % piece) as PackedScene).instantiate()

		_meshes[piece] = (
			(model.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
		)
		model.free()

	return _meshes[piece]
