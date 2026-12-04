class_name WildsPlantFade
extends RefCounted
## O sumiço das plantas com a distância, feito pelo material: cada uma some num pontilhado, no
## passe opaco (distance_fade.gdshaderinc nas folhas, o do próprio motor nos outros materiais). O
## sumiço de grupo do motor (visibility_range_fade_mode) manda a planta para o passe transparente,
## que pinta cada camada de folha com luz e sombra. Só o grupo que pode estar tão longe recebe estes
## materiais: o recorte custa em toda a tela que a planta cobre.

## Anéis em que o pedaço pode estar onde a planta some; nos mais próximos, o canto mais longe dele
## ainda fica antes disso.
const USES_BY_REACH: Dictionary[WildsChunkContent.Reach, Array] = {
	WildsChunkContent.Reach.GROUND: [],
	WildsChunkContent.Reach.SHRUB: [WildsThinCrown.Use.MIDDLE, WildsThinCrown.Use.FAR],
	WildsChunkContent.Reach.TREE: [WildsThinCrown.Use.FAR],
}

## [malha ou material, faixa] -> a versão que some.
static var _fading: Dictionary[Array, Resource] = {}


## De quantos a quantos metros da câmera a planta some. Da árvore com impostor, só até ele cobrir.
static func window_of(kind: WildsFlora.Kind) -> Vector2:
	var reach: WildsChunkContent.Reach = WildsChunkContent.reach_of(kind)
	var middle: float = WildsChunkContent.RANGE_BY_REACH[reach]
	var margin: float = WildsChunkContent.FADE_MARGIN_BY_REACH[reach]
	var has_impostor: bool = WildsImpostors.SLOT_BY_KIND.has(kind)

	return Vector2(middle - margin, middle if has_impostor else middle + margin)


## Distância (m) do centro de um grupo em que todas as plantas dele, até a mais próxima, já sumiram.
static func group_end_of(kind: WildsFlora.Kind) -> float:
	return end_in_cell(window_of(kind), WildsChunk.SIZE / WildsFlora.rules()[kind].cells)


## O mesmo para plantas que somem em window, num grupo de cell metros de lado.
static func end_in_cell(window: Vector2, cell: float) -> float:
	return window.y + (Vector2.ONE * cell / 2.0).length()


## Até onde o motor desenha o grupo. O chão miúdo ainda some pelo motor.
static func set_range(group: GeometryInstance3D, kind: WildsFlora.Kind) -> void:
	var reach: WildsChunkContent.Reach = WildsChunkContent.reach_of(kind)

	group.visibility_range_end = group_end_of(kind)

	if reach == WildsChunkContent.Reach.GROUND:
		group.visibility_range_end = WildsChunkContent.RANGE_BY_REACH[reach]
		group.visibility_range_end_margin = WildsChunkContent.FADE_MARGIN_BY_REACH[reach]
		group.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF


## A malha da planta no anel use. Quem ainda faz sombra (casts_shadow) fica com a de sempre no anel
## do meio: o sumiço do material do motor mede da câmera, e no mapa de sombra ela é a do sol.
static func worn_at(
	mesh: Mesh, kind: WildsFlora.Kind, use: WildsThinCrown.Use, casts_shadow: bool = false
) -> Mesh:
	var can_fade: bool = use in USES_BY_REACH[WildsChunkContent.reach_of(kind)]
	var is_shadow_safe: bool = use == WildsThinCrown.Use.FAR or not casts_shadow

	return mesh_of(mesh, window_of(kind)) if can_fade and is_shadow_safe else mesh


## mesh com os materiais que somem em window.
static func mesh_of(mesh: Mesh, window: Vector2) -> Mesh:
	var key: Array = [mesh, window]
	var fading: Mesh = _fading.get(key)

	if fading != null:
		return fading

	fading = mesh.duplicate() as Mesh

	for surface in fading.get_surface_count():
		fading.surface_set_material(
			surface, material_of(fading.surface_get_material(surface), window)
		)

	_fading[key] = fading

	return fading


## O material com a mesma aparência que some em window.
static func material_of(material: Material, window: Vector2) -> Material:
	var key: Array = [material, window]

	if not _fading.has(key):
		_fading[key] = _faded_copy(material, window)

	return _fading[key]


static func _faded_copy(material: Material, window: Vector2) -> Material:
	var copy: Material = material.duplicate()
	var leaves: ShaderMaterial = copy as ShaderMaterial
	var solid: BaseMaterial3D = copy as BaseMaterial3D

	if leaves != null:
		leaves.shader = WildsFoliage.FADING_SHADER
		leaves.set_shader_parameter(&"fade_start", window.x)
		leaves.set_shader_parameter(&"fade_end", window.y)

		return leaves

	# Com o mínimo além do máximo, o motor apaga para longe em vez de para perto.
	solid.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
	solid.distance_fade_min_distance = window.y
	solid.distance_fade_max_distance = window.x

	return solid
