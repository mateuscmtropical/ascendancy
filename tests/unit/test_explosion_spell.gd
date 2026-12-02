extends GutTest

var _stage: Node3D


func before_each() -> void:
	_stage = Node3D.new()
	add_child_autofree(_stage)


func test_longer_charge_means_more_energy_up_to_the_cap() -> void:
	var tap: float = ExplosionSpell.energy_for(0.0)
	var half: float = ExplosionSpell.energy_for(ExplosionSpell.FULL_CHARGE_SECONDS / 2.0)
	var full: float = ExplosionSpell.energy_for(ExplosionSpell.FULL_CHARGE_SECONDS)

	assert_eq(tap, ExplosionSpell.MIN_ENERGY)
	assert_between(half, tap, full)
	assert_eq(full, ExplosionSpell.MAX_ENERGY)
	assert_eq(ExplosionSpell.energy_for(10.0), full, "holding longer adds nothing")


func test_stronger_spell_reaches_farther() -> void:
	var weak: float = ExplosionSpell.radius_for(ExplosionSpell.MIN_ENERGY)
	var strong: float = ExplosionSpell.radius_for(ExplosionSpell.MAX_ENERGY)

	assert_gt(strong, weak * 1.5)


func test_only_a_near_full_charge_plays_the_giant_boom() -> void:
	var full: float = ExplosionSpell.energy_for(ExplosionSpell.FULL_CHARGE_SECONDS)
	var half: float = ExplosionSpell.energy_for(ExplosionSpell.FULL_CHARGE_SECONDS * 0.5)

	assert_eq(ExplosionSpell.boom_sound_for(full), ExplosionSpell.MAX_BOOM_SOUND)
	assert_eq(ExplosionSpell.boom_sound_for(half), ExplosionSpell.BOOM_SOUND)


func test_a_full_blast_lands_beyond_every_reach_of_its_own_damage() -> void:
	var fireball: float = ExplosionEffect.blast_radius_of(ExplosionSpell.MAX_ENERGY)
	var reaches: PackedFloat64Array = [
		ExplosionSpell.radius_for(ExplosionSpell.MAX_ENERGY),
		fireball * ExplosionSpell.FIRE_SHARE,
		fireball * ExplosionSpell.CRATER_SHARE * BlastGround.RIM_REACH,
		fireball * ExplosionSpell.SOOT_SHARE,
	]

	for reach in reaches:
		assert_gt(
			ExplosionSpell.FULL_CAST_DISTANCE,
			reach + ExplosionSpell.CASTER_SAFE_RADIUS,
			"the caster stands outside the blast"
		)


## Em qualquer carga o alvo mais perto fica além do estrago, do fogo, das pedras e da bola de fogo
## daquela carga: trazer o alvo para perto não pode pôr quem conjura dentro da explosão.
func test_every_charge_lands_beyond_its_own_damage_and_fireball() -> void:
	for step in 11:
		var ratio: float = step / 10.0
		var energy: float = ExplosionSpell.energy_for(ratio * ExplosionSpell.FULL_CHARGE_SECONDS)
		var fireball: float = ExplosionEffect.blast_radius_of(energy)
		var visual: float = MushroomCloud.fireball_radius_for(ExplosionEffect.strength_of(energy))
		var damage: float = maxf(
			ExplosionSpell.radius_for(energy), fireball * ExplosionSpell.FIRE_SHARE
		)
		var nearest: float = ExplosionSpell.nearest_for(ratio)

		assert_gt(nearest, damage + ExplosionSpell.CASTER_SAFE_RADIUS, "no damage at %.1f" % ratio)
		assert_gt(nearest, visual * 1.3, "the fireball stays ahead at %.1f" % ratio)
		assert_gt(nearest, BlastDebris.farthest_landing(visual), "no rocks at %.1f" % ratio)


## A câmera de trás do ombro olha a ~-8°: olhando reto, a carga cheia cai na distância cheia (perto,
## a bola de fogo enche a tela), não longe no horizonte.
func test_the_level_shoulder_view_lands_the_full_charge_up_close() -> void:
	var shoulder_pitch: float = deg_to_rad(-8.0)
	var full: float = ExplosionSpell.nearest_for(1.0)

	assert_eq(ExplosionSpell.distance_for_pitch(shoulder_pitch, full), full)
	assert_between(full, 180.0, 200.0)
	assert_between(ExplosionSpell.CAST_DISTANCE, 25.0, 30.0)


func test_looking_down_aims_near_and_looking_up_aims_far() -> void:
	var down: float = ExplosionSpell.distance_for_pitch(-1.0)
	var level: float = ExplosionSpell.distance_for_pitch(0.0)
	var up: float = ExplosionSpell.distance_for_pitch(1.0)

	assert_eq(down, ExplosionSpell.CAST_DISTANCE, "the nearest is still out of the blast")
	assert_gt(level, down)
	assert_gt(up, level)
	assert_eq(up, ExplosionSpell.MAX_CAST_DISTANCE)


func test_a_fuller_charge_pushes_the_target_farther() -> void:
	assert_eq(ExplosionSpell.nearest_for(0.0), ExplosionSpell.CAST_DISTANCE)
	assert_eq(ExplosionSpell.nearest_for(1.0), ExplosionSpell.FULL_CAST_DISTANCE)
	assert_gt(
		ExplosionSpell.distance_for_pitch(0.0, ExplosionSpell.nearest_for(1.0)),
		ExplosionSpell.distance_for_pitch(0.0),
		"the full charge lands farther at the same aim"
	)


func test_a_tap_fizzles_without_a_blast() -> void:
	var spell: ExplosionSpell = _spell()
	var blasts: Array[Impact] = []

	spell.blasted.connect(func(impact: Impact) -> void: blasts.append(impact))
	await wait_physics_frames(2)
	spell.begin_charge()
	await wait_physics_frames(3)
	spell.release()
	await wait_seconds(ExplosionSpell.HUSH_SECONDS + 0.2)

	assert_eq(blasts.size(), 0)


func test_full_charge_blasts_after_a_hush_and_breaks_stone() -> void:
	var spell: ExplosionSpell = _spell()
	var ruin: BlockRuin = BlockRuin.new()
	var blasts: Array[Impact] = []

	ruin.position = Vector3(0, 0, ExplosionSpell.nearest_for(1.0) + 3.0)
	_stage.add_child(ruin)
	spell.blasted.connect(func(impact: Impact) -> void: blasts.append(impact))
	await wait_physics_frames(2)
	spell.begin_charge()
	spell.charge_seconds = ExplosionSpell.FULL_CHARGE_SECONDS
	spell.release()

	assert_eq(blasts.size(), 0, "the boom waits for the hush")

	await wait_seconds(ExplosionSpell.HUSH_SECONDS + 0.1)

	assert_eq(blasts.size(), 1)
	assert_eq(blasts[0].energy, ExplosionSpell.MAX_ENERGY)
	assert_gt(_loose_count(ruin), 10, "a full blast tears the ruin apart")


func test_blast_digs_a_crater_and_lights_a_fire_that_burns_out_to_charcoal() -> void:
	var spell: ExplosionSpell = _spell()
	var ground: BlastGround = BlastGround.new()
	var fire: FireGrid = FireGrid.new()
	var target: Vector3 = Vector3(0, 0, ExplosionSpell.nearest_for(0.5))
	var aside: Vector3 = target + Vector3(58, 0, 0)

	ground.add_to_group(&"blast_ground")
	fire.add_to_group(&"fire_grid")
	fire.ground = ground
	fire.random_seed = 7
	fire.cell_size = WildsScar.WIDE_FIRE_CELL
	# O chão cobre de quem conjura (na origem) até o alvo lá longe.
	ground.size = snappedf(target.z + 12.0, 2.0)
	ground.vertices_per_meter = WildsScar.WIDE_VERTICES_PER_METER
	ground.position.z = ground.size / 2.0
	_stage.add_child(ground)
	_stage.add_child(fire)
	await wait_physics_frames(2)
	spell.begin_charge()
	spell.charge_seconds = ExplosionSpell.FULL_CHARGE_SECONDS / 2.0
	spell.release()
	await wait_seconds(ExplosionSpell.HUSH_SECONDS + 0.4)

	assert_lt(ground.height_at(target), -0.5, "a crater where it fell")
	assert_gt(fire.burning_cell_count(), 0, "the grass caught fire")

	fire.advance(120.0)

	assert_eq(fire.burning_cell_count(), 0, "the fire dies on its own")
	assert_gt(ground.burn_at(aside), FireGrid.FUEL_BURN_LIMIT, "burnt grass left around the crater")


## Cavar, queimar e quebrar o cenário no mesmo quadro travava a tela quase 0,3 s.
func test_the_crater_is_spread_over_several_frames_after_the_blast() -> void:
	var spell: ExplosionSpell = _spell()
	var ground: BlastGround = BlastGround.new()
	var target: Vector3 = Vector3(0, 0, ExplosionSpell.nearest_for(0.5))
	var shapes: Dictionary[int, bool] = {}

	ground.add_to_group(&"blast_ground")
	ground.size = target.z + 12.0
	ground.vertices_per_meter = 2
	ground.position.z = ground.size / 2.0
	_stage.add_child(ground)
	await wait_physics_frames(2)
	spell.begin_charge()
	spell.charge_seconds = ExplosionSpell.FULL_CHARGE_SECONDS / 2.0
	spell.release()
	await wait_for_signal(spell.blasted, ExplosionSpell.HUSH_SECONDS + 1.0)

	for frame in 24:
		shapes[hash(ground._heights)] = true
		await get_tree().process_frame

	# O sinal pode chegar um ou dois quadros depois da primeira faixa.
	assert_gt(shapes.size(), 4, "one slice a frame, not all at once")
	assert_lt(ground.height_at(target), -0.5)


func test_a_crater_dug_in_slices_is_the_same_as_one_dug_at_once() -> void:
	var whole: BlastGround = BlastGround.new()
	var sliced: BlastGround = BlastGround.new()
	var slices: int = ExplosionSpell.GROUND_SLICES

	_stage.add_child(whole)
	_stage.add_child(sliced)
	whole.dig_crater(Vector3.ZERO, 8.0, 3.0)
	whole.scorch(Vector3.ZERO, 12.0, 1.0)

	for slice in slices:
		sliced.dig_crater(Vector3.ZERO, 8.0, 3.0, Vector2i(slice, slices))

	for slice in slices:
		sliced.scorch(Vector3.ZERO, 12.0, 1.0, Vector2i(slice, slices))

	assert_true(sliced._heights == whole._heights, "same shape")
	assert_true(sliced._mask == whole._mask, "same burn")


func test_a_full_blast_leaves_the_ground_around_the_caster_unburnt() -> void:
	var spell: ExplosionSpell = _spell()
	var ground: BlastGround = BlastGround.new()
	var fire: FireGrid = FireGrid.new()
	var near_caster: Vector3 = Vector3(0, 0, 2.0)

	ground.add_to_group(&"blast_ground")
	fire.add_to_group(&"fire_grid")
	fire.ground = ground
	fire.random_seed = 7
	fire.cell_size = WildsScar.WIDE_FIRE_CELL
	# O chão cobre de quem conjura (na origem) até o alvo lá longe.
	ground.size = ExplosionSpell.FULL_CAST_DISTANCE + 12.0
	ground.vertices_per_meter = WildsScar.WIDE_VERTICES_PER_METER
	ground.position.z = ground.size / 2.0
	_stage.add_child(ground)
	_stage.add_child(fire)
	await wait_physics_frames(2)
	spell.begin_charge()
	spell.charge_seconds = ExplosionSpell.FULL_CHARGE_SECONDS
	spell.release()
	await wait_seconds(ExplosionSpell.HUSH_SECONDS + 0.4)
	fire.advance(120.0)

	assert_lt(ground.burn_at(near_caster), 0.05, "no scorch within reach of the caster")
	assert_false(fire.is_burning_at(near_caster), "no fire next to the caster")
	assert_gt(
		ground.burn_at(Vector3(0, 0, ExplosionSpell.FULL_CAST_DISTANCE)), 0.5, "the target did burn"
	)


func test_a_full_charge_held_long_waits_and_still_fires_on_release() -> void:
	var spell: ExplosionSpell = _spell()

	watch_signals(spell)
	spell.begin_charge()
	await wait_seconds(ExplosionSpell.FULL_CHARGE_SECONDS + 1.5)

	assert_true(spell.is_charging, "a full charge held stays lit")
	assert_true(is_instance_valid(spell._effect), "the circles do not fade away")

	spell.release()

	assert_signal_emitted(spell, "released")


func test_cancel_puts_the_circles_out_and_fires_nothing() -> void:
	var spell: ExplosionSpell = _spell()
	var effect: ExplosionEffect

	watch_signals(spell)
	spell.begin_charge()
	effect = spell._effect
	await wait_seconds(0.5)
	spell.cancel()
	await wait_seconds(ExplosionEffect.CHARGE_FADE_SECONDS + 0.2)

	assert_false(spell.is_charging)
	assert_signal_emitted(spell, "fizzled")
	assert_signal_not_emitted(spell, "released")
	assert_false(is_instance_valid(effect), "the circles are gone")


func test_a_floor_left_over_a_crater_falls_and_one_beside_it_stays() -> void:
	var ground: BlastGround = BlastGround.new()
	var material: ShaderMaterial = BreakablePiece.make_material(Color.GRAY, Color.DIM_GRAY)
	var over: BreakablePiece = BreakablePiece.make_box(
		Vector3(2.0, 0.3, 2.0), Destruction.Substance.STONE, material
	)
	var beside: BreakablePiece = BreakablePiece.make_box(
		Vector3(2.0, 0.3, 2.0), Destruction.Substance.STONE, material
	)

	_stage.add_child(ground)
	over.position = Vector3(0.0, 0.15, 0.0)
	beside.position = Vector3(16.0, 0.15, 0.0)
	_stage.add_child(over)
	_stage.add_child(beside)
	await wait_physics_frames(2)
	ground.dig_crater(Vector3.ZERO, 4.0, 1.5)
	await Destruction.release_unsupported(Vector3.ZERO, 12.0 + 6.0, _stage)

	assert_true(over.is_loose, "the floor over the hole drops in")
	assert_false(beside.is_loose, "the floor on firm ground stays")


func _spell() -> ExplosionSpell:
	var floor_body: StaticBody3D = StaticBody3D.new()
	var floor_shape: CollisionShape3D = CollisionShape3D.new()
	var body: Node3D = Node3D.new()
	var spell: ExplosionSpell = ExplosionSpell.new()

	floor_shape.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(floor_shape)
	_stage.add_child(floor_body)
	_stage.add_child(body)
	spell.aim_from = body
	_stage.add_child(spell)

	return spell


func _loose_count(holder: Node) -> int:
	var pieces: Array[Node] = holder.find_children("*", "BreakablePiece", true, false)

	return pieces.filter(func(piece: BreakablePiece) -> bool: return piece.is_loose).size()


## A bola de fogo cheia vista de dentro vira uma parede chapada na tela: ela tem de caber entre o
## alvo e quem conjura, com folga para o novelo inteiro aparecer.
func test_a_full_fireball_stays_in_front_of_the_caster() -> void:
	var fireball: float = MushroomCloud.fireball_radius_for(1.0)

	assert_lt(
		fireball * 1.3, ExplosionSpell.FULL_CAST_DISTANCE, "the caster sees the fireball whole"
	)


func test_full_blast_debris_lands_before_the_caster() -> void:
	var fireball: float = MushroomCloud.fireball_radius_for(1.0)

	assert_lt(
		BlastDebris.farthest_landing(fireball),
		ExplosionSpell.FULL_CAST_DISTANCE,
		"no rock falls on the caster"
	)
