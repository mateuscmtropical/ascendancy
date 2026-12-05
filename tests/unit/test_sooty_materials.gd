extends GutTest
## Fuligem dentro do material (SootyMaterials): a camada por cima desenhava cada destroço duas vezes
## (centenas de desenhos a mais por quadro no estouro cheio). A peça com fuligem agora tem um
## desenho só, com a mesma mancha e os mesmos valores do material limpo, e nada perde a fuligem: o
## material sem versão própria segue com a camada por cima.

const TREE: WildsFlora.Kind = WildsFlora.Kind.BROADLEAF_ROUND
const SOOT_INCLUDE: String = "res://art/shaders/soot.gdshaderinc"
## Os shaders que desenham fuligem: todos tiram a mancha da mesma conta.
const SOOT_CODE: PackedStringArray = [
	"res://art/shaders/soot_overlay.gdshader",
	"res://art/shaders/sooty_standard.gdshaderinc",
	"res://art/shaders/foliage_canopy.gdshaderinc",
	"res://art/shaders/breakable_block.gdshaderinc",
]
const THROWN_SORTS: Array[WildsFloraBreaker.Sort] = [
	WildsFloraBreaker.Sort.TREE, WildsFloraBreaker.Sort.STONE
]

var _debris: WildsFloraDebris
var _placed: Transform3D = Transform3D(Basis.IDENTITY, Vector3(4.0, 200.0, -3.0))


func before_each() -> void:
	WildsFloraBreaker.prepare(TREE)
	_debris = add_child_autofree(WildsFloraDebris.new())


func after_each() -> void:
	Destruction.restore_world(get_tree())


func test_a_burnt_piece_thrown_by_the_blast_is_drawn_once() -> void:
	var piece: BreakablePiece = _throw_burning(WildsFloraBreaker.whole(TREE))
	var view: MeshInstance3D = piece.get_child(1)

	assert_null(view.material_overlay, "sem a camada que desenha a malha outra vez")
	assert_gt(view.mesh.get_surface_count(), 1, "casca e folhas")
	assert_eq(_sooty_surfaces(view), view.mesh.get_surface_count())
	assert_eq(
		view.get_instance_shader_parameter(SootyMaterials.SCORCH), WildsFloraDebris.THROWN_SCORCH
	)


func test_the_charred_trunk_left_standing_is_drawn_once() -> void:
	var remnants: WildsRemnants = add_child_autofree(WildsRemnants.new())
	var view: MeshInstance3D

	remnants.add(Vector2i(TREE, 0), WildsFloraBreaker.bark(TREE), _placed, true)
	view = remnants.get_child(0)

	assert_null(view.material_overlay)
	assert_eq(_sooty_surfaces(view), view.mesh.get_surface_count())
	assert_eq(view.get_instance_shader_parameter(SootyMaterials.SCORCH), 1.0)


## Tudo o que o fogo da magia lança ou deixa de pé (árvore, casca, toco, cacos de pedra e pináculo).
func test_every_tree_and_stone_of_the_world_has_soot_in_its_own_materials() -> void:
	for kind: WildsFlora.Kind in WildsChunkContent.MODEL_BY_KIND:
		if WildsFloraBreaker.sort_of(kind) in THROWN_SORTS:
			_assert_all_sooty(WildsFloraBreaker.whole(kind), WildsFlora.Kind.keys()[kind])


func test_a_block_of_the_ruins_has_soot_in_its_own_material() -> void:
	var material: ShaderMaterial = BreakablePiece.make_material(Color.RED, Color.BLUE, Vector3.UP)
	var piece: BreakablePiece = BreakablePiece.make_box(
		Vector3.ONE, Destruction.Substance.WOOD, material
	)
	var view: MeshInstance3D = piece.get_child(1)
	var sooty: ShaderMaterial

	add_child_autofree(piece)
	piece.scorch(0.7)
	sooty = view.get_surface_override_material(0)

	assert_null(view.material_overlay)
	assert_eq(sooty.shader, SootyMaterials.SOOTY_BY_SHADER[SootyMaterials.BLOCK_SHADER])

	for parameter: StringName in SootyMaterials.BLOCK_PARAMETERS:
		assert_eq(
			sooty.get_shader_parameter(parameter),
			material.get_shader_parameter(parameter),
			"%s igual ao do bloco limpo" % parameter
		)


func test_the_sooty_leaves_keep_every_value_of_the_clean_ones() -> void:
	var whole: Mesh = WildsFloraBreaker.whole(TREE)
	var compared: int = 0

	for surface in whole.get_surface_count():
		var clean: ShaderMaterial = whole.surface_get_material(surface) as ShaderMaterial

		if clean != null:
			compared += _assert_same_leaf(clean, SootyMaterials.of(clean))

	assert_gt(compared, 0, "a árvore tem folha")


func test_the_sooty_bark_keeps_every_value_of_the_clean_one() -> void:
	var clean: StandardMaterial3D = WildsFloraBreaker.bark(TREE).surface_get_material(0)
	var sooty: ShaderMaterial = SootyMaterials.of(clean)

	assert_eq(sooty.shader, SootyMaterials.SHADER_BY_CULL[clean.cull_mode], "as mesmas faces")
	assert_eq(sooty.get_shader_parameter(&"albedo_texture"), clean.albedo_texture)
	assert_eq(sooty.get_shader_parameter(&"albedo_color"), clean.albedo_color)
	assert_eq(sooty.get_shader_parameter(&"normal_texture"), clean.normal_texture)
	assert_eq(sooty.get_shader_parameter(&"normal_depth"), clean.normal_scale)
	assert_eq(sooty.get_shader_parameter(&"roughness"), clean.roughness)
	assert_eq(sooty.get_shader_parameter(&"specular"), clean.metallic_specular)
	assert_eq(sooty.get_shader_parameter(&"use_vertex_color"), clean.vertex_color_use_as_albedo)


## O que o shader com fuligem não sabe desenhar igual fica com a camada por cima: nada sai limpo.
func test_a_material_without_a_sooty_version_keeps_the_layer_on_top() -> void:
	var glowing: StandardMaterial3D = StandardMaterial3D.new()
	var view: MeshInstance3D = add_child_autofree(MeshInstance3D.new())

	glowing.emission_enabled = true
	view.mesh = BoxMesh.new()
	view.mesh.material = glowing
	SootyMaterials.blacken(view, 0.6)

	assert_null(SootyMaterials.of(glowing))
	assert_eq(view.material_overlay, SootyMaterials.overlay())
	assert_null(view.get_surface_override_material(0))
	assert_eq(view.get_instance_shader_parameter(SootyMaterials.SCORCH), 0.6)


func test_more_soot_only_changes_the_amount() -> void:
	var piece: BreakablePiece = _throw_burning(WildsFloraBreaker.whole(TREE))
	var view: MeshInstance3D = piece.get_child(1)
	var first: Material = view.get_surface_override_material(0)

	piece.scorch(1.0)

	assert_same(view.get_surface_override_material(0), first)
	assert_eq(view.get_instance_shader_parameter(SootyMaterials.SCORCH), 1.0)


## A peça que some e volta do estoque para uma planta que não queimou sai limpa.
func test_a_piece_from_the_stock_carries_no_soot_into_its_next_life() -> void:
	var piece: BreakablePiece = _throw_burning(WildsFloraBreaker.whole(TREE))
	var view: MeshInstance3D = piece.get_child(1)
	var hit: WildsFloraHit = WildsFloraHit.new(
		Impact.new(_placed.origin, Vector3.RIGHT, 4.0, 900.0), 0.0
	)
	var again: BreakablePiece

	Destruction.fade_out(piece)
	await wait_seconds(BreakablePiece.FADE_SECONDS + 0.2)
	again = _debris.throw(WildsFloraBreaker.whole(TREE), _placed, TREE, hit)

	assert_same(again, piece)
	assert_null(view.material_overlay)
	assert_eq(_sooty_surfaces(view), 0, "os materiais limpos da malha")


## O estouro não monta material nem compila shader: quem prepara a espécie já deixou tudo feito.
func test_preparing_a_species_readies_its_sooty_materials() -> void:
	var falls: WildsTreeFalls = add_child_autofree(WildsTreeFalls.new())
	var kind: WildsFlora.Kind = WildsFlora.Kind.PINE_SLIM
	var warmed: int = 0

	falls.prepare(kind)
	warmed = falls.get_children().filter(_has_soot).size()

	assert_eq(warmed, 2, "a árvore inteira e a casca desenhadas com fuligem")
	_assert_all_ready(WildsFloraBreaker.whole(kind))
	await wait_process_frames(2)
	assert_eq(falls.get_children().filter(_has_soot).size(), 0, "só por um quadro")


func test_the_spell_warms_the_layer_and_the_sooty_block() -> void:
	var effect: Node3D = add_child_autofree(Node3D.new())
	var views: Array[Node]

	SootyMaterials.warm_under(effect)
	views = effect.get_children()

	assert_eq(views[0].material_overlay, SootyMaterials.overlay())
	assert_true(SootyMaterials.is_sooty(views[1].get_surface_override_material(0)))


func test_every_soot_comes_from_the_same_formula() -> void:
	for path in SOOT_CODE:
		var code: String = FileAccess.get_file_as_string(path)

		assert_string_contains(code, SOOT_INCLUDE)
		assert_string_contains(code, "soot_cover(")


## Os dicionários estáticos seguravam para sempre cada material limpo e o gêmeo dele: cada estrutura
## que saía da cena (ou fase recarregada) deixava os materiais e os RIDs vivos.
func test_the_sooty_twin_dies_with_the_clean_material() -> void:
	var clean: ShaderMaterial = BreakablePiece.make_material(Color.RED, Color.BLUE, Vector3.UP)
	var clean_ref: WeakRef = weakref(clean)
	var twin_ref: WeakRef = weakref(SootyMaterials.of(clean))
	var plain: StandardMaterial3D = StandardMaterial3D.new()
	var plain_ref: WeakRef = weakref(plain)

	assert_not_null(twin_ref.get_ref())
	assert_not_null(SootyMaterials.of(plain))
	clean = null
	plain = null

	assert_null(clean_ref.get_ref(), "o material limpo é solto")
	assert_null(twin_ref.get_ref(), "o gêmeo vai com ele")
	assert_null(plain_ref.get_ref())


## O material duplicado não herda o gêmeo do original.
func test_a_duplicated_material_gets_its_own_twin() -> void:
	var clean: ShaderMaterial = BreakablePiece.make_material(Color.RED, Color.BLUE)
	var copy: ShaderMaterial = clean.duplicate()

	copy.set_shader_parameter(&"base_color", Color.GREEN)

	assert_ne(SootyMaterials.of(copy), SootyMaterials.of(clean))
	assert_eq(SootyMaterials.of(copy).get_shader_parameter(&"base_color"), Color.GREEN)


func _throw_burning(mesh: Mesh) -> BreakablePiece:
	var hit: WildsFloraHit = WildsFloraHit.new(
		Impact.new(_placed.origin + Vector3.LEFT, Vector3.RIGHT, 4.0, 900.0), 0.0
	)

	hit.fire_reach = 30.0

	return _debris.throw(mesh, _placed, TREE, hit)


func _sooty_surfaces(view: MeshInstance3D) -> int:
	var count: int = 0

	for surface in view.get_surface_override_material_count():
		if SootyMaterials.is_sooty(view.get_surface_override_material(surface)):
			count += 1

	return count


func _has_soot(node: Node) -> bool:
	return node is MeshInstance3D and _sooty_surfaces(node) > 0


func _assert_all_sooty(mesh: Mesh, title: String) -> void:
	for surface in mesh.get_surface_count():
		var clean: Material = mesh.surface_get_material(surface)

		assert_not_null(SootyMaterials.of(clean), "%s: %s" % [title, clean.resource_name])


func _assert_all_ready(mesh: Mesh) -> void:
	for surface in mesh.get_surface_count():
		assert_true(SootyMaterials.is_ready(mesh.surface_get_material(surface)))


func _assert_same_leaf(clean: ShaderMaterial, sooty: ShaderMaterial) -> int:
	assert_eq(sooty.shader, SootyMaterials.SOOTY_BY_SHADER[clean.shader])

	for parameter: StringName in WildsFoliage.LEAF_PARAMETERS:
		assert_eq(
			sooty.get_shader_parameter(parameter),
			clean.get_shader_parameter(parameter),
			"%s igual ao da folha limpa" % parameter
		)

	return 1
