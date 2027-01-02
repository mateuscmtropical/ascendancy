class_name HallMoon
extends Node3D
## O luar de um salão da masmorra fechada: um feixe de poeira por vitral do lado da lua, o desenho
## dele no piso, e as luzes de cima, as únicas com sombra (sem elas nenhum corpo pisava o chão): uma
## debaixo de cada lustre e as que o HallsDressing.KEYS põe onde não há lustre. Cores, forças e
## alturas são do Claude.

const SHAFT: Shader = preload("res://art/shaders/cave_shaft.gdshader")
const NOISE: Texture2D = preload("res://art/materials/cave_noise.tres")
## Para onde a lua ilumina: vem do nordeste, alta. Só as janelas viradas para ela têm feixe.
const WAY: Vector3 = Vector3(-0.45, -0.75, 0.48)
const FACES_IT: float = 0.3
## Onde nenhum vidro dá para a lua, a claridade do céu entra por aqui: a rosácea do fundo da cripta.
const SKY_BY_ROOM: Dictionary[String, Vector3] = {"Crypt": Vector3(0.0, -0.64, -0.768)}
const COLOR: Color = Color(0.62, 0.76, 1.0)
## O feixe: comprimento da malha, quanto passa do chão (some antes de acabar), força, e de quão
## longe se vê.
const LONG: float = 15.0
const PAST_THE_FLOOR: float = 1.41
const STRENGTH: float = 0.16
const SEEN: Vector2 = Vector2(46.0, 72.0)
const BEAM_SIDES: int = 20
## Embaixo o feixe é mais largo que na janela.
const SPREAD: float = 1.3
## A luz do feixe: fica isto atrás do vidro, e a força dela.
const BEHIND: float = 6.0
const POOL_ENERGY: float = 19.0
const POOL_REACH: float = 27.0
## O vitral desenhado no chão (tools_src/bake_moon_panes.py): os metros que o desenho da janela
## cobre e quanto o meio dele fica acima do meio do vidro; o da rosácea, em raios dela.
const WINDOW_PANES: Texture2D = preload("res://art/dungeons/moon_window.png")
const ROSE_PANES: Texture2D = preload("res://art/dungeons/moon_rose.png")
const WINDOW_PICTURE: Vector2 = Vector2(4.0, 8.0)
const WINDOW_ABOVE: float = 0.5
const ROSE_PICTURE: float = 2.96
## O desenho no chão e o feixe se pintam antes de tudo que é transparente: pintados depois, o vitral
## saía por cima da labareda do braseiro, e o luar a deixava rosa.
const PANES_TURN: int = -4
const BEAMS_TURN: int = -3
## Pinta do chão a esta altura (m) de quem passa, só no que olha para cima.
const PANES_DEEP: float = 2.6
const PANES_LIFT: float = 0.8
const PANES: Shader = preload("res://art/shaders/moon_panes.gdshader")
## Debaixo do lustre: quanto abaixo do gancho (no tamanho 1), abertura, alcance, cor e força.
const CORONA: String = "halls_corona"
const LAMP_DROP: float = 5.9
const LAMP_ANGLE: float = 67.0
const LAMP_REACH: float = 21.0
const LAMP_COLOR: Color = Color(1.0, 0.74, 0.46)
const LAMP_ENERGY: float = 18.0
const FADE: Vector2 = Vector2(58.0, 14.0)

static var _beam_mesh: CylinderMesh
static var _pane_boxes: Dictionary[Texture2D, BoxMesh] = {}

## Onde caem os feixes e, por desenho de vitral, a caixa de cada um deles no chão.
var beams: Array = []
var panes: Dictionary[Texture2D, Array] = {}


## O luar do cômodo title, com pieces já postas ([peça, lugar]).
static func over(title: String, pieces: Array) -> HallMoon:
	var moon: HallMoon = HallMoon.new()
	var way: Vector3 = SKY_BY_ROOM.get(title, WAY).normalized()
	var level: float = HallsPlan.ROOMS[title]["level"]
	var openings: Array = HallsPlan.openings_of(title).filter(
		func(opening: Array) -> bool:
			return (opening[1] as Vector2).dot(Vector2(way.x, way.z)) > FACES_IT
	)

	moon.name = "Moon"

	if not openings.is_empty():
		moon.beams = openings.map(_beam_of.bind(way, level))
		moon.add_child(_drawing("Beams", _beam(), moon.beams))
		openings.map(func(opening: Array) -> void: moon.add_child(_pool(opening, way)))

		for picture: Texture2D in [WINDOW_PANES, ROSE_PANES]:
			moon.panes[picture] = openings.filter(_is_drawn_as.bind(picture)).map(
				_pane_of.bind(way, level)
			)
			moon.add_child(_drawing("Panes", _pane_box(picture), moon.panes[picture]))

	for piece: Array in pieces.filter(func(one: Array) -> bool: return one[0] == CORONA):
		var lamp: Vector3 = lamp_under(piece[1])

		moon.add_child(
			_lamp(lamp, lamp + Vector3.DOWN, LAMP_ANGLE, LAMP_REACH, LAMP_COLOR, LAMP_ENERGY)
		)

	for key: Array in HallsDressing.KEYS.filter(func(one: Array) -> bool: return one[0] == title):
		moon.add_child(_lamp(key[1], key[2], key[3], key[4], key[5], key[6]))

	return moon


## Onde fica a luz do lustre pendurado em hook: abaixo do aro, por maior que ele seja. Dentro dele,
## os braços cobriam o salão de sombra.
static func lamp_under(hook: Transform3D) -> Vector3:
	return hook * (Vector3.DOWN * LAMP_DROP)


static func _drawing(shown_as: String, mesh: Mesh, places: Array) -> MultiMeshInstance3D:
	var shown: MultiMeshInstance3D = MultiMeshInstance3D.new()

	shown.name = shown_as
	shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shown.multimesh = MultiMesh.new()
	shown.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	shown.multimesh.mesh = mesh
	shown.multimesh.instance_count = places.size()

	for index in places.size():
		shown.multimesh.set_instance_transform(index, places[index])

	return shown


## opening: [meio do vidro, para dentro (x, z), raio dele, se é rosácea].
static func _beam_of(opening: Array, way: Vector3, level: float) -> Transform3D:
	var from: Vector3 = opening[0]
	var wide: float = opening[2]
	var long: float = (from.y - level) / -way.y * PAST_THE_FLOOR
	var tilt: Basis = Basis(Quaternion(Vector3.DOWN, way))

	return Transform3D(
		tilt * Basis.from_scale(Vector3(wide, long / LONG, wide)), from + way * long * 0.5
	)


static func _beam() -> CylinderMesh:
	if _beam_mesh == null:
		var look: ShaderMaterial = ShaderMaterial.new()

		look.shader = SHAFT
		look.render_priority = BEAMS_TURN
		look.set_shader_parameter(&"dust_noise", NOISE)
		look.set_shader_parameter(&"shaft_color", COLOR)
		look.set_shader_parameter(&"strength", STRENGTH)
		look.set_shader_parameter(&"height", LONG)
		look.set_shader_parameter(&"seen_from", SEEN)
		_beam_mesh = CylinderMesh.new()
		_beam_mesh.top_radius = 1.0
		_beam_mesh.bottom_radius = SPREAD
		_beam_mesh.height = LONG
		_beam_mesh.radial_segments = BEAM_SIDES
		_beam_mesh.cap_top = false
		_beam_mesh.cap_bottom = false
		_beam_mesh.material = look

	return _beam_mesh


static func _pool(opening: Array, way: Vector3) -> SpotLight3D:
	var from: Vector3 = opening[0] - way * BEHIND
	var angle: float = rad_to_deg(atan2(opening[2], BEHIND))
	var light: SpotLight3D = _lamp(from, opening[0], angle, POOL_REACH, COLOR, POOL_ENERGY)

	light.shadow_enabled = false

	return light


static func _is_drawn_as(opening: Array, picture: Texture2D) -> bool:
	return opening[3] == (picture == ROSE_PANES)


## A caixa do desenho de um vidro, deitada para onde a luz corre: o pé da janela cai mais perto
## dela.
static func _pane_of(opening: Array, way: Vector3, level: float) -> Transform3D:
	var is_rose: bool = opening[3]
	var inward: Vector3 = Vector3(opening[1].x, 0.0, opening[1].y)
	var size: Vector2 = Vector2.ONE * opening[2] * ROSE_PICTURE if is_rose else WINDOW_PICTURE
	var middle: Vector3 = opening[0] + Vector3.UP * (0.0 if is_rose else WINDOW_ABOVE)

	return Transform3D(
		Basis(
			inward.cross(Vector3.UP) * size.x,
			Vector3.UP * PANES_DEEP,
			(way - Vector3.UP * way.y) / way.y * size.y
		),
		landing_of(middle, way, level) + Vector3.UP * PANES_LIFT
	)


static func _pane_box(picture: Texture2D) -> BoxMesh:
	if not _pane_boxes.has(picture):
		var look: ShaderMaterial = ShaderMaterial.new()

		look.shader = PANES
		look.render_priority = PANES_TURN
		look.set_shader_parameter(&"panes", picture)
		_pane_boxes[picture] = BoxMesh.new()
		_pane_boxes[picture].material = look

	return _pane_boxes[picture]


## Onde bate no chão a luz que desce de from por way, com o piso do salão em level. O da galeria tem
## dois andares; já fora do salão (a janela do canto, que acerta a parede), vale level.
static func landing_of(from: Vector3, way: Vector3, level: float) -> Vector3:
	var spot: Vector3 = from + way * (from.y - level) / -way.y
	var height: float = HallsGround.height_at(spot.x, spot.z)

	return spot if is_nan(height) else from + way * (from.y - height) / -way.y


static func _lamp(
	from: Vector3, toward: Vector3, angle: float, reach: float, color: Color, energy: float
) -> SpotLight3D:
	var light: SpotLight3D = SpotLight3D.new()
	var way: Vector3 = (toward - from).normalized()

	light.look_at_from_position(from, toward, Vector3.FORWARD if absf(way.y) > 0.99 else Vector3.UP)
	light.light_color = color
	light.light_energy = energy
	light.spot_range = reach
	light.spot_angle = angle
	light.shadow_enabled = true
	light.distance_fade_enabled = true
	light.distance_fade_begin = FADE.x
	light.distance_fade_shadow = FADE.x
	light.distance_fade_length = FADE.y

	return light
