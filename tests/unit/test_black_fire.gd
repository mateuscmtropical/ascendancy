extends GutTest

const HEALTH: Vitals.Pool = Vitals.Pool.HEALTH

var _source: Node3D
var _victim: Creature


func before_each() -> void:
	_source = Node3D.new()
	add_child_autofree(_source)
	_victim = Creature.new()
	_victim.species = Creature.Species.BANDIT
	add_child_autofree(_victim)
	_victim.set_physics_process(false)


func test_reignition_refreshes_without_stacking_or_resetting_the_tick() -> void:
	var health: float = _victim.vitals.value(HEALTH)
	var burn: BlackBurn = BlackBurn.kindle(_victim, _source, BlackFireHit.Stroke.SWING)

	burn._physics_process(0.4)
	assert_same(burn, BlackBurn.kindle(_victim, _source, BlackFireHit.Stroke.CRESCENT))
	burn._physics_process(0.11)
	assert_lt(_victim.vitals.value(HEALTH), health)
	assert_eq(_victim.global_position, Vector3.ZERO, "ticks do not shove")
	assert_true(_victim._was_burned)
	assert_same(_victim._last_striker, _source)

	for tick in BlackBurn.PULSES - 1:
		burn._physics_process(BlackBurn.PERIOD)

	assert_true(burn.is_queued_for_deletion())


func test_both_fatal_cuts_separate_the_actual_skin_in_the_blade_plane() -> void:
	_check_cut(BlackFireHit.Stroke.CRESCENT, 0.0)
	_check_cut(BlackFireHit.Stroke.SUNDER, PI * 0.5)


func _check_cut(stroke: BlackFireHit.Stroke, roll: float) -> void:
	var victim: Creature = Creature.new()
	var hit: BlackFireHit = _cut(stroke, roll)
	var mesh: MeshInstance3D
	var look: ShaderMaterial

	victim.species = Creature.Species.BANDIT
	add_child_autofree(victim)
	mesh = victim._body._meshes[0]
	hit.energy = 9000
	victim.take_world_impact(hit, _source)
	assert_true(victim.vitals.is_dead())
	assert_false(victim._body.is_in_group(TargetLock.GROUP))
	look = mesh.get_active_material(0) as ShaderMaterial
	assert_not_null(look)

	if look != null:
		var plane: Vector4 = mesh.get_instance_shader_parameter(&"cut")
		assert_almost_eq(
			Vector3(plane.x, plane.y, plane.z), hit.blade_plane().normal, Vector3.ONE * 0.001
		)
		assert_eq(look.shader, EmberSplit.SHADER)
		assert_not_null(look.next_pass)


func test_a_burn_kill_does_not_inherit_a_previous_cut() -> void:
	var hit: BlackFireHit = _cut(BlackFireHit.Stroke.SUNDER, PI * 0.5)
	var mesh: MeshInstance3D = _victim._body._meshes[0]
	var original: BaseMaterial3D = mesh.get_active_material(0) as BaseMaterial3D
	var coal: ShaderMaterial
	var burn: BlackBurn

	_victim.take_world_impact(hit, _source)
	assert_false(_victim.vitals.is_dead())
	_victim.vitals.take_damage(_victim.vitals.value(HEALTH) - 1.0)
	burn = BlackBurn.kindle(_victim, _source, hit.stroke)
	burn._physics_process(BlackBurn.PERIOD)
	assert_true(_victim.vitals.is_dead())
	# He burns whole, in his own skin turned to coal (CreatureCinder), not in the two halves.
	coal = mesh.get_active_material(0) as ShaderMaterial
	assert_eq(coal.shader, CreatureCinder.SHADER)
	assert_same(coal.get_shader_parameter(&"skin"), original.albedo_texture)
	assert_true(_victim._was_burned)


func _cut(stroke: BlackFireHit.Stroke, roll: float) -> BlackFireHit:
	var hit: BlackFireHit = BlackFireHit.new(Vector3(0, 0.8, -2), Vector3.BACK, 0.45, 40.0, 5.0)

	hit.stroke = stroke
	hit.is_spell = true
	hit.half_width = 1.5
	hit.roll = roll

	return hit


func test_arms_meet_open_and_cut_in_the_direction_of_each_stroke() -> void:
	var body: Node3D = autofree(preload("res://art/characters/adventurer_male.gltf").instantiate())
	EclipseBlows.prepare(body.get_node(CharacterModel.SKELETON_PATH))
	var pose: EclipsePose = autofree(EclipsePose.new())

	pose.age = 0.43
	pose.pose()
	assert_lt(pose.free_hand.distance_to(pose.grip), 0.09)
	assert_gt(pose.grip.z, 0.47)
	assert_between(pose.grip.y, -0.3, -0.13)
	pose.age = EclipsePose.MET + EclipsePose.GATHER * 0.9
	pose.pose()
	assert_lt(pose.free_hand.distance_to(pose.grip), 0.09, "still together, the fire gathers")
	pose.age = 1.11 + EclipsePose.GATHER
	pose.pose()
	assert_gt(pose.free_hand.distance_to(pose.grip), 1.31)
	assert_gt(pose.axis.dot(Vector3.RIGHT), 0.99)

	pose.age = EclipsePose.DRAW_TIME
	_strike(pose, EclipseBlows.Blow.THRUST, 0.0)
	assert_gt(pose.grip.z, 0.7)
	assert_gt(pose.axis.z, 0.98)
	_strike(pose, EclipseBlows.Blow.CRESCENT, -0.04)
	assert_almost_eq(pose.axis.y, 0.0, 0.001)
	_strike(pose, EclipseBlows.Blow.COIL_SUNDER, 0.3)
	assert_gt(pose.grip.y, 0.48)
	assert_gt(pose.axis.y, 0.99)
	_strike(pose, EclipseBlows.Blow.SUNDER, 0.05)
	assert_lt(pose.grip.y, -0.4)
	assert_lt(pose.axis.y, -0.89)


func _strike(pose: EclipsePose, blow: EclipseBlows.Blow, at: float) -> void:
	pose.strike_up(blow, 0.35)
	pose.clock = at
	pose.pose()


func test_side_cut_reaches_both_flanks_but_raising_the_plane_spares_them() -> void:
	var spell: QuickSpell = QuickSpell.new()
	var side: Creature = Creature.new()
	var health: float
	var vertical: BlackFireHit
	var lateral: BlackFireHit

	spell.numbers = load("res://features/magic/eclipse.tres")
	_source.add_child(spell)
	side.species = Creature.Species.BANDIT
	side.position = Vector3(3.2, 0.0, 6.0)
	add_child_autofree(side)
	health = side.vitals.value(HEALTH)
	spell.level = 4
	vertical = BlackFireHit.launch(spell, BlackFireHit.Stroke.SUNDER, Vector3.BACK)
	assert_eq(side.vitals.value(HEALTH), health)
	assert_almost_eq(vertical.side_axis().y, 1.0, 0.001)
	assert_true(_victim.vitals.is_dead())
	assert_eq(spell.find_children("*", "CanvasLayer", true, false).size(), 1)

	spell.level = 3
	lateral = BlackFireHit.launch(spell, BlackFireHit.Stroke.CRESCENT, Vector3.BACK)
	assert_almost_eq(lateral.side_axis().y, 0.0, 0.001)
	assert_lt(side.vitals.value(HEALTH), health)
	await wait_seconds(1.5)
	assert_eq(spell.find_children("*", "CanvasLayer", true, false).size(), 0)


func test_who_dies_of_the_black_fire_burns_violet_and_the_mark_comes_off_with_another_blow(
) -> void:
	var blade: BlackFireHit = _cut(BlackFireHit.Stroke.SWING, 0.0)
	var fist: Impact = Impact.new(Vector3(0, 0.8, -1), Vector3.BACK, 0.5, 5.0)

	_victim._blows.wound(_victim, 1.0, blade, _source, false)
	assert_true(_victim._body.has_meta(CreatureVanish.BLACK_FIRE))
	_victim._blows.wound(_victim, 1.0, fist, _source, false)
	assert_false(_victim._body.has_meta(CreatureVanish.BLACK_FIRE))
	_victim._blows.burn(_victim, _source, 1.0)
	assert_true(_victim._body.has_meta(CreatureVanish.BLACK_FIRE))
	assert_same(CreatureVanish._in_black().shader, CreatureVanish.IN_FIRE_SHADER)
	assert_ne(CreatureVanish._in_black(), CreatureVanish._in_fire())


func test_the_fire_opens_over_who_carries_it() -> void:
	var fire: BlackFire = BlackFire.new()

	add_child_autofree(fire)
	fire.clear_of(Vector3(1.0, 2.0, 3.0), 0.9)

	for part: GPUParticles3D in fire._parts:
		assert_eq(part.get_instance_shader_parameter(&"body"), Vector4(1.0, 2.0, 3.0, 0.9))
		assert_false(part.local_coords, "a swing leaves its fire behind")


func test_the_last_blow_throws_him_down_and_he_gets_up_again() -> void:
	var player: AnimationPlayer = _victim._body._animation_player
	var length: float = player.get_animation(_victim._body.death_clips()[0]).length

	HeavyFall.take(_victim, Vector3.BACK, false)
	assert_false(CreatureFlinch.is_down(player))
	assert_gte(_victim._stun, HeavyFall.OPEN_SECONDS)

	HeavyFall.take(_victim, Vector3.BACK, true)
	assert_true(CreatureFlinch.is_down(player))
	_victim._stun = 0.0
	await wait_process_frames(2)
	assert_gt(_victim._stun, 0.0, "a lighter stagger does not send him walking on his back")
	await wait_seconds(
		length / HeavyFall.DOWN_SPEED + HeavyFall.LIES + length / HeavyFall.UP_SPEED + 0.5
	)
	assert_false(CreatureFlinch.is_down(player))
	assert_false(_victim.vitals.is_dead())


func test_a_heavy_blow_doubles_him_over_and_he_comes_back() -> void:
	var skeleton: Skeleton3D = _victim._body._head_skeleton
	var heads: Array[float] = [0.0, 0.0]
	var watch: Callable = func(index: int) -> void:
		heads[index] = skeleton.get_bone_global_pose(skeleton.find_bone(&"Head")).origin.y

	skeleton.skeleton_updated.connect(watch.bind(0))
	await wait_process_frames(3)
	skeleton.skeleton_updated.disconnect(watch.bind(0))
	HeavyFall.take(_victim, Vector3.BACK, false)
	skeleton.skeleton_updated.connect(watch.bind(1))
	await wait_process_frames(3)
	assert_lt(heads[1], heads[0] * 0.8, "bent, and not only tilted")
	await wait_seconds(HeavyBuckle.STAYS + HeavyBuckle.BACK + 0.9)
	assert_almost_eq(heads[1], heads[0], heads[0] * 0.08)
	assert_false(HeavyBuckle.of(_victim).active)
