extends GutTest
## O que os chefes vestem: cada peça presa ao osso do nome dela, no lugar em que foi feita, e o
## goblin sem a cimitarra dele.

const GOBLIN: PackedScene = preload("res://art/creatures/goblin/goblin.glb")
const DRESSED: Array[StringName] = [
	&"floor_boss", &"boss_3", &"mini_north", &"mini_southwest", &"mini_south"
]


func test_every_piece_hangs_on_its_bone(id: StringName = use_parameters(DRESSED)) -> void:
	var pieces: Array[Node] = _pieces_of(_boss(id))

	assert_gt(pieces.size(), 3, id)

	for piece: Node in pieces:
		if piece.name == &"chest__cape":
			assert_true(piece.get_parent() is Skeleton3D)
			assert_eq(piece.get_node(piece.skeleton), piece.get_parent())
			assert_eq(piece.skin.get_bind_count(), 7)
			continue

		var attachment: BoneAttachment3D = piece.get_parent()

		assert_eq(attachment.bone_name, BossTrappings.bone_of(piece))
		assert_gt(attachment.bone_idx, -1, piece.name)


func test_the_alpha_does_not_teach_her_clips_to_the_pack() -> void:
	var alpha: BossBody = _body_of(&"mini_north")
	var wolf: Node3D = preload("res://art/creatures/wolf/wolf.glb").instantiate()
	var player: AnimationPlayer = wolf.find_child("AnimationPlayer", true, false)

	add_child_autofree(wolf)
	assert_true(alpha._animation_player.has_animation(&"twin_bite"))
	assert_false(player.has_animation(&"twin_bite"))
	assert_true(player.has_animation(&"Run"))


## Com o corpo em repouso a coroa fica em volta do alto da cabeça.
func test_the_crown_sits_on_the_head() -> void:
	var model: Node3D = GOBLIN.instantiate()
	var skeleton: Skeleton3D = model.find_children("*", "Skeleton3D", true, false)[0]
	var head: Vector3
	var crown: AABB

	add_child_autofree(model)
	skeleton.reset_bone_poses()
	BossTrappings.dress(model, load("res://art/bosses/trappings_goblin_king.glb"))
	await wait_process_frames(2)

	for piece: MeshInstance3D in model.find_children("head__crown", "MeshInstance3D", true, false):
		crown = piece.global_transform * piece.get_aabb()

	head = (
		skeleton.global_transform * skeleton.get_bone_global_rest(skeleton.find_bone("head")).origin
	)

	assert_almost_eq(crown.get_center(), head + Vector3(0.0, 0.2, 0.04), Vector3.ONE * 0.08)


func test_the_goblin_lays_down_its_blade_and_the_foreman_his_shield() -> void:
	var king: float = _corners(_boss(&"floor_boss"))
	var foreman: float = _corners(_boss(&"mini_south"))
	var whole: Mesh = _skin_of(GOBLIN.instantiate()).mesh
	var common: float = whole.surface_get_array_index_len(0)

	assert_between(king / common, 0.8, 0.99)
	assert_lt(foreman, king)


## O escudo encosta no queixo: tirado por distância, levava a boca junto.
func test_laying_down_the_shield_leaves_the_face_whole() -> void:
	var model: Node3D = autofree(GOBLIN.instantiate())
	var before: int = _face_corners(model)

	BossTrappings.disarm(model, true)
	assert_gt(before, 3000)
	assert_eq(_face_corners(model), before)


func _face_corners(model: Node3D) -> int:
	var skin: MeshInstance3D = _skin_of(model)
	var arrays: Array = skin.mesh.surface_get_arrays(0)
	var count: int = 0

	for vertex: int in arrays[Mesh.ARRAY_INDEX]:
		count += int(
			BossTrappings.main_bone(skin.skin, arrays, vertex) in [&"head", &"jaw", &"neck"]
		)

	return count


func test_the_second_phase_lights_the_stones() -> void:
	var boss: Boss = _boss(&"floor_boss")
	var before: float = _glow(boss)

	boss._boss_body().kindle()

	assert_gt(before, 0.0)
	assert_gt(_glow(boss), before * 2.0)


func _boss(id: StringName) -> Boss:
	return add_child_autofree(Boss.new(id))


func _pieces_of(boss: Boss) -> Array[Node]:
	return boss.find_children("*__*", "MeshInstance3D", true, false)


func _corners(boss: Boss) -> float:
	return _skin_of(boss).mesh.surface_get_array_index_len(0)


func _skin_of(root: Node) -> MeshInstance3D:
	autoqfree(root)

	return root.find_child("Goblin", true, false)


func _glow(boss: Boss) -> float:
	var most: float = 0.0

	for piece: MeshInstance3D in _pieces_of(boss):
		most = maxf(most, _brightest(piece))

	return most


func _brightest(piece: MeshInstance3D) -> float:
	var glows: Array = range(piece.mesh.get_surface_count()).map(
		func(surface: int) -> float:
			var material: StandardMaterial3D = piece.get_active_material(surface)

			return material.emission_energy_multiplier if material.emission_enabled else 0.0
	)

	return glows.max()


# O clipe parte adiantado do que a tela leva para mostrá-lo (BossBody._behind).
func test_the_guardian_is_stone_with_a_lance_and_swings_the_hero_clips() -> void:
	var body: BossBody = _body_of(&"mini_island")
	var player: AnimationPlayer = body._animation_player
	var trident: Node = body.find_child("weapon__trident", true, false)

	assert_eq(trident.get_parent().name, &"blade_tip", "the trident on the weapon's tip")
	assert_string_contains(str(trident.get_path()), "/lanca", "and the weapon is the lance")
	assert_null(body.find_child("broquel", true, false))
	assert_true(player.has_animation(&"spear_rush"))
	body.perform(&"spear_rush", 0.75, 0.3)
	assert_eq(player.current_animation, "spear_rush")
	assert_almost_eq(player.current_animation_position, 0.3 + body._behind(), 0.001)
	assert_almost_eq(player.get_playing_speed(), 1.0, 0.01)
	body.perform(&"stone_sweep", 0.95)
	player.advance(0.95)
	body.warn_again(&"stone_sweep", 0.9, 1)
	assert_eq(player.current_animation, "stone_sweep")
	assert_almost_eq(player.current_animation_position, 0.95 + body._behind(), 0.001)


func test_the_captain_wears_the_long_coat_and_cuts_twice() -> void:
	var body: BossBody = _body_of(&"mini_east")
	var player: AnimationPlayer = body._animation_player

	assert_true(body.find_children("*", "MeshInstance3D", true, false).any(_is_coat))
	body.perform(&"quick_cuts", 0.7)
	player.advance(0.7)
	body.warn_again(&"quick_cuts", 0.45, 1)
	assert_eq(player.current_animation, "quick_cuts")
	assert_almost_eq(player.current_animation_position, 0.7 + body._behind(), 0.001)
	assert_gt(player.current_animation_length, 2.1, "a recuperação vem depois do terceiro")


func _body_of(id: StringName) -> BossBody:
	var boss: Boss = Boss.new(id)

	add_child_autofree(boss)
	boss.set_physics_process(false)

	return boss._boss_body()


func _is_coat(mesh: MeshInstance3D) -> bool:
	return mesh.mesh != null and mesh.mesh.resource_name.contains("sobretudo")
