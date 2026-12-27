class_name FarLake
extends MeshInstance3D
## O lago grande visto de longe: o círculo inteiro numa malha só, com a água de longe. Os pedaços
## carregados desenham a água deles; aqui abre o mesmo furo redondo do relevo distante
## (WildsHorizon.hole_radius), que acompanha o foco. Sem isto o lago era só o pedaço quadrado perto
## do jogador e, em volta, o fundo dele em verde.

const MATERIAL: ShaderMaterial = preload("res://art/materials/wilds_water_far.tres")
const SIDES: int = 128
## Até onde os pedaços de água sobram para fora do furo, a malha passa por baixo deles.
const SINK: float = 0.05

var horizon: WildsHorizon

## O último furo mandado à placa.
var _hole: Vector3 = Vector3.INF


func _init(lake: WildsGreatLake) -> void:
	var center: Vector2 = WildsGreatLake.CENTER

	name = "FarLake"
	mesh = _disc()
	material_override = MATERIAL
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	position = Vector3(center.x, lake.water - SINK, center.y)
	MATERIAL.set_shader_parameter(
		&"great_lake",
		Vector4(center.x, center.y, WildsGreatLake.RADIUS, WildsGreatLake.ISLAND_RADIUS)
	)


func _process(_delta: float) -> void:
	if horizon == null or horizon.streamer == null or horizon.streamer.focus == null:
		return

	var focus: Vector3 = horizon.streamer.focus.global_position
	var hole: Vector3 = Vector3(focus.x, focus.z, horizon.hole_radius() if horizon.mesh else 0.0)

	if hole != _hole:
		_hole = hole
		set_instance_shader_parameter(&"hole", hole)


static func _disc() -> ArrayMesh:
	var vertices: PackedVector3Array = PackedVector3Array([Vector3.ZERO])
	var normals: PackedVector3Array = PackedVector3Array()
	var colors: PackedColorArray = PackedColorArray()
	var indices: PackedInt32Array = PackedInt32Array()
	var arrays: Array = []
	var disc: ArrayMesh = ArrayMesh.new()

	for side in SIDES:
		var rim: Vector2 = Vector2.from_angle(TAU * side / SIDES) * WildsGreatLake.RADIUS

		vertices.append(Vector3(rim.x, 0.0, rim.y))
		indices.append_array([0, 1 + side, 1 + (side + 1) % SIDES])

	normals.resize(vertices.size())
	normals.fill(Vector3.UP)
	colors.resize(vertices.size())
	colors.fill(WildsRiverFlow.vertex_color(Vector2.ZERO, 0.0, WildsRiverFlow.OPEN_WATER))
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	disc.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)

	return disc
