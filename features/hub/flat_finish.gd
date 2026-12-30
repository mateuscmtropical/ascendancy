@tool
class_name FlatFinish
extends RefCounted
## Tira o ar de plástico do material de cor pura (só cor de vértice ou de material, sem textura):
## ganha normal e roughness de tinta pincelada ou de metal batido, projetados pelos três eixos,
## porque esses modelos não têm UV que preste. Roda no import. Forças do Claude; texturas de
## tools_src/make_flat_finish.py, em .res para não depender da ordem do import.

const METAL_FROM: float = 0.4
const NORMALS: Dictionary[bool, Texture2D] = {
	false: preload("res://art/materials/finish/paint_normal.res"),
	true: preload("res://art/materials/finish/metal_normal.res"),
}
const ROUGHNESS: Dictionary[bool, Texture2D] = {
	false: preload("res://art/materials/finish/paint_roughness.res"),
	true: preload("res://art/materials/finish/metal_roughness.res"),
}
## Textura de cor da vila sem mapa de brilho -> o mapa, tirado da própria cor.
const ROUGHNESS_BY_COLOR: Dictionary[String, Texture2D] = {
	"T_Sandstone_BaseColor.png": preload("res://art/materials/finish/T_Sandstone_roughness.res"),
	"T_TownStone_BaseColor.png": preload("res://art/materials/finish/T_TownStone_roughness.res"),
	"T_TownBrick_BaseColor.png": preload("res://art/materials/finish/T_TownBrick_roughness.res"),
	"T_CathedralStone_BaseColor.png":
	preload("res://art/materials/finish/T_CathedralStone_roughness.res"),
	"T_TownPlaster_BaseColor.png":
	preload("res://art/materials/finish/T_TownPlaster_roughness.res"),
	"T_RockTrim_BaseColor.png": preload("res://art/materials/finish/T_RockTrim_roughness.res"),
	"T_CathedralTrim_BaseColor.png":
	preload("res://art/materials/finish/T_CathedralTrim_roughness.res"),
	"T_WoodTrim_BaseColor.png": preload("res://art/materials/finish/T_WoodTrim_roughness.res"),
	"T_BoardWall_BaseColor.png": preload("res://art/materials/finish/T_BoardWall_roughness.res"),
	"T_RoundTiles_BaseColor.png": preload("res://art/materials/finish/T_RoundTiles_roughness.res"),
	"T_SlateTiles_BaseColor.png": preload("res://art/materials/finish/T_SlateTiles_roughness.res"),
}
const NORMAL_SCALE: Dictionary[bool, float] = {false: 0.45, true: 0.35}
## A textura só abaixa o brilho; a conta sobe para a média ficar a do material.
const TEXTURE_MEAN: Dictionary[bool, float] = {false: 0.88, true: 0.8}
## Repetições por metro: na casa e na peça de mão.
const PER_METER: Vector2 = Vector2(0.8, 4.0)
const SMALL_METERS: float = 1.5
## A média dos mapas de ROUGHNESS_BY_COLOR.
const MAP_MEAN: float = 0.88
## Rosto e cabelo ficam lisos (style-bible); olho e vidro têm o próprio brilho.
const SMOOTH_NAMES: Array[String] = ["skin", "eye", "hair", "face", "glass", "window", "teeth"]


static func apply_to(scene: Node) -> void:
	for node in scene.find_children("*", "MeshInstance3D", true, false):
		var body: MeshInstance3D = node as MeshInstance3D

		# No corpo que se dobra, a projeção pelos eixos escorregaria sobre a pele.
		if body.mesh == null or body.skin != null:
			continue

		for surface in body.mesh.get_surface_count():
			_finish(body.mesh.surface_get_material(surface) as BaseMaterial3D, body.get_aabb())


static func is_flat(material: BaseMaterial3D) -> bool:
	var called: String = material.resource_name.to_lower()

	return (
		material.albedo_texture == null
		and material.normal_texture == null
		and material.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED
		and not material.emission_enabled
		and not SMOOTH_NAMES.any(func(part: String) -> bool: return called.contains(part))
	)


static func _finish(material: BaseMaterial3D, box: AABB) -> void:
	if material == null:
		return

	if material.albedo_texture != null:
		roughen(material)

	if not is_flat(material):
		return

	var is_metal: bool = material.metallic >= METAL_FROM
	var is_small: bool = box.get_longest_axis_size() < SMALL_METERS

	material.normal_enabled = true
	material.normal_texture = NORMALS[is_metal]
	material.normal_scale = NORMAL_SCALE[is_metal]
	material.roughness_texture = ROUGHNESS[is_metal]
	material.roughness = minf(material.roughness / TEXTURE_MEAN[is_metal], 1.0)
	material.uv1_triplanar = true
	material.uv1_scale = Vector3.ONE * (PER_METER.y if is_small else PER_METER.x)


## A textura da vila que só tinha cor e relevo ganha o brilho dela, no mesmo UV.
static func roughen(material: BaseMaterial3D) -> void:
	var color: String = material.albedo_texture.resource_path.get_file()

	if material.roughness_texture != null or not ROUGHNESS_BY_COLOR.has(color):
		return

	material.roughness_texture = ROUGHNESS_BY_COLOR[color]
	material.roughness = minf(material.roughness / MAP_MEAN, 1.0)
