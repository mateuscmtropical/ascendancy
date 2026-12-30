class_name SparkFan
extends MeshInstance3D
## O choque da Brinebell: raios tortos que saem do meio e correm pelo chão até a borda do golpe,
## trocam de desenho umas vezes e somem. Só a vista; quem fere é o golpe. Números do Claude.

const BOLTS: int = 11
const LINKS: int = 7
const WIDTH: float = 0.055
const SECONDS: float = 0.34
const REDRAW_SECONDS: float = 0.055
const CROOKED: float = 0.34
const COLOR: Color = Color(0.45, 1.0, 0.92)
const GLOW: float = 3.2

static var _look: StandardMaterial3D

var _reach: float = 1.0
var _high: float = 1.0
var _left: float = SECONDS
var _redraw: float = 0.0


## high: de que altura os raios descem; reach: até onde vão, em metros.
static func burst(world: Node, spot: Vector3, high: float, reach: float) -> SparkFan:
	var fan: SparkFan = SparkFan.new()

	if _look == null:
		_look = StandardMaterial3D.new()
		_look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_look.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_look.cull_mode = BaseMaterial3D.CULL_DISABLED
		_look.vertex_color_use_as_albedo = true
		_look.albedo_color = Color(COLOR * GLOW, 1.0)

	fan._reach = reach
	fan._high = high
	fan.mesh = ImmediateMesh.new()
	fan.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fan.top_level = true
	fan.position = spot
	world.add_child(fan)
	fan._draw()

	return fan


func _process(delta: float) -> void:
	_left -= delta
	_redraw -= delta

	if _left <= 0.0:
		queue_free()
	elif _redraw <= 0.0:
		_draw()


func _draw() -> void:
	var lines: ImmediateMesh = mesh as ImmediateMesh
	var first: float = randf() * TAU

	_redraw = REDRAW_SECONDS
	lines.clear_surfaces()
	lines.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _look)

	for bolt in BOLTS:
		_bolt(lines, first + TAU * bolt / BOLTS + randf_range(-0.2, 0.2))

	lines.surface_end()


## Desce do corpo ao chão no primeiro terço e corre rente a ele até a borda.
func _bolt(lines: ImmediateMesh, turn: float) -> void:
	var way: Vector3 = Vector3(sin(turn), 0.0, cos(turn))
	var side: Vector3 = Vector3(way.z, 0.0, -way.x)
	var last: Vector3 = Vector3.UP * _high
	var light: float = _left / SECONDS

	for link in range(1, LINKS + 1):
		var share: float = float(link) / LINKS
		var spot: Vector3 = way * _reach * share + side * randf_range(-CROOKED, CROOKED)
		var wide: float = WIDTH * (1.25 - share)

		spot.y = maxf(_high * (1.0 - share * 2.4), 0.0) + randf_range(0.04, 0.16)
		_ribbon(lines, last, spot, side * wide, light)
		_ribbon(lines, last, spot, Vector3.UP * wide, light)
		last = spot


static func _ribbon(
	lines: ImmediateMesh, from: Vector3, to: Vector3, wide: Vector3, light: float
) -> void:
	for corner: Vector3 in [from - wide, from + wide, to + wide, from - wide, to + wide, to - wide]:
		lines.surface_set_color(Color(light, light, light))
		lines.surface_add_vertex(corner)
