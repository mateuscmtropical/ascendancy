class_name CreatureCinder
extends RefCounted
## O corpo que o fogo matou (CreatureVanish.is_burned): a pele vira carvão em manchas enquanto ele
## cai (char_over), com brasa viva nas rachaduras; ele fica assim no chão e, no fim, o fogo o come
## pelas bordas até não sobrar nada (eat). Cada superfície troca o material dela por um só deste
## corpo, com a cor, a pintura e os recortes do antigo: a troca não se vê. Antes ele caía limpo e
## acendia inteiro de uma cor só: nos salões, de olho mais aberto, era um recorte de papel laranja.

const SHADER: Shader = preload("res://features/mobs/creature_cinder.gdshader")
## Quanto demora para virar carvão: acaba debaixo da silhueta que o mostra por cima das chamas
## (CreatureVanish.IN_FIRE_SECONDS), e quando ela some ele já é outro.
const CHAR_SECONDS: float = 0.7
## Do desfazer, a parte em que acaba de virar carvão quem morreu sem cair.
const CHAR_SHARE: float = 0.25
## O fogo preto (CreatureVanish.BLACK_FIRE): carvão mais fundo, brasa cinza-violeta.
const BLACK_LOOK: Dictionary[StringName, Color] = {
	&"coal": Color(0.012, 0.012, 0.015),
	&"ash": Color(0.13, 0.13, 0.17),
	&"ember": Color(0.3, 0.28, 0.44),
	&"white_heat": Color(0.82, 0.8, 1.0),
}


## Os materiais de carvão de meshes, um por superfície pintada; põe os que ainda faltam.
static func coals_of(meshes: Array[GeometryInstance3D], is_black: bool) -> Array[ShaderMaterial]:
	var coals: Array[ShaderMaterial] = []

	for mesh in meshes:
		coals.append_array(_coals_on(mesh as MeshInstance3D, is_black))

	return coals


## body vira carvão enquanto cai.
static func char_over(
	body: Node3D, meshes: Array[GeometryInstance3D], is_black: bool = false
) -> void:
	var coals: Array[ShaderMaterial] = coals_of(meshes, is_black)

	# Keep the surface materials alive until the child meshes have released their RIDs.
	# The charring tween ends before the fire overlay, even during prewarming.
	body.set_meta(&"cinder_materials", coals)
	body.create_tween().tween_method(_char.bind(coals), 0.0, 1.0, CHAR_SECONDS)


## O fogo come o corpo: de inteiro (share 0) a nada (1).
static func eat(coals: Array[ShaderMaterial], share: float) -> void:
	for coal in coals:
		coal.set_shader_parameter(
			&"charred", maxf(coal.get_shader_parameter(&"charred"), minf(share / CHAR_SHARE, 1.0))
		)
		coal.set_shader_parameter(&"gone", share)


## A pele de uma superfície: o material dela; quem se veste de shader (a geleia do slime) tem a que
## veio no modelo. Nada, na malha que só faz sombra.
static func skin_of(mesh: MeshInstance3D, surface: int) -> BaseMaterial3D:
	var skin: BaseMaterial3D = mesh.get_active_material(surface) as BaseMaterial3D

	return skin if skin != null else mesh.mesh.surface_get_material(surface) as BaseMaterial3D


## É do corpo (carne, pano, ferro), e não um efeito que se vê através?
static func is_solid(mesh: MeshInstance3D) -> bool:
	var skin: BaseMaterial3D

	if mesh.mesh == null or mesh.mesh.get_surface_count() == 0:
		return false

	skin = skin_of(mesh, 0)

	return (
		skin != null
		and skin.transparency != BaseMaterial3D.TRANSPARENCY_ALPHA
		and skin.blend_mode == BaseMaterial3D.BLEND_MODE_MIX
	)


static func _char(share: float, coals: Array[ShaderMaterial]) -> void:
	for coal in coals:
		coal.set_shader_parameter(&"charred", share)


static func _coals_on(mesh: MeshInstance3D, is_black: bool) -> Array[ShaderMaterial]:
	var coals: Array[ShaderMaterial] = []

	if mesh == null or mesh.mesh == null:
		return coals

	for surface in mesh.mesh.get_surface_count():
		var coal: ShaderMaterial = mesh.get_active_material(surface) as ShaderMaterial

		if coal == null or coal.shader != SHADER:
			coal = _coal_from(skin_of(mesh, surface), is_black)
			mesh.set_surface_override_material(surface, coal)

		if coal != null:
			coals.append(coal)

	return coals


static func _coal_from(skin: BaseMaterial3D, is_black: bool) -> ShaderMaterial:
	var is_cut: bool
	var coal: ShaderMaterial

	if skin == null:
		return null

	is_cut = skin.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	coal = ShaderMaterial.new()
	coal.shader = SHADER
	coal.set_shader_parameter(&"skin", skin.albedo_texture)
	coal.set_shader_parameter(&"tint", skin.albedo_color)
	coal.set_shader_parameter(&"painted", float(skin.vertex_color_use_as_albedo))
	coal.set_shader_parameter(&"cutout", skin.alpha_scissor_threshold if is_cut else 0.0)
	coal.set_shader_parameter(&"skin_metallic", skin.metallic)
	coal.set_shader_parameter(&"skin_roughness", skin.roughness)
	coal.set_shader_parameter(&"charred", 0.0)
	coal.set_shader_parameter(&"gone", 0.0)

	for color: StringName in BLACK_LOOK if is_black else {}:
		coal.set_shader_parameter(color, BLACK_LOOK[color])

	return coal
