class_name BenchAlternatives
extends RefCounted
## Opções a mais para o play_bench medir (junto das de BenchToggles): tetos de ganho de ideias
## ainda não feitas. on = custo tirado. Nenhuma delas vale como imagem: só dizem quanto há a
## ganhar antes de alguém escrever a versão sem perda.

const WIND_LINE: String = "VERTEX += transpose(inv_basis) * sway_offset;"
const OPAQUE_CODE: String = "shader_type spatial; render_mode cull_disabled;"
const CANOPY_INCLUDE: String = "res://art/shaders/foliage_canopy.gdshaderinc"
const CANOPY_INCLUDE_LINE: String = '#include "res://art/shaders/foliage_canopy.gdshaderinc"'

var by_name: Dictionary[String, Callable] = {
	"leaf_mips": _toggle_leaf_mips,
	"leaf_still": _toggle_leaf_still,
	"shadow_ring_2": _toggle_shadow_ring.bind(2),
	"flora_view_110": _toggle_flora_from.bind(110.0),
	"flora_view_160": _toggle_flora_from.bind(160.0),
	"flora_view_220": _toggle_flora_from.bind(220.0),
	"solid_cull_back": _toggle_solid_cull_back,
	"fade_off": _toggle_fade_off,
	"grass_still": _toggle_grass_still,
	"shadow_opaque": _toggle_shadow_opaque,
}

var _toggles: BenchToggles
var _streamer: WildsStreamer
var _player: Node3D
var _leaf_materials: Array[ShaderMaterial] = []
var _plain_texture_by_material: Dictionary[ShaderMaterial, Texture2D] = {}
var _mipped_by_texture: Dictionary[Texture2D, Texture2D] = {}
var _still_shader: Shader
var _grass_material: ShaderMaterial
var _grass_still_shader: Shader
var _opaque_material: ShaderMaterial


func _init(hub: Node3D, toggles: BenchToggles) -> void:
	_toggles = toggles
	_streamer = hub.get_node("WildsStreamer")
	_player = hub.get_node("Player")
	_grass_material = (hub.get_node("OpenWorld/Grass") as WildsGrass)._material


## Textura das folhas com mipmap (sem cuidar da cobertura do recorte: é só o teto de ganho).
func _toggle_leaf_mips(is_on: bool) -> void:
	for material in _foliage_materials():
		var plain: Texture2D = _plain_texture_by_material.get(material)

		if plain == null:
			continue

		material.set_shader_parameter(&"albedo_texture", _mipped(plain) if is_on else plain)


## Copa sem a conta do vento no vértice (teto de ganho de um vértice mais barato).
func _toggle_leaf_still(is_on: bool) -> void:
	if _still_shader == null:
		_still_shader = _build_still_shader()

	for material in _foliage_materials():
		material.shader = _still_shader if is_on else WildsFoliage.FOLIAGE_SHADER


## Sombra das plantas do anel ring de pedaços em volta do jogador.
func _toggle_shadow_ring(is_on: bool, ring: int) -> void:
	var focus: Vector2i = WildsChunk.coords_of(_player.global_position.x, _player.global_position.z)

	for child in _streamer.get_children():
		var view: WildsChunkView = child as WildsChunkView
		var away: Vector2i = (view.chunk.coords - focus).abs() if view else Vector2i.ZERO

		if view and maxi(away.x, away.y) == ring:
			view.set_shadowed(not is_on)


func _toggle_flora_from(is_on: bool, from: float) -> void:
	_toggles._toggle_flora_view(is_on, from)


func _foliage_materials() -> Array[ShaderMaterial]:
	var seen: Dictionary[Material, bool] = {}

	if not _leaf_materials.is_empty():
		return _leaf_materials

	for group: MultiMeshInstance3D in _flora_groups():
		_collect_foliage(group.multimesh.mesh, seen)

	return _leaf_materials


func _collect_foliage(mesh: Mesh, seen: Dictionary[Material, bool]) -> void:
	if mesh == null:
		return

	for surface in mesh.get_surface_count():
		var material: Material = mesh.surface_get_material(surface)
		var leaf: ShaderMaterial = material as ShaderMaterial

		if seen.has(material) or not WildsFoliage.is_foliage_material(material):
			continue

		seen[material] = true
		_leaf_materials.append(leaf)
		_plain_texture_by_material[leaf] = leaf.get_shader_parameter(&"albedo_texture")


func _mipped(texture: Texture2D) -> Texture2D:
	var image: Image

	if _mipped_by_texture.has(texture):
		return _mipped_by_texture[texture]

	image = texture.get_image()

	if image.is_compressed():
		image.decompress()

	image.generate_mipmaps()
	_mipped_by_texture[texture] = ImageTexture.create_from_image(image)
	print(
		(
			"BENCH leaf texture %s %dx%d format=%d"
			% [texture.resource_path, image.get_width(), image.get_height(), image.get_format()]
		)
	)

	return _mipped_by_texture[texture]


func _build_still_shader() -> Shader:
	var shader: Shader = Shader.new()
	var include: String = FileAccess.get_file_as_string(CANOPY_INCLUDE)
	var code: String = WildsFoliage.FOLIAGE_SHADER.code

	shader.code = code.replace(CANOPY_INCLUDE_LINE, include.replace(WIND_LINE, ""))

	return shader


## Casca, pedra, fruta e pináculo (materiais opacos comuns) sem as faces de trás.
func _toggle_solid_cull_back(is_on: bool) -> void:
	var seen: Dictionary[Material, bool] = {}

	for group: MultiMeshInstance3D in _flora_groups():
		_set_cull(group.multimesh.mesh, is_on, seen)


func _set_cull(mesh: Mesh, is_back: bool, seen: Dictionary[Material, bool]) -> void:
	if mesh == null:
		return

	for surface in mesh.get_surface_count():
		var material: BaseMaterial3D = mesh.surface_get_material(surface) as BaseMaterial3D

		if material == null or seen.has(material):
			continue

		seen[material] = true

		if material.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED:
			material.cull_mode = (
				BaseMaterial3D.CULL_BACK if is_back else BaseMaterial3D.CULL_DISABLED
			)


## Grupos de planta sem o desvanecer do motor no fim do alcance (somem de uma vez).
func _toggle_fade_off(is_on: bool) -> void:
	var mode: GeometryInstance3D.VisibilityRangeFadeMode = (
		GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
		if is_on
		else GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	)

	for group: MultiMeshInstance3D in _flora_groups():
		if group.get_parent() is WildsChunkContent:
			group.visibility_range_fade_mode = mode


## Capim de perto sem a conta do vento no vértice.
func _toggle_grass_still(is_on: bool) -> void:
	if _grass_still_shader == null:
		_grass_still_shader = Shader.new()
		_grass_still_shader.code = WildsGrass.SHADER.code.replace(
			"VERTEX.xz += bend * tip * tip * shown;", ""
		)

	_grass_material.shader = _grass_still_shader if is_on else WildsGrass.SHADER


## Copas que só fazem sombra sem o recorte da folha (cartão inteiro, sem fragment shader).
func _toggle_shadow_opaque(is_on: bool) -> void:
	if _opaque_material == null:
		_opaque_material = ShaderMaterial.new()
		_opaque_material.shader = Shader.new()
		_opaque_material.shader.code = OPAQUE_CODE

	for caster: MultiMeshInstance3D in _toggles._thin_casters():
		caster.material_override = _opaque_material if is_on else null


func _flora_groups() -> Array[Node]:
	return _streamer.find_children("*", "MultiMeshInstance3D", true, false)
