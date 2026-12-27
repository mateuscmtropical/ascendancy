extends GutTest
## O set do cavaleiro renegado (tools_src/build_knight_set.py): as quatro peças e a capa que vem com
## o peitoral existem nos dois
## corpos, entram skinadas no esqueleto do herói pelo PlayerOutfit, o elmo esconde o cabelo, a capa
## traz o pano solto e o azul das placas é poder que corre, já no .glb importado, sem o jogo
## precisar acender nada.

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


# Correção de 22/12: com as grevas e sem o peitoral, a calça do herói furava as placas da coxa.
func test_the_greaves_alone_replace_his_trousers() -> void:
	assert_true(PlayerOutfit.is_covered("Male_Ranger_Legs", [&"grevas_cavaleiro"]))
	assert_false(PlayerOutfit.is_covered("Male_Ranger_Body", [&"grevas_cavaleiro"]))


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
	await wait_physics_frames(2)

	assert_eq(_skeleton.find_children("*", "ApparelSway", false, false).size(), 0)


func test_the_blue_of_every_plate_is_running_power() -> void:
	for piece in LIT_PIECES:
		var mesh: MeshInstance3D = PlayerOutfit.put_on(piece, _skeleton, "male")
		var surface: int = PowerWisps.surface_of(mesh.mesh)

		assert_gte(surface, 0, piece)
		assert_true(mesh.get_active_material(surface) is ShaderMaterial, piece)


func test_the_wisps_follow_the_bone_of_whoever_wears_the_helm() -> void:
	var helm: MeshInstance3D = PlayerOutfit.put_on(&"elmo_cavaleiro", _skeleton, "male")
	var wisps: PowerWisps = helm.find_children("*", "PowerWisps", false, false)[0]
	var before: Transform3D
	var head: int = _skeleton.find_bone("Head")

	await wait_process_frames(2)
	before = wisps.global_transform
	_skeleton.set_bone_pose_rotation(head, Quaternion(Vector3.UP, 1.0))
	await wait_process_frames(2)

	assert_false(wisps.global_transform.is_equal_approx(before))


func test_the_crest_is_power_and_only_grows_from_the_head() -> void:
	var helm: MeshInstance3D = PlayerOutfit.put_on(&"elmo_cavaleiro", _skeleton, "male")
	var wisps: PowerWisps = helm.find_children("*", "PowerWisps", false, false)[0]
	var crest: Array = range(helm.mesh.get_surface_count()).map(helm.get_active_material).filter(
		func(material: Material) -> bool: return material.resource_name == "M_KnightCrest"
	)

	assert_eq(crest.size(), 1)
	assert_true(crest[0] is ShaderMaterial, "it runs, it is not hair")
	assert_eq(_skeleton.find_bone("plume_3_0"), -1, "no second lock from the nape")

	await wait_process_frames(2)

	for frame in 12:
		_skeleton.position.x += 0.1
		await wait_process_frames(1)

	assert_lt(helm.get_instance_shader_parameter(PowerWisps.DRIFT_PARAMETER).x, -0.05, "it trails")
	wisps.gone = 1.0
	await wait_process_frames(2)
	assert_eq(helm.get_instance_shader_parameter(PowerWisps.GONE_PARAMETER), 1.0)
