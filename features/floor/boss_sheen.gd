class_name BossSheen
extends RefCounted
## A luz no corpo do chefe, para o golpe dele se ler numa sala escura (BossCatalog, "sheen"): a
## borda acesa em todas as peças (boss_rim.gdshader) e, no slime, a carne de geleia molhada
## (gel_body.gdshader). Cada chefe tem os seus materiais: o bicho comum da espécie fica como é.
## Números do Claude.

const RIM: Shader = preload("res://art/shaders/boss_rim.gdshader")
const GEL: Shader = preload("res://art/shaders/gel_body.gdshader")
## O material do corpo do slime no modelo (slime.glb).
const GEL_SKIN: String = "M_Slime"
const NOISE_SIDE: int = 128

static var _noise: NoiseTexture2D


## sheen: rim (a cor da borda), strength (a força dela) e is_gel.
static func light(meshes: Array[GeometryInstance3D], sheen: Dictionary) -> void:
	var rim: ShaderMaterial

	if sheen.is_empty():
		return

	rim = ShaderMaterial.new()
	rim.shader = RIM
	rim.set_shader_parameter(&"color", sheen["rim"])
	rim.set_shader_parameter(&"strength", sheen["strength"])

	for piece in meshes:
		var body: MeshInstance3D = piece as MeshInstance3D

		if body == null or body.mesh == null:
			continue

		for surface in body.mesh.get_surface_count():
			var own: Material = body.get_active_material(surface)

			if own != null:
				body.set_surface_override_material(surface, _lit(own, rim, sheen, body))


static func _lit(
	own: Material, rim: ShaderMaterial, sheen: Dictionary, body: MeshInstance3D
) -> Material:
	var skin: StandardMaterial3D = own as StandardMaterial3D
	var lit: Material

	if sheen.get("is_gel", false) and skin != null and skin.resource_name == GEL_SKIN:
		return _gel(skin, body.get_aabb().size.y)

	# Quem já tem segunda passada (ou não é sólido) fica como está.
	if own.next_pass != null or (skin != null and skin.transparency != 0):
		return own

	lit = own.duplicate()
	lit.next_pass = rim

	return lit


static func _gel(skin: StandardMaterial3D, height: float) -> ShaderMaterial:
	var gel: ShaderMaterial = ShaderMaterial.new()

	gel.shader = GEL
	gel.set_shader_parameter(&"skin", skin.albedo_texture)
	gel.set_shader_parameter(&"noise", _clouds())
	gel.set_shader_parameter(&"body_height", height)

	return gel


static func _clouds() -> NoiseTexture2D:
	if _noise == null:
		_noise = NoiseTexture2D.new()
		_noise.width = NOISE_SIDE
		_noise.height = NOISE_SIDE
		_noise.seamless = true
		_noise.generate_mipmaps = true
		_noise.noise = FastNoiseLite.new()
		(_noise.noise as FastNoiseLite).frequency = 4.0 / NOISE_SIDE

	return _noise
