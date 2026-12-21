extends GutTest
## O set do cavaleiro renegado (tools_src/build_knight_set.py): as cinco peças existem nos dois
## corpos, entram skinadas no esqueleto do herói pelo PlayerOutfit, o elmo esconde o cabelo, a capa
## traz o pano solto e os veios azuis chegam acesos do .glb, com a emissão acima de 1 (o limiar do
## brilho dos ambientes), sem o jogo precisar acender nada.

const PIECES: Array[StringName] = [
	&"elmo_cavaleiro",
	&"peitoral_cavaleiro",
	&"capa_cavaleiro",
	&"manoplas_cavaleiro",
	&"grevas_cavaleiro",
]
const SEXES: Array[String] = ["male", "female"]
const LIT_PIECES: Array[StringName] = [
	&"elmo_cavaleiro",
	&"peitoral_cavaleiro",
	&"manoplas_cavaleiro",
	&"grevas_cavaleiro",
]
const HERO: PackedScene = preload("res://art/characters/adventurer_male.gltf")
const VEINS: String = "M_KnightVeins"
const SWAY_ROOT: String = "sway_0_0"

var _skeleton: Skeleton3D


func before_each() -> void:
	var hero: Node3D = HERO.instantiate()

	add_child_autofree(hero)
	_skeleton = hero.find_children("*", "Skeleton3D", true, false)[0]


func test_every_piece_is_made_for_both_bodies() -> void:
	for index in PIECES.size() * SEXES.size():
		var piece: StringName = PIECES[index % PIECES.size()]
		var sex: String = SEXES[floori(float(index) / PIECES.size())]
		var path: String = PlayerOutfit.WORN_PATH % [piece, sex]

		assert_true(ResourceLoader.exists(path), path)


func test_every_piece_goes_on_the_hero_skeleton() -> void:
	for piece in PIECES:
		var mesh: MeshInstance3D = PlayerOutfit.put_on(piece, _skeleton, "male")

		assert_eq(mesh.get_parent(), _skeleton, piece)
		assert_eq(mesh.get_node(mesh.skeleton), _skeleton, piece)


func test_the_helm_hides_the_hair() -> void:
	assert_true(PlayerOutfit.HIDES_HAIR.has(&"elmo_cavaleiro"))


func test_the_cape_brings_its_loose_cloth() -> void:
	PlayerOutfit.put_on(&"capa_cavaleiro", _skeleton, "male")

	assert_gte(_skeleton.find_bone(SWAY_ROOT), 0)


func test_the_plume_hangs_loose_from_the_head() -> void:
	var helm: MeshInstance3D = PlayerOutfit.put_on(&"elmo_cavaleiro", _skeleton, "male")
	var root: int = _skeleton.find_bone("plume_0_0")

	assert_gte(root, 0)
	assert_eq(_skeleton.get_bone_name(_skeleton.get_bone_parent(root)), &"Head")
	assert_eq(_skeleton.find_children("*", "ApparelSway", false, false).size(), 1)

	helm.queue_free()
	await wait_frames(2)

	assert_eq(_skeleton.find_children("*", "ApparelSway", false, false).size(), 0)


func test_the_veins_come_lit_from_the_model() -> void:
	for piece in LIT_PIECES:
		var mesh: MeshInstance3D = PlayerOutfit.put_on(piece, _skeleton, "male")
		var veins: BaseMaterial3D = _material_named(mesh, VEINS)

		assert_not_null(veins, piece)
		assert_true(veins.emission_enabled, piece)
		assert_gt(veins.emission_energy_multiplier, 1.0, piece)
		assert_gt(veins.emission.b, veins.emission.r, "%s glows blue" % piece)


func _material_named(mesh: MeshInstance3D, material_name: String) -> BaseMaterial3D:
	for surface in mesh.mesh.get_surface_count():
		var material: BaseMaterial3D = mesh.get_active_material(surface) as BaseMaterial3D

		if material != null and material.resource_name == material_name:
			return material

	return null
