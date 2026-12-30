extends GutTest
## What each blow of the sword of black fire opens in who takes it (BlackWound), in every body, and
## the silence of the last one (EclipseHush).

const BOSSES: Array[StringName] = [
	&"floor_boss", &"boss_2", &"boss_3", &"mini_island", &"mini_east", &"mini_south"
]
const OPENED: Array[Shader] = [BlackWound.SKIN, BlackWound.CLEAR_SKIN]

var _source: Node3D


func before_each() -> void:
	_source = Node3D.new()
	add_child_autofree(_source)


func test_every_body_is_opened_by_every_blow_and_gets_its_own_skin_back() -> void:
	for species: Creature.Species in Creature.Species.values():
		var victim: Creature = Creature.new()

		victim.species = species
		_check_opens(victim, Creature.Species.keys()[species])

	for boss in BOSSES:
		_check_opens(Boss.new(boss), boss)


func _check_opens(victim: Creature, called: String) -> void:
	var worn: Array[Material]

	add_child(victim)
	victim.set_physics_process(false)
	worn = _skins(victim)

	for stroke: BlackFireHit.Stroke in BlackFireHit.Stroke.values():
		var wound: BlackWound = BlackWound.open(
			victim, _hit(victim, stroke), EclipseBlows.CHARGED[stroke]
		)
		var kind: BlackWound.Kind = [
			BlackWound.Kind.GASH, BlackWound.Kind.HOLE, BlackWound.Kind.CUT, BlackWound.Kind.CUT
		][stroke]

		assert_eq(wound.kind, kind, "%s %d" % [called, stroke])
		assert_gt(wound._skins.size(), 0, "%s is opened" % called)
		wound._process(0.1)
		assert_gt(
			wound._skins[0].get_shader_parameter(&"wound_open") as float, 0.0, "%s gapes" % called
		)
		wound._process(0.2)
		wound._process(9.0)
		assert_eq(_skins(victim), worn, "%s closed as he was" % called)

	victim.free()


func test_a_gash_does_not_close_the_hole_that_is_open() -> void:
	var victim: Creature = _bandit()
	var hole: BlackWound = BlackWound.open(
		victim, _hit(victim, BlackFireHit.Stroke.THRUST), EclipseBlows.Blow.THRUST
	)

	assert_same(
		BlackWound.open(victim, _hit(victim, BlackFireHit.Stroke.SWING), EclipseBlows.Blow.REAP),
		hole
	)
	assert_ne(
		BlackWound.open(victim, _hit(victim, BlackFireHit.Stroke.SUNDER), EclipseBlows.Blow.SUNDER),
		hole
	)


func test_who_dies_of_the_thrust_falls_with_the_hole_and_it_eats_him() -> void:
	var victim: Creature = _bandit()
	var hit: BlackFireHit = _hit(victim, BlackFireHit.Stroke.THRUST)
	var wound: BlackWound
	var part: MeshInstance3D = victim._body._meshes[0]
	var gone: Array[bool] = []

	hit.energy = 9000.0
	victim.tree_exited.connect(func() -> void: gone.append(true))
	victim.take_world_impact(hit, _source)
	assert_true(victim.vitals.is_dead())
	wound = BlackWound.of(victim)
	assert_not_null(wound)
	assert_eq(wound.kind, BlackWound.Kind.HOLE)
	assert_has(OPENED, (part.get_active_material(0) as ShaderMaterial).shader)
	assert_false(victim._body.is_in_group(TargetLock.GROUP))
	wound._process(0.1)

	var at_first: float = wound._skins[0].get_shader_parameter(&"wound_open")

	await wait_until(func() -> bool: return wound._eaten > 0.6, 4.0)
	assert_gt(wound._skins[0].get_shader_parameter(&"wound_open") as float, at_first + 0.4)
	await wait_until(func() -> bool: return not gone.is_empty(), 4.0)
	assert_eq(gone, [true], "nothing is left of him")


func test_the_silence_takes_every_sound_and_leaves_no_trace() -> void:
	var effects: int = AudioServer.get_bus_effect_count(EclipseHush.BUS)
	var volume: float = AudioServer.get_bus_volume_db(EclipseHush.BUS)
	var hush: EclipseHush = EclipseHush.fall(_source, 0.3)

	watch_signals(hush)
	hush._process(0.1)
	assert_eq(AudioServer.get_bus_effect_count(EclipseHush.BUS), effects + 1)
	assert_eq(hush._gain.volume_db, EclipseHush.NOTHING_DB)
	assert_eq(AudioServer.get_bus_volume_db(EclipseHush.BUS), volume, "the player's volume is his")
	hush.notification(Node.NOTIFICATION_PAUSED)
	assert_eq(hush._gain.volume_db, 0.0, "the menu is heard")
	hush.notification(Node.NOTIFICATION_UNPAUSED)
	assert_eq(hush._gain.volume_db, EclipseHush.NOTHING_DB)
	hush._process(0.3)
	assert_signal_emitted(hush, "broken")
	assert_eq(AudioServer.get_bus_effect_count(EclipseHush.BUS), effects)


func test_the_sound_comes_back_when_who_struck_is_gone() -> void:
	var effects: int = AudioServer.get_bus_effect_count(EclipseHush.BUS)
	var striker: Node = Node.new()

	add_child(striker)
	EclipseHush.fall(striker, 5.0)
	striker.free()
	assert_eq(AudioServer.get_bus_effect_count(EclipseHush.BUS), effects)


func _bandit() -> Creature:
	var victim: Creature = Creature.new()

	victim.species = Creature.Species.BANDIT
	add_child_autofree(victim)
	victim.set_physics_process(false)

	return victim


func _hit(victim: Creature, stroke: BlackFireHit.Stroke) -> BlackFireHit:
	var hit: BlackFireHit = BlackFireHit.new(
		victim.global_position + Vector3(0.0, 0.8, -2.0), Vector3.BACK, 0.45, 40.0, 5.0
	)

	hit.stroke = stroke
	hit.is_spell = true
	hit.half_width = 1.5
	hit.roll = BlackFireHit.ROLL[stroke]

	return hit


func _skins(victim: Creature) -> Array[Material]:
	var worn: Array[Material] = []

	for part: MeshInstance3D in victim._body.find_children("*", "MeshInstance3D", true, false):
		worn.append(part.material_override)

		for surface in part.get_surface_override_material_count():
			worn.append(part.get_surface_override_material(surface))

	return worn
