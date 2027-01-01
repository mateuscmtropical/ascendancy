class_name WildsPlaceModels
extends RefCounted
## As malhas de cada peça dos lugares do plano (WildsPlaceParts.Part), carregadas uma vez: as do
## modelo glTF da peça (cada malha com o lugar dela dentro do modelo) ou a forma simples com
## material liso das peças ainda sem modelo (tenda, tora, chama, torre de vigia, caixa de muro).
## Só na thread principal (carrega recurso).

## Pendente de arte: cores lisas das formas simples.
const COLOR_BY_MATERIAL: Dictionary[StringName, Color] = {
	&"stone": Color(0.6, 0.58, 0.54),
	&"wood": Color(0.42, 0.3, 0.19),
	&"cloth_ochre": Color(0.74, 0.62, 0.4),
	&"cloth_red": Color(0.56, 0.22, 0.17),
	&"flame": Color(1.0, 0.56, 0.16),
}
## Texturas que a arte já tem e que vestem uma forma simples: [modelo, nome do material].
const TEXTURE_SOURCE_BY_MATERIAL: Dictionary[StringName, Array] = {
	&"stone": ["res://art/town/town_gate.gltf", "M_GateStone"],
}
## Voltas da textura por metro do mundo.
const TEXTURE_SCALE: float = 0.25
const FLAME_GLOW: float = 2.4
const LOG_RADIUS: Vector2 = Vector2(0.38, 0.3)
const LOG_SIDES: int = 7
## Torre de vigia (num cubo de lado 1): pernas, estrado, guarda-corpo e telhado.
const TOWER_BOXES: Array[Array] = [
	[Vector3(0.1, 0.72, 0.1), Vector3(-0.4, 0.36, -0.4)],
	[Vector3(0.1, 0.72, 0.1), Vector3(0.4, 0.36, -0.4)],
	[Vector3(0.1, 0.72, 0.1), Vector3(-0.4, 0.36, 0.4)],
	[Vector3(0.1, 0.72, 0.1), Vector3(0.4, 0.36, 0.4)],
	[Vector3(1.0, 0.04, 1.0), Vector3(0.0, 0.62, 0.0)],
	[Vector3(1.0, 0.1, 0.05), Vector3(0.0, 0.69, -0.47)],
	[Vector3(1.0, 0.1, 0.05), Vector3(0.0, 0.69, 0.47)],
	[Vector3(0.05, 0.1, 1.0), Vector3(-0.47, 0.69, 0.0)],
	[Vector3(0.05, 0.1, 1.0), Vector3(0.47, 0.69, 0.0)],
	[Vector3(0.05, 0.04, 0.05), Vector3(0.0, 0.3, -0.4)],
]
const TOWER_ROOF: Array[Vector3] = [Vector3(1.15, 0.2, 1.15), Vector3(0.0, 0.9, 0.0)]

## Cor média (sRGB) das texturas dos materiais da vila que fazem a massa de longe das casas: a casa
## de longe sai da mesma cor da de perto (os M_haven_* e M_camp_* têm a cor no vértice).
## Madeira miúda (grade, viga), ferragem e moldura não vão.
const FAR_COLOR_BY_MATERIAL: Dictionary[StringName, Color] = {
	&"M_TownPlaster": Color(0.9, 0.89, 0.87),
	&"M_TownStone": Color(0.78, 0.77, 0.76),
	&"M_TownBrick": Color(0.8, 0.79, 0.78),
	&"M_TownSlate": Color(0.37, 0.4, 0.47),
	&"M_TownTiles": Color(0.7, 0.33, 0.19),
	&"M_TownWood": Color(0.55, 0.42, 0.3),
	&"M_TownAzulejo": Color(0.7, 0.74, 0.8),
	&"M_TownGlass": Color(0.2, 0.28, 0.4),
	&"M_TownShopfront": Color(0.35, 0.42, 0.5),
	&"M_BoardWall": Color(0.8, 0.8, 0.8),
	&"M_haven_plaster": Color.WHITE,
	&"M_haven_stone": Color.WHITE,
	&"M_haven_tile": Color.WHITE,
	&"M_haven_ware": Color.WHITE,
	&"M_haven_prop": Color.WHITE,
	&"M_camp_wood": Color.WHITE,
}
const PANE_MATERIALS: Array[StringName] = [&"M_TownGlass", &"M_TownShopfront"]
const FAR_WOOD_TRIANGLES: int = 700

static var _far_mesh_by_part: Dictionary[int, ArrayMesh] = {}
static var _meshes_by_part: Dictionary[int, Array] = {}
static var _close_meshes_by_part: Dictionary[int, Array] = {}
static var _scenes_by_part: Dictionary[int, PackedScene] = {}
static var _materials: Dictionary[StringName, StandardMaterial3D] = {}


## As malhas da peça: lista de [Mesh, Transform3D dentro do modelo].
static func meshes_of(part: int) -> Array:
	if not _meshes_by_part.has(part):
		_meshes_by_part[part] = _load_meshes(part)

	return _meshes_by_part[part]


## A massa de longe de uma casa ou loja: parede, telhado e janela do próprio modelo numa malha só,
## com a cor no vértice e um material para todas. Um desenho por modelo e pedaço.
static func far_mesh_of(part: int) -> ArrayMesh:
	var painted: WildsPaintedMesh = WildsPaintedMesh.new()

	if _has_plan(part) and not _far_mesh_by_part.has(part):
		_far_mesh_by_part[part] = WildsHavenMass.mesh_of(part)

	if not _far_mesh_by_part.has(part):
		for entry: Array in _model_meshes(load(WildsPlaceParts.spec_of(part)["model"])):
			_add_far_surfaces(painted, entry[0], entry[1])

		_far_mesh_by_part[part] = painted.commit(true)

	return _far_mesh_by_part[part]


## A massa de longe sai da planta da casa, e não do modelo.
static func _has_plan(part: int) -> bool:
	return WildsHavenParts.HOMES.has(part) or WildsSpireParts.HOMES.has(part)


## A malha de perto da casa que tem duas (WildsHavenParts), como meshes_of.
static func close_meshes_of(part: int) -> Array:
	var spec: Dictionary = WildsPlaceParts.spec_of(part)

	if not _close_meshes_by_part.has(part):
		_close_meshes_by_part[part] = _model_meshes(load(spec["close"]), spec["home"])

	return _close_meshes_by_part[part]


static func _add_far_surfaces(painted: WildsPaintedMesh, mesh: Mesh, placed: Transform3D) -> void:
	for surface in mesh.get_surface_count():
		var material: Material = mesh.surface_get_material(surface)
		var material_name: StringName = far_name_of(material)
		@warning_ignore("integer_division")
		var triangles: int = mesh.surface_get_array_index_len(surface) / 3
		var is_small_wood: bool = material_name == &"M_TownWood" and triangles > FAR_WOOD_TRIANGLES

		if FAR_COLOR_BY_MATERIAL.has(material_name) and not is_small_wood:
			var arrays: Array = mesh.surface_get_arrays(surface)
			var tint: Color = WildsPaintedMesh.tint_of(FAR_COLOR_BY_MATERIAL[material_name])

			if material_name in PANE_MATERIALS:
				painted.add_panes(arrays, placed, tint)
			else:
				painted.add_surface(arrays, placed, tint)


## O nome com que o material do modelo está em FAR_COLOR_BY_MATERIAL: o vidro que a importação
## trocou pelo que acende à noite (WindowGlass) perdeu o dele.
static func far_name_of(material: Material) -> StringName:
	var swapped: Variant = WindowGlass.NIGHT_MATERIAL_BY_NAME.find_key(material)

	if swapped != null:
		return StringName(swapped)

	return &"" if material == null else StringName(material.resource_name)


## O modelo inteiro de um prédio único (WildsPlaceParts.is_scene).
static func scene_of(part: int) -> PackedScene:
	if not _scenes_by_part.has(part):
		_scenes_by_part[part] = load(WildsPlaceParts.spec_of(part)["model"])

	return _scenes_by_part[part]


static func material_of(material_name: StringName) -> StandardMaterial3D:
	var material: StandardMaterial3D

	if _materials.has(material_name):
		return _materials[material_name]

	material = StandardMaterial3D.new()
	material.albedo_color = COLOR_BY_MATERIAL[material_name]
	material.roughness = 0.9

	if TEXTURE_SOURCE_BY_MATERIAL.has(material_name):
		_dress(material, TEXTURE_SOURCE_BY_MATERIAL[material_name])

	if material_name == &"flame":
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.albedo_color = COLOR_BY_MATERIAL[material_name] * FLAME_GLOW

	_materials[material_name] = material

	return material


## Veste o material liso com a textura de um material que a arte já tem (source: [glTF, nome do
## material]), projetada pelos três eixos do mundo: a caixa do muro não tem UV que sirva.
static func _dress(material: StandardMaterial3D, source: Array) -> void:
	var model: Node = (load(source[0]) as PackedScene).instantiate()
	var found: ShaderMaterial = null

	for instance: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		found = _material_named(instance.mesh, source[1]) if found == null else found

	model.free()

	if found == null:
		return

	material.albedo_color = found.get_shader_parameter(&"tint")
	material.albedo_texture = found.get_shader_parameter(&"albedo_texture")
	material.uv1_triplanar = true
	material.uv1_world_triplanar = true
	material.uv1_scale = Vector3.ONE * TEXTURE_SCALE


static func _material_named(mesh: Mesh, wanted: String) -> ShaderMaterial:
	for surface in mesh.get_surface_count():
		var candidate: Material = mesh.surface_get_material(surface)

		if candidate != null and candidate.resource_name == wanted:
			return candidate as ShaderMaterial

	return null


static func _load_meshes(part: int) -> Array:
	var spec: Dictionary = WildsPlaceParts.spec_of(part)
	var shapes: Dictionary = _shapes()

	if spec.has("painted"):
		return [[WildsPlaceShapes.mesh_of(spec["painted"]), Transform3D.IDENTITY]]

	if spec.has("shape"):
		return [[shapes[spec["shape"]].call(material_of(spec["material"])), Transform3D.IDENTITY]]

	if not spec.has("model"):
		return []

	return _model_meshes(load(spec["model"]), spec.get("home", Transform3D.IDENTITY))


## home: o que traz o modelo de onde ele foi gravado para a origem da peça.
static func _model_meshes(scene: PackedScene, home: Transform3D = Transform3D.IDENTITY) -> Array:
	var model: Node3D = scene.instantiate()
	var found: Array = []

	for instance: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		found.append([instance.mesh, home * _transform_in(model, instance)])

	model.free()

	return found


## Lugar da malha dentro do modelo (o modelo fica fora da cena: sem global_transform).
static func _transform_in(model: Node3D, node: Node3D) -> Transform3D:
	var transform: Transform3D = Transform3D.IDENTITY
	var step: Node = node

	while step != model:
		transform = (step as Node3D).transform * transform
		step = step.get_parent()

	return transform


static func _shapes() -> Dictionary:
	return {
		&"box": _box_mesh,
		&"log": _log_mesh,
		&"tent": _tent_mesh,
		&"flame": _flame_mesh,
		&"watchtower": _watchtower_mesh,
	}


## Caixa de lado 1 com a origem no meio da base.
static func _box_mesh(material: Material) -> Mesh:
	return _merged([[BoxMesh.new(), Transform3D(Basis.IDENTITY, Vector3(0.0, 0.5, 0.0))]], material)


static func _log_mesh(material: Material) -> Mesh:
	var log: CylinderMesh = CylinderMesh.new()

	log.height = 1.0
	log.bottom_radius = LOG_RADIUS.x
	log.top_radius = LOG_RADIUS.y
	log.radial_segments = LOG_SIDES
	log.rings = 1

	return _merged([[log, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.5, 0.0))]], material)


## Prisma de lona: a cumeeira corre ao longo de Z, a boca fica em +Z.
static func _tent_mesh(material: Material) -> Mesh:
	return _merged(
		[[PrismMesh.new(), Transform3D(Basis.IDENTITY, Vector3(0.0, 0.5, 0.0))]], material
	)


static func _flame_mesh(material: Material) -> Mesh:
	var cone: CylinderMesh = CylinderMesh.new()

	cone.height = 1.0
	cone.bottom_radius = 0.5
	cone.top_radius = 0.0
	cone.radial_segments = 6
	cone.rings = 1

	return _merged([[cone, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.5, 0.0))]], material)


static func _watchtower_mesh(material: Material) -> Mesh:
	var pieces: Array = TOWER_BOXES.map(_placed_box)
	var roof: PrismMesh = PrismMesh.new()

	pieces.append([roof, Transform3D(Basis.from_scale(TOWER_ROOF[0]), TOWER_ROOF[1])])

	return _merged(pieces, material)


static func _placed_box(box: Array) -> Array:
	return [BoxMesh.new(), Transform3D(Basis.from_scale(box[0]), box[1])]


## Uma malha só com as formas dadas ([PrimitiveMesh, Transform3D]) e o material.
static func _merged(pieces: Array, material: Material) -> ArrayMesh:
	var tool: SurfaceTool = SurfaceTool.new()

	tool.begin(Mesh.PRIMITIVE_TRIANGLES)

	for piece: Array in pieces:
		tool.append_from(piece[0], 0, piece[1])

	tool.set_material(material)

	return tool.commit()
