class_name BossSheen
extends RefCounted
## A luz no corpo do chefe, para o golpe dele se ler numa sala escura (BossCatalog, "sheen"): a
## borda acesa em todas as peças (boss_rim.gdshader) e, no slime, a carne de geleia molhada
## (gel_body.gdshader). Cada chefe tem os seus materiais. O slime grande comum veste a mesma
## geleia, uma só para todos (wet): na sombra, ele era um recorte verde liso. Números do Claude.

const RIM: Shader = preload("res://art/shaders/boss_rim.gdshader")
const GEL: Shader = preload("res://art/shaders/gel_body.gdshader")
## O material do corpo do slime no modelo (slime.glb).
const GEL_SKIN: String = "M_Slime"
const NOISE_SIDE: int = 128

## A carne funda do slime grande comum, mais clara que a do Mire, e a borda dele, mais funda: a céu
## aberto a do Mire ficava leitosa.
const COMMON_DEEP: Color = Color(0.02, 0.26, 0.05)
const COMMON_THIN: Color = Color(0.24, 0.78, 0.1)
const COMMON_MIRROR: float = 0.22

static var _noise: NoiseTexture2D
static var _common: ShaderMaterial


## A geleia do slime grande comum.
static func wet(meshes: Array[GeometryInstance3D]) -> void:
	for piece in meshes:
		var body: MeshInstance3D = piece as MeshInstance3D

		if body == null or body.mesh == null:
			continue

		for surface in body.mesh.get_surface_count():
			var skin: StandardMaterial3D = (
				body.mesh.surface_get_material(surface) as StandardMaterial3D
			)

			if skin == null or skin.resource_name != GEL_SKIN:
				continue

			if _common == null:
				_common = _gel(skin, body.get_aabb().size.y)
				_common.set_shader_parameter(&"deep", COMMON_DEEP)
				_common.set_shader_parameter(&"thin", COMMON_THIN)
				_common.set_shader_parameter(&"mirror", COMMON_MIRROR)

			body.set_surface_override_material(surface, _common)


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

			# O Mire tem a geleia dele, não a do slime comum.
			if own == _common and own != null:
				own = body.mesh.surface_get_material(surface)

			if own != null:
				body.set_surface_override_material(surface, _lit(own, rim, sheen, body))


## The lit edge alone, on the plain solid skins of a body with a scene of its own: what already
## burns there (crest, power, eyes) stays as its artist left it.
static func edge(meshes: Array[GeometryInstance3D], sheen: Dictionary) -> void:
	var plain: Array[GeometryInstance3D] = []

	for piece in meshes:
		var body: MeshInstance3D = piece as MeshInstance3D

		if body == null or body.mesh == null:
			continue

		if range(body.mesh.get_surface_count()).all(_is_plain.bind(body)):
			plain.append(body)

	light(plain, sheen)


static func _is_plain(surface: int, body: MeshInstance3D) -> bool:
	var own: Material = body.get_active_material(surface)

	return own == null or (own is StandardMaterial3D and not own.emission_enabled)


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
