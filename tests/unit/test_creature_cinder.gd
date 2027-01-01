extends GutTest
## Quem morre no fogo (CreatureCinder): carboniza enquanto cai, fica em brasa no chão e é comido
## pelas bordas, arma junto. Num filme dos salões (01/01) a maga caía limpa, acendia inteira de um
## amarelo só, como papel recortado, e o cajado ficava no chão até sumir de uma vez.


func test_it_turns_to_coal_while_it_falls_and_wears_its_own_skin_until_then() -> void:
	var body: CreatureBody = _body(Creature.Species.BOAR)
	var skin: BaseMaterial3D = CreatureCinder.skin_of(_painted(body)[0], 0)
	var coals: Array[ShaderMaterial]

	body.die(0, func() -> void: pass, true)
	coals = _coals(body)

	assert_gt(coals.size(), 0, "já cai de carvão")
	assert_eq(coals[0].get_shader_parameter(&"skin"), skin.albedo_texture, "com a pele dele")
	assert_eq(coals[0].get_shader_parameter(&"tint"), skin.albedo_color)
	assert_almost_eq(float(coals[0].get_shader_parameter(&"charred")), 0.0, 0.01, "ainda inteira")

	await wait_seconds(CreatureVanish.IN_FIRE_SECONDS)

	for coal in coals:
		assert_eq(coal.get_shader_parameter(&"charred"), 1.0, "carvão antes de a silhueta sair")
		assert_eq(coal.get_shader_parameter(&"gone"), 0.0, "e inteiro no chão")


func test_the_fire_eats_all_of_it_and_nothing_turns_to_glass() -> void:
	var body: CreatureBody = _body(Creature.Species.BOAR)
	var effect: CreatureVanish = body.vanish(func() -> void: pass, true)
	var coals: Array[ShaderMaterial] = _coals(body)

	assert_gt(coals.size(), 0)
	assert_eq(effect.materials().size(), 0, "nenhum material que esmaece")

	await wait_seconds(CreatureVanish.HOLD_SECONDS + CreatureVanish.BURN_SECONDS + 0.1)

	for coal in coals:
		assert_eq(coal.get_shader_parameter(&"charred"), 1.0, "carvão mesmo sem ter caído")
		assert_eq(coal.get_shader_parameter(&"gone"), 1.0, "comido até o fim")


func test_only_who_burnt_burns() -> void:
	var burnt: CreatureBody = _body(Creature.Species.WOLF)
	var neighbour: CreatureBody = _body(Creature.Species.WOLF)

	burnt.die(0, func() -> void: pass, true)

	assert_gt(_coals(burnt).size(), 0)
	assert_eq(_coals(neighbour).size(), 0, "o da mesma espécie fica como estava")


func test_the_black_fire_leaves_another_ember() -> void:
	var body: CreatureBody = _body(Creature.Species.BOAR)
	var common: CreatureBody = _body(Creature.Species.BOAR)

	CreatureVanish.blacken(body, true)
	body.die(0, func() -> void: pass, true)
	common.die(0, func() -> void: pass, true)

	assert_eq(_coals(body)[0].get_shader_parameter(&"ember"), CreatureCinder.BLACK_LOOK[&"ember"])
	assert_null(_coals(common)[0].get_shader_parameter(&"ember"), "a do shader, laranja")


## A arma entra na mão quando o corpo entra na árvore, depois de ele anotar as malhas dele.
func test_what_it_holds_goes_with_it() -> void:
	for role: String in LivingArmorModel.BODY_BY_ROLE:
		for is_burned: bool in [false, true]:
			var armor: CreatureBody = _armor(role)
			var weapons: Array[MeshInstance3D] = _weapons(armor)

			armor.vanish(func() -> void: pass, is_burned)

			assert_gt(weapons.size(), 0, "%s tem arma" % role)
			assert_true(
				weapons.all(_is_going.bind(is_burned)), "%s some com a arma: %s" % [role, is_burned]
			)


## As faíscas saem de onde o corpo caiu, e não de onde ele estava de pé.
func test_the_sparks_rise_from_where_it_lies() -> void:
	var body: CreatureBody = _armor(ArmorTactics.MAGE)
	var skeleton: Skeleton3D = body.find_child("Skeleton3D", true, false)
	var player: AnimationPlayer = body.find_child("AnimationPlayer", true, false)
	var hips: int = skeleton.find_bone("pelvis")
	var sparks: GPUParticles3D
	var lying: Vector3

	player.active = true
	player.play(&"Death")
	player.seek(player.current_animation_length, true)
	skeleton.force_update_all_bone_transforms()
	lying = skeleton.to_global(skeleton.get_bone_global_pose(hips).origin)
	body.vanish(func() -> void: pass, true)
	await wait_seconds(CreatureVanish.HOLD_SECONDS + 0.1)
	sparks = body.find_children("*", "CreatureVanish", true, false)[0].get_child(0)

	assert_gt(Vector2(lying.x, lying.z).length(), 0.3, "caiu longe de onde estava")
	assert_lt(sparks.global_position.distance_to(lying), 0.6, "e as faíscas saem dali")


func _body(species: Creature.Species) -> CreatureBody:
	var body: CreatureBody = CreatureBody.new()

	body.build(species, false)
	add_child_autofree(body)

	return body


func _armor(role: String) -> CreatureBody:
	var body: CreatureBody = CreatureBody.new()

	body.build(Creature.Species.LIVING_ARMOR, false)
	(body._model as LivingArmorModel).role = role
	add_child_autofree(body)

	return body


## As malhas com pele de verdade (a da sombra não tem material).
func _painted(body: CreatureBody) -> Array[MeshInstance3D]:
	var painted: Array[MeshInstance3D] = []

	for mesh: MeshInstance3D in body._model.find_children("*", "MeshInstance3D", true, false):
		if CreatureCinder.is_solid(mesh):
			painted.append(mesh)

	return painted


func _weapons(body: CreatureBody) -> Array[MeshInstance3D]:
	return _painted(body).filter(func(mesh: MeshInstance3D) -> bool: return mesh.skin == null)


func _coals(body: CreatureBody) -> Array[ShaderMaterial]:
	var coals: Array[ShaderMaterial] = []

	for mesh: MeshInstance3D in body._model.find_children("*", "MeshInstance3D", true, false):
		var look: ShaderMaterial = mesh.get_surface_override_material(0) as ShaderMaterial

		if look != null and look.shader == CreatureCinder.SHADER:
			coals.append(look)

	return coals


func _is_going(mesh: MeshInstance3D, is_burned: bool) -> bool:
	var look: Material = mesh.get_surface_override_material(0)

	if is_burned:
		return look is ShaderMaterial and (look as ShaderMaterial).shader == CreatureCinder.SHADER

	return (
		look is BaseMaterial3D
		and (
			(look as BaseMaterial3D).transparency
			== BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
		)
	)
