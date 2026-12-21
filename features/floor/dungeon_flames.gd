class_name DungeonFlames
extends MultiMeshInstance3D
## O fogo das tochas, braseiros e fogueiras de uma masmorra: todas as labaredas num desenho só (o
## shader as anima) e uma luz por fogo, acesa dia e noite, que some de longe. Lanterna e cristal são
## luz sem labareda (altura 0) e podem ter cor própria.

const FLAMES_PER_FIRE: int = 3
const LIGHT_COLOR: Color = Color(1.0, 0.58, 0.26)
## Força da luz por metro de alcance.
const ENERGY_PER_METER: float = 0.32
## A luz nasce no alto da labareda, para o fogo não fazer sombra de si.
const LIGHT_RISE: float = 0.5
const LIGHT_FADE_BEGIN: float = 45.0
const LIGHT_FADE_LENGTH: float = 15.0
const VIEW_RANGE: float = 160.0


## fires: peça -> [onde nasce a chama na peça, altura da labareda (0: sem), alcance da luz em m,
## e, se quiser, a cor da luz].
static func make(pieces: Array, fires: Dictionary[String, Array]) -> DungeonFlames:
	var flames: DungeonFlames = DungeonFlames.new()
	var lit: Array = pieces.filter(func(piece: Array) -> bool: return fires.has(piece[0]))
	var burning: Array = lit.filter(func(piece: Array) -> bool: return fires[piece[0]][1] > 0.0)

	flames.name = "Flames"
	flames.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flames.visibility_range_end = VIEW_RANGE
	flames.multimesh = MultiMesh.new()
	flames.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	flames.multimesh.use_custom_data = true
	flames.multimesh.mesh = FireLook.for_cell_size(1.0).flame_mesh
	flames.multimesh.instance_count = burning.size() * FLAMES_PER_FIRE

	for index in burning.size() * FLAMES_PER_FIRE:
		@warning_ignore("integer_division")
		var piece: Array = burning[index / FLAMES_PER_FIRE]

		flames._set_tongue(index, _spot_of(piece, fires[piece[0]][0]), fires[piece[0]][1])

	for piece: Array in lit:
		var fire: Array = fires[piece[0]]

		flames._add_light(
			_spot_of(piece, fire[0]), fire[2], fire[3] if fire.size() > 3 else LIGHT_COLOR
		)

	return flames


static func _spot_of(piece: Array, where: Vector3) -> Vector3:
	return piece[1] + where.rotated(Vector3.UP, deg_to_rad(piece[2]))


func _set_tongue(index: int, spot: Vector3, height: float) -> void:
	var draw: float = fposmod(index * 0.618, 1.0)
	var size: float = height * (0.75 + 0.5 * draw)
	var aside: Vector3 = Vector3(draw - 0.5, 0.0, fposmod(draw * 7.3, 1.0) - 0.5) * height * 0.3

	multimesh.set_instance_transform(
		index, Transform3D(Basis.from_scale(Vector3.ONE * size), spot + aside)
	)
	multimesh.set_instance_custom_data(index, Color(draw * 10.0, 0.0, 0.0, 0.0))


func _add_light(spot: Vector3, reach: float, color: Color) -> void:
	var light: OmniLight3D = OmniLight3D.new()

	light.light_color = color
	light.light_energy = ENERGY_PER_METER * reach
	light.omni_range = reach
	light.distance_fade_enabled = true
	light.distance_fade_begin = LIGHT_FADE_BEGIN
	light.distance_fade_length = LIGHT_FADE_LENGTH
	light.position = spot + Vector3.UP * LIGHT_RISE
	add_child(light)
