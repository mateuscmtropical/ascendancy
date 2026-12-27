class_name WildsFoliage
extends RefCounted
## Mapeia superfícies de folhas dos modelos glTF de árvores e arbustos para o shader pictórico
## (art/shaders/foliage_canopy.gdshader), sem editar os arquivos glTF e sem tocar em troncos,
## cascas, frutas ou flores. Usado pelo WildsChunkContent e pelo baker de impostores.

enum Style { BROADLEAF, BUSH_GREEN, PINE, OLD_LEAF_CARD, OLD_LEAF_MASS, PALM }

const FOLIAGE_SHADER: Shader = preload("res://art/shaders/foliage_canopy.gdshader")
## A do miolo maciço, sem recorte de alfa: escrever ALPHA, mesmo 1, já custa o descarte antecipado.
const SOLID_SHADER: Shader = preload("res://art/shaders/foliage_canopy_solid.gdshader")
## A mesma folhagem onde ela some com a distância (WildsPlantFade).
const FADING_SHADER: Shader = preload("res://art/shaders/foliage_canopy_fading.gdshader")
const STANDING_SHADERS: Array[Shader] = [FOLIAGE_SHADER, SOLID_SHADER, FADING_SHADER]
const GREEN_BUSH_TEXTURE: Texture2D = preload("res://art/nature/Leaves_NormalTree_C.png")
## Despacho por nome do material no glTF: apenas superfícies de folha entram aqui.
const LEAF_STYLE_BY_MATERIAL: Dictionary[String, Style] = {
	"Leaves_NormalTree": Style.BROADLEAF,
	"Leaves_TwistedTree": Style.BUSH_GREEN,
	"Leaves_Pine": Style.PINE,
	"M_OldLeafCard": Style.OLD_LEAF_CARD,
	"M_OldLeaf": Style.OLD_LEAF_MASS,
	"M_PalmFrond": Style.PALM,
}
## Tudo o que build_leaf_material e WildsPlantFade põem num material de folha.
const LEAF_PARAMETERS: Array[StringName] = [
	&"albedo_texture",
	&"use_albedo_texture",
	&"use_vertex_color",
	&"use_alpha_scissor",
	&"alpha_cut",
	&"base_albedo_color",
	&"canopy_min_y",
	&"canopy_max_y",
	&"bottom_tint",
	&"top_tint",
	&"green_lift",
	&"dome_normal_share",
	&"translucency_strength",
	&"wind_strength",
	&"autumn_share",
	&"use_fixed_seed",
	&"fixed_seed_xz",
	&"camera_fade_distance",
	&"fade_start",
	&"fade_end",
]
const STYLE_CONFIG: Dictionary[Style, Dictionary] = {
	Style.BROADLEAF:
	{
		"bottom_tint": Vector3(0.6, 0.88, 1.0),
		"top_tint": Vector3(1.36, 1.24, 0.74),
		"green_lift": 0.0,
		"dome_normal_share": 0.3,
		"wind_strength": 0.12,
		"translucency": 0.8,
		"use_alpha_scissor": true,
		"alpha_cut": 0.2,
	},
	Style.BUSH_GREEN:
	{
		"bottom_tint": Vector3(0.62, 0.9, 0.98),
		"top_tint": Vector3(1.32, 1.22, 0.76),
		"green_lift": 0.0,
		"dome_normal_share": 0.3,
		"wind_strength": 0.06,
		"translucency": 0.65,
		"use_alpha_scissor": true,
		"alpha_cut": 0.2,
		"override_texture": GREEN_BUSH_TEXTURE,
	},
	Style.PINE:
	{
		"bottom_tint": Vector3(0.72, 0.86, 1.0),
		"top_tint": Vector3(1.14, 1.1, 0.86),
		"green_lift": 0.0,
		"dome_normal_share": 0.1,
		"wind_strength": 0.09,
		"translucency": 0.45,
		"use_alpha_scissor": true,
		"alpha_cut": 0.2,
	},
	Style.OLD_LEAF_CARD:
	{
		"bottom_tint": Vector3(0.6, 0.88, 1.0),
		"top_tint": Vector3(1.36, 1.24, 0.74),
		"green_lift": 0.0,
		"dome_normal_share": 0.3,
		"wind_strength": 0.12,
		"translucency": 0.8,
		"use_alpha_scissor": true,
		"alpha_cut": 0.5,
	},
	Style.OLD_LEAF_MASS:
	{
		"bottom_tint": Vector3(0.6, 0.88, 1.0),
		"top_tint": Vector3(1.36, 1.24, 0.74),
		"green_lift": 0.0,
		"dome_normal_share": 0.3,
		"wind_strength": 0.12,
		"translucency": 0.2,
		"use_alpha_scissor": false,
		"alpha_cut": 0.0,
	},
	Style.PALM:
	{
		"bottom_tint": Vector3(0.62, 0.76, 0.74),
		"top_tint": Vector3(1.36, 1.32, 0.64),
		"green_lift": 0.3,
		"dome_normal_share": 0.48,
		"wind_strength": 0.16,
		"translucency": 0.75,
		"use_alpha_scissor": true,
		"alpha_cut": 0.5,
	},
}


static func is_leaf_material(material_name: String) -> bool:
	return LEAF_STYLE_BY_MATERIAL.has(material_name)


static func is_foliage_material(material: Material) -> bool:
	var shader_material: ShaderMaterial = material as ShaderMaterial

	return shader_material != null and shader_material.shader in STANDING_SHADERS


## O material de folha leaves com outro dos shaders de folhagem. O duplicate() de um ShaderMaterial
## pergunta os parâmetros à thread de desenho e segura o jogo por até um quadro.
static func with_shader(leaves: ShaderMaterial, shader: Shader) -> ShaderMaterial:
	var copy: ShaderMaterial = ShaderMaterial.new()

	copy.resource_name = leaves.resource_name
	copy.shader = shader

	for parameter in LEAF_PARAMETERS:
		copy.set_shader_parameter(parameter, leaves.get_shader_parameter(parameter))

	return copy


## Duplica apenas se houver superfície de folha e fixa a semente de cor/vento (plantas em cima de
## corpos que andam, como a Old Barrow, não podem sortear a cor pela posição no mundo). Com
## camera_fade_distance > 0, folhas perto da câmera somem em pontilhado sem cobrir a tela.
static func pin_mesh_seed(
	mesh: Mesh, fixed_seed_xz: Vector2 = Vector2.ZERO, camera_fade_distance: float = 0.0
) -> Mesh:
	var has_foliage: bool = false
	var copy: Mesh

	for surface in mesh.get_surface_count():
		if is_foliage_material(mesh.surface_get_material(surface)):
			has_foliage = true
			break

	if not has_foliage:
		return mesh

	copy = mesh.duplicate() as Mesh

	for surface in copy.get_surface_count():
		var leaves: ShaderMaterial = copy.surface_get_material(surface) as ShaderMaterial

		if leaves == null or not is_foliage_material(leaves):
			continue

		var target_shader: Shader = (
			FOLIAGE_SHADER
			if camera_fade_distance > 0.0 and leaves.shader == SOLID_SHADER
			else leaves.shader
		)
		var pinned: ShaderMaterial = with_shader(leaves, target_shader)

		pinned.set_shader_parameter(&"use_fixed_seed", true)
		pinned.set_shader_parameter(&"fixed_seed_xz", fixed_seed_xz)
		if camera_fade_distance > 0.0:
			pinned.set_shader_parameter(&"camera_fade_distance", camera_fade_distance)
		copy.surface_set_material(surface, pinned)

	return copy


## Devolve as peças (Mesh) de um glTF já com o shader pictórico nas superfícies de folha.
static func meshes_with_foliage(instance: Node, freeze_wind: bool = false) -> Array:
	var mesh_nodes: Array[Node] = instance.find_children("*", "MeshInstance3D", true, false)
	var canopy_y: Vector2 = _canopy_y_range(mesh_nodes)
	var meshes: Array = []

	for node: Node in mesh_nodes:
		var mesh_instance: MeshInstance3D = node as MeshInstance3D
		var processed: Mesh

		if mesh_instance == null or mesh_instance.mesh == null:
			continue

		processed = apply_to_mesh(mesh_instance.mesh, canopy_y, freeze_wind)
		meshes.append(processed)

	return meshes


## Aplica o shader pictórico nas superfícies de folha de uma árvore instanciada (ex.: baker).
static func apply_to_node(tree_node: Node3D, freeze_wind: bool = false) -> void:
	var mesh_nodes: Array[Node] = tree_node.find_children("*", "MeshInstance3D", true, false)
	var canopy_y: Vector2 = _canopy_y_range(mesh_nodes)

	for node: Node in mesh_nodes:
		var mesh_instance: MeshInstance3D = node as MeshInstance3D

		if mesh_instance == null or mesh_instance.mesh == null:
			continue

		mesh_instance.mesh = apply_to_mesh(mesh_instance.mesh, canopy_y, freeze_wind)


## Duplica a malha apenas se tiver alguma superfície de folha e troca só essas superfícies.
static func apply_to_mesh(mesh: Mesh, canopy_y: Vector2, freeze_wind: bool = false) -> Mesh:
	var surface_count: int = mesh.get_surface_count()
	var copy: Mesh

	if not _mesh_has_leaf_surface(mesh):
		return mesh

	copy = mesh.duplicate() as Mesh

	for surface in surface_count:
		var source: Material = copy.surface_get_material(surface)
		var leaf_material: ShaderMaterial

		if source == null or not is_leaf_material(source.resource_name):
			continue

		leaf_material = build_leaf_material(source, canopy_y, freeze_wind)
		copy.surface_set_material(surface, leaf_material)

	return copy


static func build_leaf_material(
	source: Material, canopy_y: Vector2, freeze_wind: bool = false
) -> ShaderMaterial:
	var style: Style = LEAF_STYLE_BY_MATERIAL[source.resource_name]
	var config: Dictionary = STYLE_CONFIG[style]
	var material: ShaderMaterial = ShaderMaterial.new()
	var base: BaseMaterial3D = source as BaseMaterial3D
	var painted: ShaderMaterial = source as ShaderMaterial
	var texture: Texture2D = config.get("override_texture")
	var use_alpha: bool = config["use_alpha_scissor"]
	var alpha_cut: float = config["alpha_cut"]
	var use_vertex_color: bool = true
	var albedo_color: Color = Color.WHITE
	var wind_strength: float = 0.0 if freeze_wind else float(config["wind_strength"])

	if base != null:
		if texture == null:
			texture = base.albedo_texture

		if use_alpha and base.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR:
			alpha_cut = base.alpha_scissor_threshold

		albedo_color = base.albedo_color
	elif painted != null and texture == null:
		# As copas da vila já vêm com este shader (art/materials/tree_leaf_card.tres).
		texture = painted.get_shader_parameter(&"albedo_texture") as Texture2D

	material.resource_name = source.resource_name + "_Painterly"
	material.shader = FOLIAGE_SHADER if use_alpha else SOLID_SHADER
	material.set_shader_parameter(&"use_albedo_texture", texture != null)
	material.set_shader_parameter(&"use_vertex_color", use_vertex_color)
	material.set_shader_parameter(&"use_alpha_scissor", use_alpha)
	material.set_shader_parameter(&"alpha_cut", alpha_cut)
	material.set_shader_parameter(&"base_albedo_color", albedo_color)
	material.set_shader_parameter(&"canopy_min_y", canopy_y.x)
	material.set_shader_parameter(&"canopy_max_y", canopy_y.y)
	material.set_shader_parameter(&"bottom_tint", config["bottom_tint"])
	material.set_shader_parameter(&"top_tint", config["top_tint"])
	material.set_shader_parameter(&"green_lift", config["green_lift"])
	material.set_shader_parameter(&"dome_normal_share", config["dome_normal_share"])
	material.set_shader_parameter(&"translucency_strength", config["translucency"])
	material.set_shader_parameter(&"wind_strength", wind_strength)
	material.set_shader_parameter(&"autumn_share", 1.0 if style == Style.BROADLEAF else 0.0)

	if texture != null:
		material.set_shader_parameter(&"albedo_texture", texture)

	return material


static func _mesh_has_leaf_surface(mesh: Mesh) -> bool:
	var surface_count: int = mesh.get_surface_count()

	for surface in surface_count:
		var source: Material = mesh.surface_get_material(surface)

		if source != null and is_leaf_material(source.resource_name):
			return true

	return false


static func _canopy_y_range(mesh_nodes: Array[Node]) -> Vector2:
	var range_y: Vector2 = Vector2(INF, -INF)

	for node: Node in mesh_nodes:
		var mesh_instance: MeshInstance3D = node as MeshInstance3D

		if mesh_instance == null or mesh_instance.mesh == null:
			continue

		range_y = _merge_mesh_leaf_y(mesh_instance.mesh, range_y)

	if range_y.x == INF or range_y.y <= range_y.x:
		return Vector2(0.0, 5.0)

	return range_y


static func _merge_mesh_leaf_y(mesh: Mesh, current: Vector2) -> Vector2:
	var range_y: Vector2 = current
	var surface_count: int = mesh.get_surface_count()

	for surface in surface_count:
		var source: Material = mesh.surface_get_material(surface)

		if source == null or not is_leaf_material(source.resource_name):
			continue

		range_y = _merge_surface_vertices_y(mesh, surface, range_y)

	return range_y


static func _merge_surface_vertices_y(mesh: Mesh, surface: int, current: Vector2) -> Vector2:
	var arrays: Array = MeshSurfaces.arrays_of(mesh, surface)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var low: float = current.x
	var high: float = current.y

	for point: Vector3 in vertices:
		low = minf(low, point.y)
		high = maxf(high, point.y)

	return Vector2(low, high)
