class_name BenchToggles
extends RefCounted
## Opções que o play_bench liga e desliga no mesmo lançamento para medir o custo de cada uma
## (on = custo tirado). O estado normal é o que a cena tinha ao criar.

const CHUNK_MIDDLE: Vector3 = Vector3(32.0, 0.0, 32.0)

var by_name: Dictionary[String, Callable] = {
	"shadows": _toggle_shadows,
	"grass": _toggle_grass,
	"post": _toggle_post,
	"shadow_hard": _toggle_shadow_hard,
	"atlas_2048": _toggle_atlas_2048,
	"horizon_shadow": _toggle_horizon_shadow,
	"ground_shadow": _toggle_ground_shadow,
	"flora_shadow": _toggle_flora_shadow,
	"flora_shadow_whole": _toggle_flora_shadow_whole,
	"far_grass": _toggle_far_grass.bind("*"),
	"far_grass_horizon": _toggle_far_grass.bind("HORIZON"),
	"flora_view": _toggle_flora_view.bind(0.0),
	"flora_view_far": _toggle_flora_view.bind(70.0),
	"flora_ground": _toggle_flora_reach.bind(WildsChunkContent.Reach.GROUND),
	"flora_shrub": _toggle_flora_reach.bind(WildsChunkContent.Reach.SHRUB),
	"flora_tree": _toggle_flora_reach.bind(WildsChunkContent.Reach.TREE),
	"fruit_shadow": _toggle_fruit_shadow,
	"horizon_view": _toggle_horizon_view,
	"mipmap_half": _toggle_mipmap_bias.bind(-0.5),
	"mipmap_zero": _toggle_mipmap_bias.bind(0.0),
	"occlusion": _toggle_occlusion,
	"smaa": _toggle_smaa,
	"ssao": _toggle_environment.bind(&"ssao_enabled"),
	"ssil": _toggle_environment.bind(&"ssil_enabled"),
	"glow": _toggle_environment.bind(&"glow_enabled"),
	"fog": _toggle_environment.bind(&"fog_enabled"),
	"ssao_low": _toggle_ssao_low,
	"anisotropy_4": _toggle_anisotropy_4,
	"sky": _toggle_sky,
	"half_size": _toggle_half_size,
	"water": _toggle_water,
	"water_reflection": _toggle_water_shader.bind(&"reflection_strength", 0.85),
	"water_caustics": _toggle_water_shader.bind(&"caustics_strength", 1.1),
}

var _player: Node3D
var _sun: DirectionalLight3D
var _grass: Node3D
var _environment: Environment
var _post_normal: Dictionary[StringName, bool] = {}
var _horizon: GeometryInstance3D
var _streamer: WildsStreamer
## Sombra que cada malha tinha antes de o toggle tirar (devolvida igual).
var _casting_before: Dictionary[GeometryInstance3D, GeometryInstance3D.ShadowCastingSetting] = {}
## Grupos só de sombra ligados quando o toggle foi usado pela primeira vez.
var _thin: Array[Node] = []


func _init(hub: Node3D) -> void:
	_player = hub.get_node("Player")
	_sun = hub.get_node("Sun")
	_grass = hub.get_node("OpenWorld/Grass")
	_environment = (hub.get_node("WorldEnvironment") as WorldEnvironment).environment
	_horizon = hub.get_node("WildsHorizon")
	_streamer = hub.get_node("WildsStreamer")

	for property: StringName in [
		&"ssao_enabled", &"glow_enabled", &"fog_enabled", &"volumetric_fog_enabled"
	]:
		_post_normal[property] = _environment.get(property)


func _toggle_shadows(is_on: bool) -> void:
	_sun.shadow_enabled = not is_on


func _toggle_grass(is_on: bool) -> void:
	_grass.visible = not is_on


func _toggle_post(is_on: bool) -> void:
	for property in _post_normal:
		_environment.set(property, _post_normal[property] and not is_on)


func _toggle_environment(is_on: bool, property: StringName) -> void:
	_environment.set(property, not is_on)


## Sombra de contato com menos amostras (qualidade baixa do motor), no mesmo meio tamanho.
func _toggle_ssao_low(is_on: bool) -> void:
	RenderingServer.environment_set_ssao_quality(
		RenderingServer.ENV_SSAO_QUALITY_LOW if is_on else RenderingServer.ENV_SSAO_QUALITY_MEDIUM,
		true,
		0.5,
		2,
		50.0,
		300.0
	)


func _toggle_anisotropy_4(is_on: bool) -> void:
	_player.get_viewport().anisotropic_filtering_level = (
		Viewport.ANISOTROPY_4X if is_on else Viewport.ANISOTROPY_8X
	)


## Fundo de cor lisa no lugar do céu desenhado.
func _toggle_sky(is_on: bool) -> void:
	_environment.background_mode = Environment.BG_COLOR if is_on else Environment.BG_SKY


## Metade da largura e da altura: o que cai é o peso de pintar pontos, o que fica é o dos vértices.
func _toggle_half_size(is_on: bool) -> void:
	_player.get_viewport().scaling_3d_scale = 0.5 if is_on else 1.0


func _toggle_mipmap_bias(is_on: bool, bias: float) -> void:
	var project_bias: float = ProjectSettings.get_setting(
		"rendering/textures/default_filters/texture_mipmap_bias"
	)

	_player.get_viewport().texture_mipmap_bias = bias if is_on else project_bias


func _toggle_occlusion(is_on: bool) -> void:
	_player.get_viewport().use_occlusion_culling = not is_on


func _toggle_smaa(is_on: bool) -> void:
	_player.get_viewport().screen_space_aa = (
		Viewport.SCREEN_SPACE_AA_DISABLED if is_on else Viewport.SCREEN_SPACE_AA_SMAA
	)


func _toggle_shadow_hard(is_on: bool) -> void:
	RenderingServer.directional_soft_shadow_filter_set_quality(
		RenderingServer.SHADOW_QUALITY_HARD if is_on else RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM
	)


func _toggle_atlas_2048(is_on: bool) -> void:
	RenderingServer.directional_shadow_atlas_set_size(2048 if is_on else 4096, true)


func _toggle_horizon_shadow(is_on: bool) -> void:
	_set_casting([_horizon], is_on)


## Chão de cada pedaço carregado (malha com o material do chão do mundo).
func _toggle_ground_shadow(is_on: bool) -> void:
	_set_casting(_streamer.find_children("*", "MeshInstance3D", true, false), is_on)


## Árvores, arbustos e pedras dos pedaços (MultiMesh).
func _toggle_flora_shadow(is_on: bool) -> void:
	var thin: Array[Node] = _thin_casters()
	var casters: Array[Node] = _streamer.find_children("*", "MultiMeshInstance3D", true, false)

	_set_casting(casters.filter(func(caster: Node) -> bool: return caster not in thin), is_on)

	for caster: MultiMeshInstance3D in thin:
		caster.visible = not is_on


## Tira o capim de longe (WildsFarGrass): todas as faixas ou só a de nome band.
func _toggle_far_grass(is_on: bool, band: String) -> void:
	for grass: Node in _streamer.find_children("FarGrass", "", true, false):
		for view: Node3D in grass.find_children(band, "MultiMeshInstance3D", false, false):
			view.visible = not is_on


## Plantas de pedaços que começam a mais de from metros do jogador, fora da tela.
func _toggle_flora_view(is_on: bool, from: float) -> void:
	for group: MultiMeshInstance3D in _streamer.find_children(
		"*", "MultiMeshInstance3D", true, false
	):
		var away: Vector3 = (
			(group.global_position + CHUNK_MIDDLE - _player.global_position).abs() - CHUNK_MIDDLE
		)

		if maxf(away.x, away.z) >= from or from == 0.0:
			if group not in _thin_casters():
				group.transparency = 0.0
				group.layers = 0 if is_on else 1


## Plantas de um alcance só (chão, arbusto ou árvore), fora da tela.
func _toggle_flora_reach(is_on: bool, reach: WildsChunkContent.Reach) -> void:
	for group: MultiMeshInstance3D in _streamer.find_children(
		"*", "MultiMeshInstance3D", true, false
	):
		if _reach_of(group) == reach and group not in _thin_casters():
			group.layers = 0 if is_on else 1


## WildsChunkContent.Reach do grupo, ou -1 se não é planta de um pedaço.
func _reach_of(group: MultiMeshInstance3D) -> int:
	var content: WildsChunkContent = group.get_parent() as WildsChunkContent

	return WildsChunkContent.reach_of(WildsFlora.kind_of(content.key_of(group))) if content else -1


func _toggle_fruit_shadow(is_on: bool) -> void:
	_set_casting(
		_streamer.find_children("*", "MultiMeshInstance3D", true, false).filter(
			func(group: MultiMeshInstance3D) -> bool: return _is_fruit(group.multimesh.mesh)
		),
		is_on
	)


func _is_fruit(mesh: Mesh) -> bool:
	var material: Material = mesh.surface_get_material(0) if mesh else null

	return material != null and "Fruit" in material.resource_name


func _toggle_horizon_view(is_on: bool) -> void:
	_horizon.visible = not is_on


## Ao contrário dos outros, liga o caro: a copa inteira na sombra no lugar da malha rala
## (WildsThinCrown), para comparar custo e imagem.
func _toggle_flora_shadow_whole(is_on: bool) -> void:
	for caster: MultiMeshInstance3D in _thin_casters():
		var group: MultiMeshInstance3D = caster.get_parent().get_child(caster.get_index() - 1)

		caster.visible = not is_on
		group.cast_shadow = (
			GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			if is_on
			else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		)


func _thin_casters() -> Array[Node]:
	if _thin.is_empty():
		_thin = _streamer.find_children("*", "MultiMeshInstance3D", true, false).filter(
			func(caster: MultiMeshInstance3D) -> bool:
				return (
					caster.visible
					and (
						caster.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
					)
				)
		)

	return _thin


func _set_casting(meshes: Array, is_off: bool) -> void:
	for mesh: GeometryInstance3D in meshes:
		if is_off:
			_casting_before[mesh] = mesh.cast_shadow
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif _casting_before.has(mesh):
			mesh.cast_shadow = _casting_before[mesh]


## Quem faz sombra embaixo de root, somado por malha (nós e instâncias).
static func print_casters(root: Node) -> void:
	var totals: Dictionary[String, Vector2i] = {}

	for node in root.find_children("*", "GeometryInstance3D", true, false):
		var geometry: GeometryInstance3D = node as GeometryInstance3D
		var key: String = _caster_key(geometry)
		var instances: int = 1

		if geometry.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			continue

		if geometry is MultiMeshInstance3D:
			instances = (geometry as MultiMeshInstance3D).multimesh.instance_count

		totals[key] = totals.get(key, Vector2i.ZERO) + Vector2i(1, instances)

	for key in totals:
		print("PASS caster %s nodes=%d instances=%d" % [key, totals[key].x, totals[key].y])


static func _caster_key(geometry: GeometryInstance3D) -> String:
	var mesh: Mesh = null

	if geometry is MeshInstance3D:
		mesh = (geometry as MeshInstance3D).mesh

	if geometry is MultiMeshInstance3D:
		mesh = (geometry as MultiMeshInstance3D).multimesh.mesh

	if mesh == null:
		return geometry.get_class()

	return (
		"%s %s verts=%d"
		% [geometry.get_class(), mesh.resource_path.get_file(), _vertex_count(mesh)]
	)


static func _vertex_count(mesh: Mesh) -> int:
	var total: int = 0

	for surface in mesh.get_surface_count():
		total += mesh.surface_get_array_len(surface)

	return total


## Rios e lagos escondidos (o custo do shader da água na tela).
func _toggle_water(is_on: bool) -> void:
	for water: Node in _streamer.find_children("Water*", "MeshInstance3D", true, false):
		(water as MeshInstance3D).visible = not is_on


## Uma parte do shader da água desligada (valor 0), normal = o valor do estilo do andar.
func _toggle_water_shader(is_on: bool, parameter: StringName, normal: float) -> void:
	WaterWorld.WATER_MATERIAL.set_shader_parameter(parameter, 0.0 if is_on else normal)
