class_name HallMoon
extends Node3D
## O luar de um salão da masmorra fechada: um feixe de poeira por vitral do lado da lua, a mancha
## dele no piso, e as luzes de cima, as únicas com sombra (sem elas nenhum corpo pisava o chão): uma
## debaixo de cada lustre e as que o HallsDressing.KEYS põe onde não há lustre. Cores, forças e
## alturas são do Claude.

const SHAFT: Shader = preload("res://art/shaders/cave_shaft.gdshader")
const NOISE: Texture2D = preload("res://art/materials/cave_noise.tres")
## Para onde a lua ilumina: vem do nordeste, alta. Só as janelas viradas para ela têm feixe.
const WAY: Vector3 = Vector3(-0.45, -0.75, 0.48)
const FACES_IT: float = 0.3
const COLOR: Color = Color(0.62, 0.76, 1.0)
## O feixe: comprimento, força, e de quão longe se vê.
const LONG: float = 15.0
const STRENGTH: float = 0.16
const SEEN: Vector2 = Vector2(46.0, 72.0)
const BEAM_SIDES: int = 20
## Embaixo o feixe é mais largo que na janela.
const SPREAD: float = 1.3
## A mancha no piso: a luz fica isto atrás do vidro, e a força dela.
const BEHIND: float = 6.0
const POOL_ENERGY: float = 9.0
const POOL_REACH: float = 27.0
## Debaixo do lustre: quanto abaixo do gancho, abertura, alcance, cor e força.
const CORONA: String = "halls_corona"
const LAMP_DROP: float = 5.9
const LAMP_ANGLE: float = 67.0
const LAMP_REACH: float = 21.0
const LAMP_COLOR: Color = Color(1.0, 0.74, 0.46)
const LAMP_ENERGY: float = 11.0
const FADE: Vector2 = Vector2(58.0, 14.0)

static var _beam_mesh: CylinderMesh


## O luar do cômodo title, com pieces já postas ([peça, lugar]).
static func over(title: String, pieces: Array) -> HallMoon:
	var moon: HallMoon = HallMoon.new()
	var openings: Array = HallsPlan.openings_of(title).filter(
		func(opening: Array) -> bool:
			return (opening[1] as Vector2).dot(Vector2(WAY.x, WAY.z)) > FACES_IT
	)

	moon.name = "Moon"

	if not openings.is_empty():
		moon.add_child(_beams(openings))
		openings.map(func(opening: Array) -> void: moon.add_child(_pool(opening)))

	for piece: Array in pieces.filter(func(one: Array) -> bool: return one[0] == CORONA):
		var ring: Vector3 = piece[1].origin + Vector3.DOWN * LAMP_DROP

		moon.add_child(
			_lamp(ring, ring + Vector3.DOWN, LAMP_ANGLE, LAMP_REACH, LAMP_COLOR, LAMP_ENERGY)
		)

	for key: Array in HallsDressing.KEYS.filter(func(one: Array) -> bool: return one[0] == title):
		moon.add_child(_lamp(key[1], key[2], key[3], key[4], key[5], key[6]))

	return moon


## opening: [meio do vidro, para dentro (x, z), raio dele].
static func _beams(openings: Array) -> MultiMeshInstance3D:
	var shown: MultiMeshInstance3D = MultiMeshInstance3D.new()
	var tilt: Basis = Basis(Quaternion(Vector3.DOWN, WAY.normalized()))

	shown.name = "Beams"
	shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shown.multimesh = MultiMesh.new()
	shown.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	shown.multimesh.mesh = _beam()
	shown.multimesh.instance_count = openings.size()

	for index in openings.size():
		var wide: float = openings[index][2]
		var spot: Vector3 = openings[index][0] + WAY.normalized() * LONG * 0.5

		shown.multimesh.set_instance_transform(
			index, Transform3D(tilt * Basis.from_scale(Vector3(wide, 1.0, wide)), spot)
		)

	return shown


static func _beam() -> CylinderMesh:
	if _beam_mesh == null:
		var look: ShaderMaterial = ShaderMaterial.new()

		look.shader = SHAFT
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


static func _pool(opening: Array) -> SpotLight3D:
	var from: Vector3 = opening[0] - WAY.normalized() * BEHIND
	var angle: float = rad_to_deg(atan2(opening[2], BEHIND))
	var light: SpotLight3D = _lamp(from, opening[0], angle, POOL_REACH, COLOR, POOL_ENERGY)

	light.shadow_enabled = false

	return light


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
