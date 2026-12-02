class_name GrassyHill
extends FracturedBuilding
## Morro liso do campo, coberto pela mesma relva alta do mundo aberto (WildsGrassMesh). A pele usa a
## cor do chão gerado, para o pé dele sumir na relva. Cada pedaço leva os próprios tufos: o topo que
## a lâmina corta desliza com a grama em cima, e o toco fica com a que sobrou abaixo do corte.

const SKIN_MATERIAL: ShaderMaterial = preload("res://art/materials/hill_ground.tres")
const SKIN_NAME: String = "Grass"
const TUFTS_PER_SQUARE_METER: float = 20.0
const FLOWER_SHARE: float = 0.03
const GRASS_REACH: float = 70.0
const TUFTS_NAME: String = "Tufts"
## Cópia dos tufos na CPU: ler o MultiMesh de volta da placa no meio do corte travaria o quadro.
const TUFTS_META: StringName = &"tufts"

static var _material: ShaderMaterial
static var _tuft: ArrayMesh


func _build_structure() -> void:
	super()

	for piece: BreakablePiece in find_children("*", "BreakablePiece", true, false):
		piece.sliced.connect(_share_grass)
		_sow(piece)


func _prepare_section(section: Node3D) -> void:
	for view: MeshInstance3D in section.find_children("*", "MeshInstance3D", true, false):
		_dress(view.mesh)

	super(section)


## A pele de grama do modelo passa a ter a cor do chão do mundo.
func _dress(mesh: Mesh) -> void:
	for surface in mesh.get_surface_count():
		if mesh.surface_get_material(surface).resource_name.contains(SKIN_NAME):
			mesh.surface_set_material(surface, SKIN_MATERIAL)


## Planta a relva na pele do pedaço: tufos sorteados por área em cada triângulo de grama.
func _sow(piece: BreakablePiece) -> void:
	var surfaces: MeshSurfaces = piece.surfaces()
	var skin: int = surfaces.materials.find(SKIN_MATERIAL)
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	var buffer: PackedFloat32Array = PackedFloat32Array()
	var corners: PackedVector3Array

	if skin < 0:
		return

	random.seed = hash(piece.position)
	corners = _triangle_corners(surfaces.arrays[skin])

	for first in range(0, corners.size(), 3):
		_sow_triangle(buffer, random, corners.slice(first, first + 3))

	_show_tufts(piece, buffer)


static func _triangle_corners(arrays: Array) -> PackedVector3Array:
	var positions: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var corners: PackedVector3Array = PackedVector3Array()

	if arrays[Mesh.ARRAY_INDEX] == null:
		return positions

	for index: int in arrays[Mesh.ARRAY_INDEX]:
		corners.append(positions[index])

	return corners


static func _sow_triangle(
	buffer: PackedFloat32Array, random: RandomNumberGenerator, corners: PackedVector3Array
) -> void:
	var along: Vector3 = corners[1] - corners[0]
	var across: Vector3 = corners[2] - corners[0]
	var wanted: float = along.cross(across).length() / 2.0 * TUFTS_PER_SQUARE_METER

	for _tuft_index in int(wanted + random.randf()):
		var share: Vector2 = Vector2(random.randf(), random.randf())

		if share.x + share.y > 1.0:
			share = Vector2.ONE - share

		_append_tuft(buffer, random, corners[0] + along * share.x + across * share.y)


## Um tufo em pé em spot, com o mesmo dado extra dos tufos do mundo (WildsGrass).
static func _append_tuft(
	buffer: PackedFloat32Array, random: RandomNumberGenerator, spot: Vector3
) -> void:
	var size: float = WildsGrass.FAR_SCALE
	var variety: Vector2 = WildsGrassMesh.pack_flower_variety(
		random.randf(), random.randf(), random.randf()
	)
	var flower: float = GrassCover.flower_code(WildsFlowerFields.DAISY_KIND)
	var has_flower: float = flower if random.randf() < FLOWER_SHARE else 0.0

	buffer.append_array([size, 0.0, 0.0, spot.x, 0.0, size, 0.0, spot.y, 0.0, 0.0, size, spot.z])
	buffer.append_array([variety.x, variety.y, random.randf(), has_flower])


static func _show_tufts(piece: BreakablePiece, buffer: PackedFloat32Array) -> void:
	var tufts: MultiMesh = MultiMesh.new()
	var view: MultiMeshInstance3D = MultiMeshInstance3D.new()

	if buffer.is_empty():
		return

	tufts.transform_format = MultiMesh.TRANSFORM_3D
	tufts.use_custom_data = true
	tufts.mesh = _tuft_mesh()
	tufts.instance_count = buffer.size() / GrassCover.FLOATS_PER_INSTANCE
	tufts.buffer = buffer
	view.name = TUFTS_NAME
	view.multimesh = tufts
	view.set_meta(TUFTS_META, buffer)
	view.material_override = _grass_material()
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	view.visibility_range_end = GRASS_REACH
	piece.add_child(view)


## Um pedaço foi partido em plane (no espaço dele): a grama acima do plano vai com o de cima.
func _share_grass(piece: BreakablePiece, upper: BreakablePiece, plane: Plane) -> void:
	var view: MultiMeshInstance3D = piece.get_node_or_null(TUFTS_NAME)
	var halves: Array[PackedFloat32Array] = [PackedFloat32Array(), PackedFloat32Array()]
	var stride: int = GrassCover.FLOATS_PER_INSTANCE
	var buffer: PackedFloat32Array

	upper.sliced.connect(_share_grass)

	if view == null:
		return

	buffer = view.get_meta(TUFTS_META)

	for first in range(0, buffer.size(), stride):
		var spot: Vector3 = Vector3(buffer[first + 3], buffer[first + 7], buffer[first + 11])

		halves[int(plane.is_point_over(spot))].append_array(buffer.slice(first, first + stride))

	view.name = "Cut" + TUFTS_NAME
	view.queue_free()
	_show_tufts(piece, halves[PlaneSlicer.BELOW])
	_show_tufts(upper, halves[PlaneSlicer.ABOVE])


static func _tuft_mesh() -> ArrayMesh:
	if _tuft == null:
		_tuft = WildsGrassMesh.tuft_mesh()

	return _tuft


static func _grass_material() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = WildsGrass.SHADER
		_material.set_shader_parameter(&"ground_from_textures", false)
		_material.set_shader_parameter(&"detailed_flowers", true)
		_material.set_shader_parameter(&"head_height", WildsGrassMesh.HEAD_HEIGHT)
		_material.set_shader_parameter(&"fade_from", GrassCover.FADE_FROM)
		_material.set_shader_parameter(&"fade_to", GrassCover.FADE_TO)

	return _material
