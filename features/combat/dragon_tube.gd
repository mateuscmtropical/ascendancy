class_name DragonTube
extends Node3D
## PROVISÓRIO: o corpo do dragão como um tubo, até o dono escolher o modelo. Já é montado como o de
## verdade vai ser: cabeça e rabo, e no meio a mesma malha de tronco repetida (piece_start do
## shader), porque um modelo inteiro tem perto de 8 de comprido para 1 de grosso e este pede 30.
## A malha é reta, focinho em z = 0 e corpo para -Z; quem dobra é dragon_path.gdshaderinc.
## UV.x: 0 nas costas, 1 no meio da barriga, 2 na crista, 3 dentro da boca. Números do Claude, dono
## não escolheu.

enum Part { WHOLE, UPPER_HEAD, JAW }

const RADIUS: float = 2.8
const HEAD_METRES: float = 12.0
const TRUNK_METRES: float = 12.0
const TAIL_METRES: float = 24.0
## Raio (em RADIUS) ao longo da cabeça e do rabo, do focinho para trás.
const HEAD_PROFILE: PackedFloat32Array = [0.5, 0.66, 0.72, 0.86, 1.2, 1.3, 1.0, 1.0]
const TAIL_PROFILE: PackedFloat32Array = [1.0, 0.9, 0.76, 0.6, 0.42, 0.22, 0.02]
const RING_METRES: float = 0.75
const SIDES: int = 28
## A boca: do focinho até a dobradiça, e a altura em que as duas metades se encontram.
const MOUTH_METRES: float = 6.0
const MOUTH_LINE: float = -0.35
const MOUTH_UV: float = 3.0
## Crista baixa de pontas ao longo das costas.
const SPIKE_METRES: float = 1.5
const SPIKE_HEIGHT: float = 0.9
const CREST_UV: float = 2.0
## Folga em volta do caminho para a câmera nunca esconder o corpo dobrado no vértice.
const BOX_MARGIN: float = 16.0

## O comprimento do dragão, do focinho à ponta do rabo: os troncos se repetem até dar (build
## arredonda para cima, em passos de TRUNK_METRES). Tem de passar do caminho (DragonPath.length),
## para o rabo ainda sair do círculo quando a cara bate.
var body_metres: float = 168.0


## A dobradiça da mandíbula para o shader (jaw_hinge: altura e z).
static func jaw_hinge() -> Vector2:
	return Vector2(MOUTH_LINE, -MOUTH_METRES)


## Quantas vezes o corpo é mais comprido que grosso.
func slenderness() -> float:
	return body_metres / (RADIUS * 2.0)


## Monta as peças com o material do dragão, dentro de box (o caminho, em metros).
func build(material: ShaderMaterial, box: AABB) -> void:
	var trunk: ArrayMesh = _tube(TRUNK_METRES, [1.0, 1.0], Part.WHOLE)
	var trunk_count: int = ceili((body_metres - HEAD_METRES - TAIL_METRES) / TRUNK_METRES)
	var jaw: MeshInstance3D

	body_metres = HEAD_METRES + TRUNK_METRES * trunk_count + TAIL_METRES
	_add_piece(_tube(HEAD_METRES, HEAD_PROFILE, Part.UPPER_HEAD), 0.0, material, box)

	for index in trunk_count:
		_add_piece(trunk, HEAD_METRES + TRUNK_METRES * index, material, box)

	_add_piece(
		_tube(TAIL_METRES, TAIL_PROFILE, Part.WHOLE), body_metres - TAIL_METRES, material, box
	)
	jaw = _add_piece(_tube(HEAD_METRES, HEAD_PROFILE, Part.JAW), 0.0, material, box)
	jaw.set_instance_shader_parameter(&"jaw_piece", 1.0)


func _add_piece(
	mesh: ArrayMesh, start: float, material: ShaderMaterial, box: AABB
) -> MeshInstance3D:
	var piece: MeshInstance3D = MeshInstance3D.new()

	piece.mesh = mesh
	piece.material_override = material
	piece.custom_aabb = box.grow(BOX_MARGIN)
	add_child(piece)
	piece.set_instance_shader_parameter(&"piece_start", start)

	return piece


static func _tube(metres: float, profile: PackedFloat32Array, part: Part) -> ArrayMesh:
	var tool: SurfaceTool = SurfaceTool.new()
	var length: float = MOUTH_METRES if part == Part.JAW else metres
	var rings: int = roundi(length / RING_METRES)
	var columns: int = SIDES + 1

	tool.begin(Mesh.PRIMITIVE_TRIANGLES)

	for index in (rings + 1) * columns:
		@warning_ignore("integer_division")
		var along: float = index / columns * RING_METRES / metres

		_add_skin_point(tool, along, index % columns, metres, profile, part)

	for index in rings * columns:
		if index % columns < SIDES:
			_add_quad(tool, index, columns)

	if part != Part.JAW:
		for index in floori(metres / SPIKE_METRES):
			_add_spike(tool, index, metres, profile, part)

	tool.generate_tangents()

	return tool.commit()


static func _add_skin_point(
	tool: SurfaceTool,
	along: float,
	side: int,
	metres: float,
	profile: PackedFloat32Array,
	part: Part
) -> void:
	var angle: float = TAU * side / SIDES
	var outward: Vector3 = Vector3(sin(angle), cos(angle), 0.0)
	var place: Vector3 = outward * _radius_at(along, profile)
	var around: float = 1.0 - absf(1.0 - 2.0 * float(side) / SIDES)

	# As duas metades da boca são o mesmo tubo achatado na linha dela, por cima ou por baixo.
	if part == Part.UPPER_HEAD and along * metres < MOUTH_METRES and place.y < MOUTH_LINE:
		place.y = MOUTH_LINE
		around = MOUTH_UV

	if part == Part.JAW and place.y > MOUTH_LINE:
		place.y = MOUTH_LINE
		around = MOUTH_UV

	tool.set_normal(outward)
	tool.set_uv(Vector2(around, along * metres))
	tool.set_uv2(Vector2(_anchor(along * metres, part), 0.0))
	tool.add_vertex(place + Vector3.FORWARD * along * metres)


## UV2.x: no tronco cada vértice se dobra no lugar dele; a cabeça é dura e vai inteira pela nuca.
static func _anchor(from_start: float, part: Part) -> float:
	return from_start if part == Part.WHOLE else HEAD_METRES


static func _add_quad(tool: SurfaceTool, corner: int, columns: int) -> void:
	for step in [0, columns, 1, 1, columns, columns + 1]:
		tool.add_index(corner + step)


## Uma ponta da crista: lâmina fina inclinada para trás.
static func _add_spike(
	tool: SurfaceTool, number: int, metres: float, profile: PackedFloat32Array, part: Part
) -> void:
	var first: int = (roundi(metres / RING_METRES) + 1) * (SIDES + 1)
	var start: float = number * SPIKE_METRES
	var size: float = _radius_at(start / metres, profile)
	var corners: PackedVector3Array = [
		Vector3(0.0, 0.9, start),
		Vector3(0.0, 0.9, start + SPIKE_METRES),
		Vector3(0.0, 1.0 + SPIKE_HEIGHT / RADIUS, start + SPIKE_METRES * 1.1),
	]

	for corner in corners:
		tool.set_normal(Vector3(0.5, 0.8, 0.0).normalized())
		tool.set_uv(Vector2(CREST_UV, corner.z))
		tool.set_uv2(Vector2(_anchor(corner.z, part), 0.0))
		tool.add_vertex(Vector3(0.0, corner.y * size, -corner.z))

	for index in 3:
		tool.add_index(first + number * 3 + index)


static func _radius_at(along: float, profile: PackedFloat32Array) -> float:
	var slot: float = clampf(along, 0.0, 1.0) * (profile.size() - 1)
	var index: int = mini(int(slot), profile.size() - 2)

	return RADIUS * lerpf(profile[index], profile[index + 1], slot - index)
