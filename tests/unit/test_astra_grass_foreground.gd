extends GutTest
## O tratamento pictórico muda apenas a primeira dobra da lâmina, sem engrossar
## a cobertura total, acrescentar triângulos ou alterar a transição geométrica.

const NEAR_SHADER: String = "res://art/shaders/grass_blades.gdshader"
const FAR_SHADER: String = "res://art/shaders/far_grass.gdshader"


func test_painted_tuft_preserves_every_root_tip_and_lod_vertex() -> void:
	var legacy: PackedVector3Array = _old_blades()
	var mesh: ArrayMesh = WildsGrassMesh.blades_mesh()
	var arrays: Array = mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var changed: int = 0

	assert_eq(vertices.size(), 42)
	assert_eq(indices.size(), 90)

	for index: int in vertices.size():
		var step: int = index % WildsGrassMesh.VERTICES_PER_BLADE

		if step == 2 or step == 3:
			changed += int(vertices[index] != legacy[index])
		else:
			assert_eq(vertices[index], legacy[index], "raiz, segunda dobra e ponta preservadas")

		if step < 2:
			assert_eq(vertices[index].y, 0.0, "raiz no chão")

	assert_eq(changed, 12)
	assert_lte(_area(vertices, indices), _area(legacy, indices), "área total não aumenta")

	for lod: PackedInt32Array in MeshLods.of(mesh, 0).values():
		for index: int in lod:
			assert_eq(vertices[index], legacy[index], "LOD perde só a primeira dobra")


func test_flower_tuft_keeps_the_same_leaf_geometry_and_triangle_budget() -> void:
	var plain: Array = WildsGrassMesh.blades_mesh().surface_get_arrays(0)
	var flower: Array = WildsGrassMesh.tuft_mesh().surface_get_arrays(0)
	var verts: PackedVector3Array = flower[Mesh.ARRAY_VERTEX]
	var colors: PackedColorArray = flower[Mesh.ARRAY_COLOR]
	var indices: PackedInt32Array = flower[Mesh.ARRAY_INDEX]

	assert_eq(verts.size(), 67)
	assert_eq(indices.size(), 156)
	assert_eq(verts.slice(0, 42), plain[Mesh.ARRAY_VERTEX])
	assert_eq(colors.slice(0, 42), plain[Mesh.ARRAY_COLOR])
	assert_eq(indices.slice(0, 90), plain[Mesh.ARRAY_INDEX])
	assert_eq(colors[42].b, 1.0, "caule continua marcado para o shader")
	assert_eq(colors[46].r, 1.0, "flor continua marcada para o shader")


func test_painted_transition_has_no_new_texture_reads_and_keeps_flower_wheat() -> void:
	var near_code: String = FileAccess.get_file_as_string(NEAR_SHADER)
	var far_code: String = FileAccess.get_file_as_string(FAR_SHADER)

	assert_eq(near_code.count("textureLod("), 2)
	assert_eq(near_code.count("textureSize("), 1)
	assert_eq(far_code.count("textureLod("), 6)
	assert_eq(far_code.count("texelFetch("), 1)
	assert_eq(far_code.count("textureSize("), 1)

	for path: String in [NEAR_SHADER, FAR_SHADER]:
		var shader: Shader = load(path) as Shader
		var material: ShaderMaterial = ShaderMaterial.new()
		material.shader = shader
		material.set_shader_parameter(&"painted_blade_strength", 0.5)
		assert_eq(material.get_shader_parameter(&"painted_blade_strength"), 0.5)
		assert_string_contains(shader.code, "smoothstep(18.0, 44.0,")

	assert_string_contains(
		near_code, "detailed_flowers && ripeness < 0.0 && max(is_head, is_stem) < 0.5"
	)
	assert_string_contains(far_code, "(1.0 - wheat) * (1.0 - clamp(flower.a, 0.0, 1.0))")


## Geometria do tufo de 71b15d78: mesmos sorteios da raiz e ponta; centro de todos
## os vértices usados pelos LODs deve ficar no mesmo lugar.
func _old_blades() -> PackedVector3Array:
	var result: PackedVector3Array = PackedVector3Array()
	var random: RandomNumberGenerator = RandomNumberGenerator.new()

	random.seed = 7331

	for blade: int in 6:
		var around: float = random.randf() * TAU
		var base: Vector3 = Vector3(cos(around), 0.0, sin(around)) * random.randf() * 0.13
		var lean: Vector3 = (
			Vector3(cos(around), 0.0, sin(around)) * 0.12 * random.randf_range(0.4, 1.0)
		)
		# O original guarda as alturas em PackedFloat32Array.
		var saved_height: PackedFloat32Array = PackedFloat32Array(
			[0.5 * random.randf_range(0.62, 1.0)]
		)
		var facing: Vector3 = lean.normalized().cross(Vector3.UP)

		for step: int in 7:
			@warning_ignore("integer_division")
			var level: float = minf(float(step / 2) / 3.0, 1.0)
			var side: float = 0.0 if step == 6 else float(step % 2) * 2.0 - 1.0
			var width: float = 0.055 * (1.0 - level * 0.85) * 0.5

			result.append(
				(
					base
					+ Vector3.UP * saved_height[0] * level
					+ lean * level * level
					+ facing * side * width
				)
			)

	return result


func _area(vertices: PackedVector3Array, indices: PackedInt32Array) -> float:
	var area: float = 0.0

	for i: int in range(0, indices.size(), 3):
		var a: Vector3 = vertices[indices[i]]
		var b: Vector3 = vertices[indices[i + 1]]
		var c: Vector3 = vertices[indices[i + 2]]

		area += (b - a).cross(c - a).length() * 0.5

	return area
