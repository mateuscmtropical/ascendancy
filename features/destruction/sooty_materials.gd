class_name SootyMaterials
extends RefCounted
## A fuligem de quem estava perto de uma explosão, dentro do material da própria peça. A camada por
## cima (material_overlay) desenha a malha outra vez: no estouro cheio eram centenas de desenhos a
## mais por quadro. Aqui cada material conhecido (folhagem, bloco quebrável e o material padrão das
## cascas, frutas e pedras) tem uma versão igual com a fuligem dentro, e a quantidade continua indo
## por instância (scorch). Material que não tem versão segue com a camada por cima.

const SCORCH: StringName = &"scorch"
## Malha de aquecimento: do tamanho de nada, mas dentro da vista de qualquer câmera.
const WARM_SCALE: float = 0.0001
const SEEN_FROM_ANYWHERE: float = 1.0e6
const OVERLAY_SHADER: Shader = preload("res://art/shaders/soot_overlay.gdshader")
const STANDARD_SHADER: Shader = preload("res://art/shaders/sooty_standard.gdshader")
const TWO_SIDED_SHADER: Shader = preload("res://art/shaders/sooty_standard_two_sided.gdshader")
const FOLIAGE_SHADER: Shader = preload("res://art/shaders/foliage_canopy.gdshader")
const SOLID_SHADER: Shader = preload("res://art/shaders/foliage_canopy_solid.gdshader")
const BLOCK_SHADER: Shader = preload("res://art/shaders/breakable_block.gdshader")
## Shader limpo -> o mesmo com a fuligem dentro.
const SOOTY_BY_SHADER: Dictionary[Shader, Shader] = {
	FOLIAGE_SHADER: preload("res://art/shaders/foliage_canopy_sooty.gdshader"),
	SOLID_SHADER: preload("res://art/shaders/foliage_canopy_solid_sooty.gdshader"),
	BLOCK_SHADER: preload("res://art/shaders/breakable_block_sooty.gdshader"),
}
const BLOCK_PARAMETERS: Array[StringName] = [
	&"base_color",
	&"edge_color",
	&"edge_width",
	&"blotch_strength",
	&"blotch_scale",
	&"grain_strength",
	&"grain_scale",
	&"grain_axis",
]
## Os valores que cada shader limpo recebe (perguntar a lista ao motor espera a thread de desenho).
const PARAMETERS_BY_SHADER: Dictionary[Shader, Array] = {
	FOLIAGE_SHADER: WildsFoliage.LEAF_PARAMETERS,
	SOLID_SHADER: WildsFoliage.LEAF_PARAMETERS,
	BLOCK_SHADER: BLOCK_PARAMETERS,
}
const SHADER_BY_CULL: Dictionary[BaseMaterial3D.CullMode, Shader] = {
	BaseMaterial3D.CULL_BACK: STANDARD_SHADER,
	BaseMaterial3D.CULL_DISABLED: TWO_SIDED_SHADER,
}
## A versão com fuligem fica no próprio material limpo (meta): vive e morre com ele, e nenhuma lista
## do jogo segura material de estrutura que já saiu da cena. Quem duplica o material leva a meta
## junto: a conta guarda de quem é (Twin.owner) e a cópia refaz a dela.
const TWIN_META: StringName = &"sooty_twin"
const IS_TWIN_META: StringName = &"is_sooty_twin"
## O que o shader do material padrão com fuligem sabe fazer: o resto tem de estar como sai de
## fábrica, senão a versão com fuligem não teria a mesma cara e a peça fica com a camada por cima.
const COPIED_PROPERTIES: PackedStringArray = [
	"albedo_color",
	"albedo_texture",
	"vertex_color_use_as_albedo",
	"roughness",
	"metallic_specular",
	"normal_enabled",
	"normal_texture",
	"normal_scale",
	"cull_mode",
	"uv1_triplanar",
	"uv1_scale",
]

static var _overlay: ShaderMaterial
static var _factory_values: Dictionary[String, Variant] = {}


## A camada de fuligem por cima, uma só para todos (a quantidade vai por instância).
static func overlay() -> ShaderMaterial:
	if _overlay == null:
		_overlay = ShaderMaterial.new()
		_overlay.shader = OVERLAY_SHADER

	return _overlay


## Deixa view com amount de fuligem (0 limpa, 1 preta): dentro dos materiais dela, se todos têm
## versão com fuligem (a malha segue num desenho só); senão, com a camada por cima.
static func blacken(view: GeometryInstance3D, amount: float) -> void:
	var sooty: Array[ShaderMaterial] = _sooty_surfaces(view as MeshInstance3D)

	view.set_instance_shader_parameter(SCORCH, amount)

	if sooty.is_empty():
		view.material_overlay = overlay()

		return

	for surface in sooty.size():
		view.set_surface_override_material(surface, sooty[surface])


## Tira a fuligem de view (a quantidade fica na instância: zerá-la pergunta o padrão à thread de
## desenho, e sem os materiais de fuligem ela não aparece).
static func wash(view: MeshInstance3D) -> void:
	view.material_overlay = null

	for surface in view.get_surface_override_material_count():
		view.set_surface_override_material(surface, null)


## O material clean com a fuligem dentro, ou null se ele não tem versão assim. Feito uma vez por
## material: quem prepara as peças antes do golpe chama aqui para o estouro não montar nada.
static func of(clean: Material) -> ShaderMaterial:
	var known: Twin = _twin_of(clean)
	var sooty: ShaderMaterial = null

	if known != null:
		return known.material

	if clean is ShaderMaterial:
		sooty = _of_shader(clean)
	elif clean is BaseMaterial3D and _is_plain(clean):
		sooty = _of_standard(clean)

	if sooty != null:
		sooty.set_meta(IS_TWIN_META, true)

	clean.set_meta(TWIN_META, Twin.new(clean, sooty))

	return sooty


## material é uma das versões com fuligem feitas aqui.
static func is_sooty(material: Material) -> bool:
	return material != null and material.has_meta(IS_TWIN_META)


## A versão com fuligem de clean já está feita (quem aquece antes do golpe fez).
static func is_ready(clean: Material) -> bool:
	var known: Twin = _twin_of(clean)

	return known != null and known.material != null


## Desenha mesh com fuligem por um quadro, encolhida a nada, como filha de host: o motor só
## compila o shader de vez quando a malha passa pela câmera, e os materiais com fuligem ficam
## guardados aqui. Quem prepara as peças chama antes do golpe, para o estouro não compilar nada.
static func warm(mesh: Mesh, host: Node) -> void:
	var view: MeshInstance3D = MeshInstance3D.new()

	view.mesh = mesh
	view.transform = Transform3D(Basis.from_scale(Vector3.ONE * WARM_SCALE), Vector3.ZERO)
	view.extra_cull_margin = SEEN_FROM_ANYWHERE
	blacken(view, 1.0)
	host.add_child(view)
	host.get_tree().process_frame.connect(view.queue_free, CONNECT_ONE_SHOT)


## A camada por cima e o bloco quebrável com fuligem, desenhados junto com um efeito que se aquece
## (EffectPrewarm): ficam com ele, escondidos, e acendem de novo quando ele acende.
static func warm_under(effect: Node3D) -> void:
	var covered: MeshInstance3D = MeshInstance3D.new()
	var block: MeshInstance3D = MeshInstance3D.new()

	covered.mesh = BoxMesh.new()
	covered.material_overlay = overlay()
	covered.set_instance_shader_parameter(SCORCH, 1.0)
	effect.add_child(covered)
	block.mesh = BoxMesh.new()
	block.mesh.material = BreakablePiece.make_material(Color.WHITE, Color.WHITE)
	blacken(block, 1.0)
	effect.add_child(block)


## A versão com fuligem do material de cada superfície de view; vazio se alguma não tem.
static func _sooty_surfaces(view: MeshInstance3D) -> Array[ShaderMaterial]:
	var sooty: Array[ShaderMaterial] = []

	if view == null or view.mesh == null or view.material_override != null:
		return sooty

	for surface in view.mesh.get_surface_count():
		var material: ShaderMaterial = of(view.mesh.surface_get_material(surface))

		if material == null:
			return []

		sooty.append(material)

	return sooty


## O que já se sabe da versão de clean (null se nunca foi feita, ou se a meta veio de um original
## que clean duplicou).
static func _twin_of(clean: Material) -> Twin:
	var known: Twin = null

	if clean.has_meta(TWIN_META):
		known = clean.get_meta(TWIN_META) as Twin

	return known if known != null and known.owner.get_ref() == clean else null


static func _of_shader(clean: ShaderMaterial) -> ShaderMaterial:
	var sooty: ShaderMaterial = ShaderMaterial.new()

	if not SOOTY_BY_SHADER.has(clean.shader):
		return null

	sooty.resource_name = clean.resource_name
	sooty.shader = SOOTY_BY_SHADER[clean.shader]

	for parameter: StringName in PARAMETERS_BY_SHADER[clean.shader]:
		sooty.set_shader_parameter(parameter, clean.get_shader_parameter(parameter))

	return sooty


static func _of_standard(clean: BaseMaterial3D) -> ShaderMaterial:
	var sooty: ShaderMaterial = ShaderMaterial.new()

	sooty.resource_name = clean.resource_name
	sooty.shader = SHADER_BY_CULL[clean.cull_mode]
	sooty.set_shader_parameter(&"albedo_color", clean.albedo_color)
	sooty.set_shader_parameter(&"use_vertex_color", clean.vertex_color_use_as_albedo)
	sooty.set_shader_parameter(&"roughness", clean.roughness)
	sooty.set_shader_parameter(&"specular", clean.metallic_specular)
	sooty.set_shader_parameter(&"is_triplanar", clean.uv1_triplanar)
	sooty.set_shader_parameter(&"texture_scale", clean.uv1_scale)

	if clean.albedo_texture != null:
		sooty.set_shader_parameter(&"albedo_texture", clean.albedo_texture)

	if clean.normal_enabled:
		sooty.set_shader_parameter(&"normal_texture", clean.normal_texture)
		sooty.set_shader_parameter(&"normal_depth", clean.normal_scale)

	return sooty


## O material padrão só usa o que o shader com fuligem copia.
static func _is_plain(material: BaseMaterial3D) -> bool:
	if _factory_values.is_empty():
		_remember_factory_values()

	if not SHADER_BY_CULL.has(material.cull_mode):
		return false

	for property: String in _factory_values:
		if material.get(property) != _factory_values[property]:
			return false

	return true


static func _remember_factory_values() -> void:
	var fresh: StandardMaterial3D = StandardMaterial3D.new()

	for property: Dictionary in fresh.get_property_list():
		var is_saved: bool = property.usage & PROPERTY_USAGE_STORAGE != 0
		var is_look: bool = not (property.name in COPIED_PROPERTIES)

		if is_saved and is_look and not property.name.begins_with("resource_"):
			_factory_values[property.name] = fresh.get(property.name)


## A versão com fuligem de um material (null: ele não tem), e de quem ela é.
class Twin:
	extends RefCounted
	var owner: WeakRef
	var material: ShaderMaterial

	func _init(clean: Material, sooty: ShaderMaterial) -> void:
		owner = weakref(clean)
		material = sooty
