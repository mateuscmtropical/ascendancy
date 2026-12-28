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

const MAP_KIND: Dictionary[StringName, StringName] = {
	&"albedo_texture": &"color", &"emission_texture": &"color",
	&"normal_texture": &"normal", &"metallic_texture": &"linear",
	&"roughness_texture": &"linear", &"ao_texture": &"linear"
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



## O guerreiro conserva a normal original. Os especialistas usam o relevo que o autor lhes deu.
func test_specialist_keeps_its_authored_material_but_warrior_still_uses_dents() -> void:
	var pixel: Image = Image.create(2, 2, false, Image.FORMAT_RGB8)
	var raised: Texture2D
	pixel.fill(Color(0.5, 0.5, 1.0))
	raised = ImageTexture.create_from_image(pixel)
	for role: String in [ArmorTactics.WARRIOR, "", "unknown"] + ROLES:
		var actor: LivingArmorModel = autofree(LivingArmorModel.new())
		var shell: MeshInstance3D = autofree(MeshInstance3D.new())
		var body: BoxMesh = BoxMesh.new()
		var look: StandardMaterial3D = StandardMaterial3D.new()

		actor.role = role
		look.resource_name = "M_ArmorPlate"
		look.normal_enabled = true
		look.normal_texture = raised
		body.material = look
		shell.mesh = body
		actor._weather(shell)

		var expected: Texture2D = raised if role in ROLES else LivingArmorModel.DENTS
		assert_same(look.normal_texture, expected, "relevo de " + role)
		assert_true(look.normal_enabled)
		assert_true(look.vertex_color_use_as_albedo)
		look.normal_texture = null
		actor._weather(shell)
		assert_same(look.normal_texture, LivingArmorModel.DENTS, "normal comum se ausente: " + role)



## Lê o arquivo de importação sem usar caches alterados pelo _weather de guardas anteriores.
func _fresh_materials(role: String) -> Node3D:
	var scene_path: String = LivingArmorModel.BODY_BY_ROLE[role]
	var packed: PackedScene = ResourceLoader.load(
		scene_path, "PackedScene", ResourceLoader.CACHE_MODE_IGNORE_DEEP
	)

	return autofree(packed.instantiate())


## Inclui os próprios mapas autorais: uniformes iguais, mas não mapas diferentes por engano.
func test_identical_embedded_maps_are_shared_after_import() -> void:
	for role: String in ROLES:
		var shell: MeshInstance3D = LivingArmorModel._shell_of(_fresh_materials(role))
		var resource_by_key: Dictionary[String, Texture2D] = {}
		var textures_seen: Dictionary[int, String] = {}

		for i: int in shell.mesh.get_surface_count():
			var look: StandardMaterial3D = shell.mesh.surface_get_material(i)

			for slot: StringName in MAP_KIND:
				var tex: Texture2D = look.get(slot)

				if not tex is PortableCompressedTexture2D:
					continue

				var identity: int = tex.get_instance_id()

				if not textures_seen.has(identity):
					textures_seen[identity] = _image_key(tex)

				var key: String = "%s:%s" % [MAP_KIND[slot], textures_seen[identity]]
				assert_false(textures_seen[identity].is_empty())

				if resource_by_key.has(key):
					assert_same(tex, resource_by_key[key], role + ":" + str(slot))
				else:
					resource_by_key[key] = tex

		assert_false(resource_by_key.is_empty(), "a nova casca tem seus próprios mapas: " + role)


## Compara valores e bytes das texturas do import com a instância armada que o jogo usa.
func test_actual_role_keeps_authored_pbr_palette_and_normal_map() -> void:
	for role: String in ROLES:
		var source: MeshInstance3D = LivingArmorModel._shell_of(_fresh_materials(role))
		var model: LivingArmorModel = _statue(role)
		var worn: MeshInstance3D = LivingArmorModel._shell_of(model._body)

		for i: int in source.mesh.get_surface_count():
			var original: StandardMaterial3D = source.mesh.surface_get_material(i)
			var active: StandardMaterial3D = worn.get_active_material(i)
			assert_eq(active.resource_name, original.resource_name)
			assert_true(active.vertex_color_use_as_albedo)

			if active.resource_name == LivingArmorModel.VOID_MATERIAL:
				assert_eq(active.albedo_color, Color.BLACK)
				assert_eq(active.shading_mode, BaseMaterial3D.SHADING_MODE_UNSHADED)
				continue

			assert_eq(active.albedo_color, original.albedo_color)
			assert_eq(active.roughness, original.roughness)
			assert_eq(active.metallic, original.metallic)
			assert_eq(active.normal_scale, original.normal_scale)
			assert_eq(active.roughness_texture_channel, original.roughness_texture_channel)
			assert_eq(active.metallic_texture_channel, original.metallic_texture_channel)
			assert_eq(active.ao_texture_channel, original.ao_texture_channel)

			for slot: StringName in MAP_KIND:
				var before: Texture2D = original.get(slot)
				var after: Texture2D = active.get(slot)

				if slot == &"normal_texture" and active.resource_name in LivingArmorModel.METALS:
					assert_true(active.normal_enabled)
					if before == null:
						assert_same(after, LivingArmorModel.DENTS)
						continue

				assert_eq(_image_key(after), _image_key(before), role + ":" + str(slot))


static func _image_key(tex: Texture2D) -> String:
	if tex == null:
		return ""

	var image: Image = tex.get_image()

	if image == null or image.is_empty():
		return ""

	var digest: HashingContext = HashingContext.new()

	digest.start(HashingContext.HASH_SHA256)
	digest.update(image.get_data())

	return "%s:%d:%d:%d:%d" % [
		digest.finish().hex_encode(), image.get_width(), image.get_height(),
		image.get_format(), image.get_mipmap_count()
	]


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
