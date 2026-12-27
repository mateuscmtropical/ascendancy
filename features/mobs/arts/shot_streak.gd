class_name ShotStreak
extends MeshInstance3D
## O risco atrás do que voa (CreatureArrow, ArmorSpells): cresce com o caminho andado e segue a
## direção dele. Uma malha só para todos; só desenho.

const LENGTH: float = 1.5
const SIDES: int = 6

static var _worn: Dictionary[Color, StandardMaterial3D] = {}
static var _cone: CylinderMesh

var _last: Vector3
var _width: float
var _flown: float = 0.0


func _init(color: Color, width: float) -> void:
	_width = width

	if _cone == null:
		_cone = CylinderMesh.new()
		_cone.top_radius = 1.0
		_cone.bottom_radius = 0.0
		_cone.height = 1.0
		_cone.radial_segments = SIDES
		_cone.rings = 1
		_cone.cap_top = false
		_cone.cap_bottom = false

	if not _worn.has(color):
		_worn[color] = StandardMaterial3D.new()
		_worn[color].shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_worn[color].transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_worn[color].blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_worn[color].albedo_color = color

	mesh = _cone
	material_override = _worn[color]
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	top_level = true
	visible = false


func _ready() -> void:
	_last = (get_parent() as Node3D).global_position


func _process(_delta: float) -> void:
	var here: Vector3 = (get_parent() as Node3D).global_position
	var moved: Vector3 = here - _last
	var long: float

	if moved.length_squared() < 0.0001:
		return

	_flown += moved.length()
	_last = here
	long = minf(_flown, LENGTH)
	visible = true
	# O cone fica de pé: a boca dele vai para a frente.
	global_transform = Transform3D(
		Basis(Quaternion(Vector3.UP, moved.normalized())).scaled_local(
			Vector3(_width, long, _width)
		),
		here - moved.normalized() * long * 0.5
	)
