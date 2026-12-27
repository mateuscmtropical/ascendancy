extends GutTest
## Monta os postos verdadeiros da masmorra e deixa o Creature construir e guardar corpo e sombra.

const ROLES: Array[String] = [
	ArmorTactics.WARRIOR, ArmorTactics.ASSASSIN, ArmorTactics.ARCHER, ArmorTactics.MAGE
]


func test_the_keep_spawns_all_four_shells_without_stale_head_draw_or_shadow_nodes() -> void:
	var place: WildsPlace = WildsPlace.new()
	var keep: KeepDungeon
	var prey: Node3D = autofree(Node3D.new())
	var rings: CreatureRings = autofree(CreatureRings.new())
	var shared_by_role: Dictionary[String, Array] = {}
	var eye_ids: Dictionary[int, bool] = {}
	var per_role: Dictionary[String, int] = {}

	place.kind = WildsPlace.Kind.DUNGEON
	place.boss_id = &"boss_2"
	keep = autofree(Dungeon.make(place, ArmorKeepPlan)) as KeepDungeon
	# KeepDungeon não usa o StaticBody3D genérico da superclasse (já é assim na main).
	# A fixture tem de limpar também esse nó que nunca foi adicionado à árvore.
	if keep._body.get_parent() == null:
		autofree(keep._body)
	add_child(keep)
	add_child(prey)
	prey.position = Vector3(0.0, 0.0, 5000.0)

	rings.prey = prey
	add_child(rings)
	rings.set_process(false)
	for pen: CreaturePen in keep.guard_pens():
		var site: CreatureRings.Site = rings._site_of_pen(pen)
		site.height = pen.floor_height
		site.unborn = pen.spots.size()
		while site.unborn > 0:
			# Usa a mesma via por guarda do jogo sem aguardar o passe de distância por quadro.
			rings._hatch_one(site)
			var creature: Creature = site.members.back()
			var role: String = pen.roles[site.unborn]
			var worn: LivingArmorModel = creature._body._model as LivingArmorModel
			var shell: MeshInstance3D = worn._shell_of(worn._body)
			var shadow_path: NodePath = NodePath(str(shell.name) + SingleShadow.SHADOW_NAME_SUFFIX)
			var caster: MeshInstance3D = shell.get_parent().get_node(shadow_path)

			if not shared_by_role.has(role):
				_check_one(creature, role, worn, shell, caster)
				shared_by_role[role] = [shell.mesh, caster.mesh]
			else:
				assert_same(shell.mesh, shared_by_role[role][0], role)
				assert_same(caster.mesh, shared_by_role[role][1], role)

			var eye_id: int = worn._eyes.get_instance_id()
			assert_false(eye_ids.has(eye_id), "olhos independentes por guarda: " + role)
			eye_ids[eye_id] = true
			per_role[role] = per_role.get(role, 0) + 1

	for role: String in ROLES:
		assert_true(shared_by_role.has(role), "posto presente na masmorra: " + role)
	assert_eq(shared_by_role.size(), ROLES.size())
	gut.p("Guardas reais com malhas compartilhadas por classe: %s" % str(per_role))


func _check_one(
	creature: Creature, role: String, worn: LivingArmorModel,
	shell: MeshInstance3D, caster: MeshInstance3D
) -> void:
	var basename: String = "body" if role == ArmorTactics.WARRIOR else role
	var scene_path: String = "res://art/creatures/living_armor/living_armor_%s.glb" % basename
	var skeleton: Skeleton3D = worn._body.get_node(CharacterModel.SKELETON_PATH)

	assert_eq(worn.role, role)
	assert_true(shell.mesh.resource_path.begins_with(scene_path + "::"), role)
	assert_true(is_instance_valid(creature._body._head_skeleton))
	assert_same(creature._body._head_skeleton, skeleton)
	assert_true(creature._body._meshes.has(shell), "mesmo nó de clarão e marca: " + role)
	assert_same(creature._body._animation_player, worn._animation_player)
	assert_same(caster.mesh, SingleShadow.joined_mesh_of(shell.mesh))
	assert_eq(caster.mesh.get_surface_count(), 1, "uma malha de sombra por corpo")
	assert_same(caster.skin, shell.skin)
	creature._body._show_flash(true)
	assert_same(shell.material_overlay, creature._body._flash_look, role)
	creature._body._show_flash(false)
	assert_null(shell.material_overlay, role)
