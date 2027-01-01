class_name DungeonFlames
extends MultiMeshInstance3D
## O fogo das tochas, braseiros e fogueiras de uma masmorra: todas as labaredas num desenho só (o
## shader as anima) e uma luz por fogo, acesa dia e noite, que some de longe.

const FLAMES_PER_FIRE: int = 3
const LIGHT_COLOR: Color = Color(1.0, 0.58, 0.26)
## Força da luz por metro de alcance.
const ENERGY_PER_METER: float = 0.32
## A luz nasce no alto da labareda, para o fogo não fazer sombra de si.
const LIGHT_RISE: float = 0.5
const LIGHT_FADE_BEGIN: float = 45.0
const LIGHT_FADE_LENGTH: float = 15.0
const VIEW_RANGE: float = 160.0
## O fogo do chão (FireLook) some a menos de 6 m da câmera para não tapar a luta, e com ele a tocha
## e o braseiro ficavam só na brasa quando o herói chegava. Aqui a labareda só some colada na lente.
const NEAR_FADE: Vector2 = Vector2(0.3, 1.0)
## Dois fogos com esta diferença de altura estão em andares diferentes: cada um tem a luz dele.
const STOREY: float = 3.0

static var _own_mesh: QuadMesh


## fires: peça -> [onde nasce a chama na peça, altura da labareda, alcance da luz em m].
## light_gap: fogo a menos disto (m) de outro maior já aceso no mesmo andar fica sem luz própria.
## force: o quanto estes iluminam a mais que o comum.
static func make(
	pieces: Array, fires: Dictionary[String, Array], light_gap: float = 0.0, force: float = 1.0
) -> DungeonFlames:
	var flames: DungeonFlames = DungeonFlames.new()
	var alight: Array = pieces.filter(func(piece: Array) -> bool: return fires.has(piece[0]))
	# A vela já traz a chama dela na peça (altura 0): só empresta a luz.
	var burning: Array = alight.filter(func(piece: Array) -> bool: return fires[piece[0]][1] > 0.0)

	flames._draw_with(_flame_mesh(), burning.size() * FLAMES_PER_FIRE)

	for index in burning.size() * FLAMES_PER_FIRE:
		@warning_ignore("integer_division")
		var piece: Array = burning[index / FLAMES_PER_FIRE]

		flames._set_tongue(index, _spot_of(piece, fires[piece[0]][0]), fires[piece[0]][1])

	for light: Array in lights_of(alight, fires, light_gap):
		flames._add_light(light[0], light[1], force)

	return flames


## As luzes que ficam: [ponto, alcance], do fogo maior para o menor.
static func lights_of(burning: Array, fires: Dictionary[String, Array], light_gap: float) -> Array:
	var wanted: Array = burning.map(
		func(piece: Array) -> Array:
			return [_spot_of(piece, fires[piece[0]][0]), fires[piece[0]][2]]
	)

	return apart(wanted, light_gap)


## De wanted ([ponto, alcance]), as que não ficam ao lado de outra maior já acesa.
static func apart(wanted: Array, light_gap: float) -> Array:
	wanted.sort_custom(func(one: Array, other: Array) -> bool: return one[1] > other[1])

	return wanted.reduce(
		func(kept: Array, light: Array) -> Array:
			return kept if kept.any(_is_beside.bind(light, light_gap)) else kept + [light],
		[]
	)


static func _is_beside(lit: Array, light: Array, light_gap: float) -> bool:
	var away: Vector3 = light[0] - lit[0]

	return absf(away.y) < STOREY and Vector2(away.x, away.z).length() < light_gap


static func _flame_mesh() -> QuadMesh:
	if _own_mesh == null:
		var material: ShaderMaterial

		_own_mesh = FireLook.for_cell_size(1.0).flame_mesh.duplicate()
		material = _own_mesh.material.duplicate()
		material.set_shader_parameter(&"near_fade_from", NEAR_FADE.x)
		material.set_shader_parameter(&"near_fade_to", NEAR_FADE.y)
		_own_mesh.material = material

	return _own_mesh


static func _spot_of(piece: Array, where: Vector3) -> Vector3:
	return piece[1] + where.rotated(Vector3.UP, deg_to_rad(piece[2]))


func _draw_with(mesh: Mesh, count: int) -> void:
	name = "Flames"
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visibility_range_end = VIEW_RANGE
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = mesh
	multimesh.instance_count = count


func _set_tongue(index: int, spot: Vector3, height: float) -> void:
	var draw: float = fposmod(index * 0.618, 1.0)
	var size: float = height * (0.75 + 0.5 * draw)
	var aside: Vector3 = Vector3(draw - 0.5, 0.0, fposmod(draw * 7.3, 1.0) - 0.5) * height * 0.3

	multimesh.set_instance_transform(
		index, Transform3D(Basis.from_scale(Vector3.ONE * size), spot + aside)
	)
	multimesh.set_instance_custom_data(index, Color(draw * 10.0, 0.0, 0.0, 0.0))


func _add_light(spot: Vector3, reach: float, force: float) -> OmniLight3D:
	var light: OmniLight3D = OmniLight3D.new()

	light.light_color = LIGHT_COLOR
	light.light_energy = ENERGY_PER_METER * reach * force
	light.omni_range = reach
	light.distance_fade_enabled = true
	light.distance_fade_begin = LIGHT_FADE_BEGIN
	light.distance_fade_length = LIGHT_FADE_LENGTH
	light.position = spot + Vector3.UP * LIGHT_RISE
	add_child(light)

	return light
