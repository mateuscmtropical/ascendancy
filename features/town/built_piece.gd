class_name BuiltPiece
extends RefCounted
## Uma peça dos lugares construídos por tools_src/haven_mesh.py (Glasshaven, Westfold), pronta para
## a cena: a malha de perto, tijolo por tijolo, com a colisão; a de longe, que entra no lugar dela;
## e a sombra das duas, que é a de longe. Distâncias: números do Claude, o dono não escolheu.

const SOLID: Array[String] = ["Stall_", "Barrel", "Crate", "bench", "Stool"]
const FAR_SUFFIX: String = "_far"
## A malha de perto troca pela de longe a tantos metros da beira da peça.
const NEAR: float = 42.0
## Metade da faixa de histerese. Uma decisão do motor escolhe as duas malhas, sem sobreposição.
const LOD_MARGIN: float = 1.0
const GONE_MARGIN: float = 10.0
## Sombra só até aqui (o sol do jogo não faz sombra mais longe).
const SHADOW_REACH: float = 150.0
const LAMP_FADE: Vector2 = Vector2(80.0, 30.0)


## models: "res://art/<pasta>/%s.gltf". seen_to: some de vez a tantos metros da beira (0 = nunca).
static func raise(
	models: String, piece: String, casts_shadow: bool = true, seen_to: float = 0.0
) -> Node3D:
	var near: Node3D = (load(models % piece) as PackedScene).instantiate()
	var near_mesh: MeshInstance3D = near.find_children("*", "MeshInstance3D", true, false)[0]
	var far_mesh: MeshInstance3D = _far_mesh(models, piece)
	var box: AABB = near_mesh.get_aabb()
	var edge: float = Vector2(box.size.x, box.size.z).length() * 0.5
	var reach: float = NEAR + edge

	near.name = piece.to_pascal_case()
	near_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	far_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	if seen_to > 0.0:
		far_mesh.visibility_range_end = seen_to + edge
		far_mesh.visibility_range_end_margin = GONE_MARGIN

	near.add_child(far_mesh)
	pair_lods(near_mesh, far_mesh, reach)

	if casts_shadow:
		var shade: MeshInstance3D = _far_mesh(models, piece)

		shade.name = "Shade"
		shade.mesh = SingleShadow.joined_mesh_of(shade.mesh)
		shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		shade.visibility_range_end = SHADOW_REACH + reach
		near.add_child(shade)

	return near


## Ao se afastar, troca a reach; ao se aproximar, a reach - 2 * LOD_MARGIN.
## Só o distante decide. Quando ele sai por estar perto, o motor exibe o detalhado, inclusive
## ao viajar direto para dentro da faixa; se sai por estar longe demais, ambos ficam ocultos.
static func pair_lods(near: GeometryInstance3D, far: GeometryInstance3D, reach: float) -> void:
	far.visibility_range_begin = reach - LOD_MARGIN
	far.visibility_range_begin_margin = LOD_MARGIN
	near.visibility_parent = near.get_path_to(far)


static func lamp(at: Vector3, color: Color, energy: float, reach: float) -> OmniLight3D:
	var light: OmniLight3D = OmniLight3D.new()

	light.position = at
	light.light_color = color
	light.light_energy = energy
	light.omni_range = reach
	light.shadow_enabled = false
	light.distance_fade_enabled = true
	light.distance_fade_begin = LAMP_FADE.x
	light.distance_fade_length = LAMP_FADE.y

	return light


static func _far_mesh(models: String, piece: String) -> MeshInstance3D:
	var model: Node = (load(models % (piece + FAR_SUFFIX)) as PackedScene).instantiate()
	var found: MeshInstance3D = MeshInstance3D.new()

	found.name = "Far"
	found.mesh = (model.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
	model.free()

	return found


## O móvel deste nome barra o herói? O que é pano, comida ou pintura, não.
static func is_solid(what: Variant) -> bool:
	return what is String and SOLID.any(func(part: String) -> bool: return part in what)


## A caixa de um móvel: a das malhas dele, no lugar e no giro em que ele está no pai.
static func solid_box(shown: Node3D) -> CollisionShape3D:
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	var bounds: AABB = AABB()

	for mesh: MeshInstance3D in shown.find_children("*", "MeshInstance3D", true, false):
		var at: Transform3D = mesh.transform
		var above: Node3D = mesh.get_parent() as Node3D

		while above != shown:
			at = above.transform * at
			above = above.get_parent() as Node3D

		var found: AABB = at * mesh.get_aabb()

		bounds = bounds.merge(found) if bounds.has_volume() else found

	box.size = bounds.size * shown.scale
	shape.shape = box
	shape.transform = Transform3D(
		shown.basis.orthonormalized(), shown.transform * bounds.get_center()
	)

	return shape
