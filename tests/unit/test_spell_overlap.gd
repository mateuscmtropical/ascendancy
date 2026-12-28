extends GutTest

var _floor: StaticBody3D
var _ball: Node3D


func before_each() -> void:
	_floor = add_child_autofree(StaticBody3D.new())
	var shape: CollisionShape3D = CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	_floor.add_child(shape)
	_floor.set_meta(GroundSurface.META_NAME, GroundSurface.Kind.GRASS)
	_ball = add_child_autofree(Node3D.new())
	_ball.position = Vector3.UP * 1.3
	await wait_physics_frames(2)


func after_each() -> void:
	for piece in get_tree().get_nodes_in_group(ScorchTrail.GROUP):
		piece.free()
	await wait_process_frames(2)


func test_fixed_charge_has_one_projection_with_the_maximum_radius() -> void:
	var burn: FireballChargeBurn = FireballChargeBurn.new(_ball)
	var max_radius: float = FireballChargeBurn.ground_radius_for(1.0)
	var initial: ScorchTrail
	for step in 8:
		var charge: float = (3.0 + step) / 10.0 + 0.00001
		burn.update(minf(charge, 1.0))
		if step == 0:
			initial = get_tree().get_nodes_in_group(ScorchTrail.GROUP)[0]

	var pieces: Array[Node] = get_tree().get_nodes_in_group(ScorchTrail.GROUP)
	print("OVERLAP_FIXED: ", pieces.size())
	assert_eq(pieces.size(), 1, "uma projeção por mancha do chão, não por estágio da carga")
	assert_eq(pieces[-1], initial)
	assert_almost_eq((pieces[-1] as ScorchTrail).size.x, max_radius * 2.0, 0.001)
	assert_almost_eq(initial.emission_energy, ScorchTrail.GLOW_ENERGY, 0.001)


func test_contained_growth_follows_the_ball_without_leaving_a_second_projector() -> void:
	var burn: FireballChargeBurn = FireballChargeBurn.new(_ball)
	burn.update(0.31)
	var initial: ScorchTrail = get_tree().get_nodes_in_group(ScorchTrail.GROUP)[0]
	var old_radius: float = initial.size.x * 0.5
	var old_center: Vector3 = initial.global_position
	_ball.position.x += 0.065
	burn.update(0.42)
	var pieces: Array[Node] = get_tree().get_nodes_in_group(ScorchTrail.GROUP)
	var latest: ScorchTrail = pieces[-1]
	assert_eq(pieces.size(), 1)
	assert_eq(latest, initial)
	assert_almost_eq(latest.global_position.x, _ball.position.x, 0.001)
	assert_gte(latest.size.x * 0.5, old_radius + latest.global_position.distance_to(old_center))
	assert_eq(latest.global_basis.y, Vector3.UP)


func test_moving_to_another_patch_preserves_both_footprints_and_the_existing_trail() -> void:
	var strip: ScorchTrail = ScorchTrail.place(
		self, Vector3.LEFT * 2.0, Vector3.RIGHT * 2.0, Vector3.UP, 1.0
	)
	var burn: FireballChargeBurn = FireballChargeBurn.new(_ball)
	burn.update(0.31)
	var initial: ScorchTrail = get_tree().get_nodes_in_group(ScorchTrail.GROUP)[-1]
	var before: Transform3D = initial.global_transform
	var before_size: Vector3 = initial.size
	_ball.position.x += 8.0
	burn.update(0.42)
	assert_eq(get_tree().get_nodes_in_group(ScorchTrail.GROUP).size(), 3)
	assert_eq(initial.global_transform, before)
	assert_eq(initial.size, before_size)
	assert_true(strip.is_visible_in_tree())


func test_round_and_strip_projectors_share_the_cap_during_the_same_frame() -> void:
	var old: ScorchTrail = ScorchTrail.place(self, Vector3.LEFT, Vector3.RIGHT, Vector3.UP, 1.0)
	for index in ScorchTrail.MAX_PIECES + 4:
		var center: Vector3 = Vector3.RIGHT * (index + 1) * 3.0
		ScorchTrail.place_round(self, center, Vector3.UP, 1.0)
	var pieces: Array[Node] = get_tree().get_nodes_in_group(ScorchTrail.GROUP)
	var visible: Array[Node] = find_children("*", "Decal", true, false).filter(
		func(node: Node) -> bool: return (node as Decal).is_visible_in_tree()
	)
	print("OVERLAP_CAP: ", pieces.size(), " visible ", visible.size())
	assert_eq(pieces.size(), ScorchTrail.MAX_PIECES)
	assert_eq(visible.size(), ScorchTrail.MAX_PIECES, "sem exceder o limite até o seguinte frame")
	assert_false(old.is_visible_in_tree())
	assert_true(old.is_queued_for_deletion())


func test_separate_ground_planes_keep_their_own_normal_and_projection() -> void:
	var first: ScorchTrail = ScorchTrail.place_round(self, Vector3.ZERO, Vector3.UP, 2.0)
	var tilted: Vector3 = Vector3.UP.rotated(Vector3.FORWARD, 0.35)
	assert_false(first.grow_round_if_contained(Vector3.ZERO, tilted, 3.0))
	assert_false(first.grow_round_if_contained(Vector3.UP * 0.15, Vector3.UP, 3.0))
	assert_eq(first.global_transform.origin, Vector3.ZERO)
	assert_eq(first.global_basis.y, Vector3.UP)
	assert_almost_eq(first.size.x, 4.0, 0.001)

	var second: ScorchTrail = ScorchTrail.place_round(self, Vector3.ZERO, tilted, 2.0)
	assert_true(second.grow_round_if_contained(tilted.cross(Vector3.FORWARD) * 0.1, tilted, 3.0))
	assert_almost_eq(second.global_basis.y, tilted, Vector3.ONE * 0.0001)
	assert_almost_eq(second.size.y, ScorchTrail.DEPTH, 0.001)


func test_full_charge_cools_and_expires_once_when_released() -> void:
	var burn: FireballChargeBurn = FireballChargeBurn.new(_ball)
	burn.update(0.31)
	burn.update(0.45)
	burn.update(0.58)
	burn.update(0.75)
	burn.update(0.92)
	burn.update(1.0)
	var pieces: Array[Node] = get_tree().get_nodes_in_group(ScorchTrail.GROUP)
	var patch: ScorchTrail = pieces[-1]
	for update in 10:
		burn.update(1.0)

	assert_eq(get_tree().get_nodes_in_group(ScorchTrail.GROUP), pieces)
	assert_eq(pieces.size(), 1)
	assert_almost_eq(patch.emission_energy, ScorchTrail.GLOW_ENERGY, 0.001)
	var before: Array[Tween] = get_tree().get_processed_tweens()
	burn.release()
	var added: Array[Tween] = []
	for tween in get_tree().get_processed_tweens():
		if not before.has(tween):
			added.append(tween)
	assert_eq(added.size(), 1, "only the surviving projector cools")
	var cooling: Tween = added[-1]
	cooling.pause()
	cooling.custom_step(ScorchTrail.GLOW_SECONDS * 0.5)
	assert_almost_eq(patch.emission_energy, ScorchTrail.GLOW_ENERGY * 0.25, 0.001)
	assert_almost_eq(patch.modulate.a, 1.0, 0.001)
	cooling.custom_step(ScorchTrail.LINGER_SECONDS - ScorchTrail.GLOW_SECONDS * 0.5)
	assert_almost_eq(patch.emission_energy, 0.0, 0.001)
	cooling.custom_step(ScorchTrail.FADE_SECONDS * 0.5)
	assert_almost_eq(patch.modulate.a, 0.5, 0.01)
	cooling.custom_step(ScorchTrail.FADE_SECONDS * 0.5 + 0.001)
	assert_true(patch.is_queued_for_deletion())


func test_a_projector_evicted_during_a_charge_can_be_replaced_safely() -> void:
	var burn: FireballChargeBurn = FireballChargeBurn.new(_ball)
	burn.update(0.31)
	var initial: ScorchTrail = get_tree().get_nodes_in_group(ScorchTrail.GROUP)[0]
	for index in ScorchTrail.MAX_PIECES:
		ScorchTrail.place_round(self, Vector3.RIGHT * (index + 1) * 3.0, Vector3.UP, 1.0)

	assert_true(initial.is_queued_for_deletion())
	await wait_process_frames(2)
	assert_false(is_instance_valid(initial))
	burn.update(0.45)
	assert_eq(get_tree().get_nodes_in_group(ScorchTrail.GROUP).size(), ScorchTrail.MAX_PIECES)
	var revived: ScorchTrail = get_tree().get_nodes_in_group(ScorchTrail.GROUP)[-1]
	assert_almost_eq(revived.global_position, Vector3.ZERO, Vector3.ONE * 0.001)
	burn.release()
	assert_almost_eq(revived.emission_energy, ScorchTrail.GLOW_ENERGY, 0.001)


func test_the_real_hero_does_not_stack_the_burn_under_his_held_ball() -> void:
	var player: PlayerController = _hero()
	# The original two-second charge now belongs to level III.
	var combat: PlayerCombat = player.get_node("PlayerCombat")
	var intelligence: int = FireballLevels.table().intelligence[FireballLevels.CLASSIC - 1]
	combat.attributes.set_level(HeroAttributes.Stat.INTELLIGENCE, intelligence, combat.vitals)
	await wait_physics_frames(30)
	var spell: FireballSpell = (player.get_node("SpellCaster") as SpellCaster).fireball_spell
	var start: Vector3 = player.global_position
	spell.begin_charge()
	await wait_physics_frames(150)

	var pieces: Array[Node] = get_tree().get_nodes_in_group(ScorchTrail.GROUP)
	assert_eq(spell.charge_ratio(), 1.0)
	assert_eq(player.global_position, start, "the real casting gesture leaves the feet planted")
	assert_eq(pieces.size(), 1, "hand motion during charging does not leave nested projectors")
	assert_almost_eq(
		(pieces[-1] as ScorchTrail).size.x, FireballChargeBurn.ground_radius_for(1.0) * 2.0, 0.001
	)
	spell.cancel()
	await wait_process_frames(1)


func test_a_starting_hero_also_leaves_a_single_burn_at_his_limit() -> void:
	var player: PlayerController = _hero()
	await wait_physics_frames(30)
	var spell: FireballSpell = player.get_node("FireballSpell")
	var start: Vector3 = player.global_position
	spell.begin_charge()
	await wait_physics_frames(150)

	var pieces: Array[Node] = get_tree().get_nodes_in_group(ScorchTrail.GROUP)
	assert_eq(spell.level_now(), 1)
	assert_almost_eq(spell.charge_ratio(), 0.4, 0.0001)
	assert_eq(player.global_position, start)
	assert_eq(pieces.size(), 1)
	assert_almost_eq(
		(pieces[-1] as ScorchTrail).size.x, FireballChargeBurn.ground_radius_for(0.4) * 2.0, 0.001
	)
	spell.cancel()
	await wait_process_frames(1)


func _hero() -> PlayerController:
	var scene: PackedScene = load("res://features/player/player.tscn")
	return add_child_autofree(scene.instantiate())
