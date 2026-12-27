extends GutTest
## Contrato das três cascas: o modelo do guerreiro continua o da cena; apenas o visual muda.

const SCENE: PackedScene = preload("res://features/mobs/living_armor_model.tscn")
const WARRIOR_BODY: String = "res://art/creatures/living_armor/living_armor_body.glb"
const ROLES: Array[String] = [ArmorTactics.ASSASSIN, ArmorTactics.ARCHER, ArmorTactics.MAGE]
const WEAPON: Dictionary[String, String] = {
	ArmorTactics.ASSASSIN: "adaga",
	ArmorTactics.ARCHER: "besta",
	ArmorTactics.MAGE: "cajado",
}


func test_warrior_untyped_and_unknown_roles_keep_the_original_scene_instance() -> void:
	for role: String in [ArmorTactics.WARRIOR, "", "unknown"]:
		var model: LivingArmorModel = autofree(SCENE.instantiate())
		var original: Node3D = model.get_node("Body")
		var original_mesh: Mesh = LivingArmorModel._shell_of(original).mesh

		model.is_statue = true
		model.role = role
		add_child(model)

		assert_same(model._body, original, "sem troca: " + role)
		assert_same(LivingArmorModel._shell_of(model._body).mesh, original_mesh, role)
		assert_eq(model._body.scene_file_path, WARRIOR_BODY)
		assert_eq(model.main_weapon, "espada_longa")
		assert_eq(model.off_weapon, "broquel")


func test_each_specialist_uses_its_own_body_with_the_same_slot_rig_and_weapon() -> void:
	var warrior: LivingArmorModel = _statue(ArmorTactics.WARRIOR)
	var seen: Dictionary[String, bool] = {}

	for role: String in ROLES:
		var model: LivingArmorModel = autofree(SCENE.instantiate())
		var original_body: Node3D = model.get_node("Body")
		var found: Array[Node] = original_body.find_children("*", "MeshInstance3D", true, false)
		var original_mesh: MeshInstance3D = found[0]
		var original_skin: Skin = original_mesh.skin
		# A mesma ordem de CreatureBody._build_model: caches e sombra antes do _ready visual.
		SingleShadow.cast_from(model)
		var caster_path: String = str(original_mesh.name) + SingleShadow.SHADOW_NAME_SUFFIX
		var caster: MeshInstance3D = original_mesh.get_parent().get_node(NodePath(caster_path))
		model.is_statue = true
		model.role = role
		add_child(model)
		var expected_path: String = "res://art/creatures/living_armor/living_armor_%s.glb" % role
		var attach_paths: Array[String] = []

		for hand: BoneAttachment3D in model._body.find_children("*", "BoneAttachment3D", true, false):
			for held: Node in hand.get_children():
				attach_paths.append(held.scene_file_path.get_file())

		assert_same(model._body, original_body, "não invalida o visual que CreatureBody guardou")
		assert_true(original_mesh.mesh.resource_path.begins_with(expected_path + "::"), role)
		assert_false(seen.has(original_mesh.mesh.resource_path))
		seen[original_mesh.mesh.resource_path] = true
		assert_same(original_mesh.skin, original_skin)
		assert_same(caster.skin, original_skin)
		assert_same(caster.mesh, SingleShadow.joined_mesh_of(original_mesh.mesh))
		assert_eq(caster.mesh.get_surface_count(), 1)
		assert_eq(model._body.get_index(), warrior._body.get_index())
		assert_eq(model._body.transform, warrior._body.transform)
		assert_same(model._animation_player.get_node(model._animation_player.root_node), model._body)
		assert_eq(_rig(model), _rig(warrior), "mesmos nomes, pais e repousos: " + role)
		assert_eq(attach_paths, [WEAPON[role] + ".glb"], "arma original na mão: " + role)
		assert_eq(model._eyes.resource_name, "M_ArmorEyes")
		assert_eq(model._eyes.emission_energy_multiplier, 0.0)
		assert_false(model._animation_player.active)
		assert_false(model.is_awake())
		assert_true(model._animation_player.has_animation("Idle"))


func test_eye_material_is_not_shared_between_instances_of_the_same_design() -> void:
	for role: String in ROLES:
		var first: LivingArmorModel = _statue(role)
		var other: LivingArmorModel = _statue(role)

		assert_same(
			LivingArmorModel._shell_of(first._body).mesh, LivingArmorModel._shell_of(other._body).mesh
		)
		assert_ne(first._eyes, other._eyes, role)
		first._eyes.emission_energy_multiplier = 3.0
		assert_eq(other._eyes.emission_energy_multiplier, 0.0)


func _rig(model: LivingArmorModel) -> Array:
	var skeleton: Skeleton3D = model._body.get_node(CharacterModel.SKELETON_PATH)
	var result: Array = []

	for bone: int in skeleton.get_bone_count():
		result.append([
			skeleton.get_bone_name(bone), skeleton.get_bone_parent(bone), skeleton.get_bone_rest(bone)
		])

	return result


func _statue(role: String) -> LivingArmorModel:
	var model: LivingArmorModel = autofree(SCENE.instantiate())

	model.is_statue = true
	model.role = role
	add_child(model)

	return model
