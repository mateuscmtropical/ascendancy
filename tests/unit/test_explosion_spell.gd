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
	assert_eq(
		ExplosionSpell.energy_for(ExplosionSpell.FULL_CHARGE_SECONDS * 3.0),
		full,
		"holding longer adds nothing"
	)


func test_stronger_spell_reaches_farther() -> void:
	var weak: float = ExplosionSpell.radius_for(ExplosionSpell.MIN_ENERGY)
	var strong: float = ExplosionSpell.radius_for(ExplosionSpell.MAX_ENERGY)

	assert_gt(strong, weak * 1.5)


func test_only_a_near_full_charge_plays_the_giant_boom() -> void:
	var full: float = ExplosionSpell.energy_for(ExplosionSpell.FULL_CHARGE_SECONDS)
	var half: float = ExplosionSpell.energy_for(ExplosionSpell.FULL_CHARGE_SECONDS * 0.5)

	assert_eq(ExplosionSpell.boom_sound_for(full), ExplosionSpell.MAX_BOOM_SOUND)
	assert_eq(ExplosionSpell.boom_sound_for(half), ExplosionSpell.BOOM_SOUND)


## Pedido do dono: o estouro da Explosão mais alto, e o teto do player (max_db) não corta.
func test_every_boom_is_boosted_without_the_ceiling_cutting_it() -> void:
	var spell: ExplosionSpell = _spell()
	var half: float = ExplosionSpell.energy_for(ExplosionSpell.FULL_CHARGE_SECONDS * 0.5)
	var full: float = ExplosionSpell.energy_for(ExplosionSpell.FULL_CHARGE_SECONDS)
	var players: Array[AudioStreamPlayer3D] = []

	for energy in [half, full]:
		spell._play_boom(Vector3.FORWARD * 10.0, energy)
		players.append(get_tree().root.get_child(-1) as AudioStreamPlayer3D)

	assert_almost_eq(
		players[0].volume_db,
		(
			lerpf(
				Destruction.QUIET_VOLUME_DB,
				Destruction.LOUD_VOLUME_DB,
				Destruction.loudness_of(half)
			)
			+ ExplosionSpell.BOOM_BOOST_DB
		),
		0.01
	)
	assert_eq(players[1].volume_db, ExplosionSpell.MAX_BOOM_VOLUME_DB)
	assert_true(
		players.all(
			func(player: AudioStreamPlayer3D) -> bool: return player.max_db >= player.volume_db
		)
	)

	for player in players:
		player.queue_free()


## Trazer o alvo para perto não pode abrir o buraco embaixo de quem conjura; na borda levantada em
## volta dele o chão sobe com quem está em cima (BlastGroundBody).
func test_every_charge_digs_its_hole_ahead_of_the_caster() -> void:
	for step in 11:
		var seconds: float = ExplosionSpell.FULL_CHARGE_SECONDS * step / 10.0
		var energy: float = ExplosionSpell.energy_for(seconds)
		var hole: float = ExplosionEffect.blast_radius_of(energy) * ExplosionSpell.CRATER_SHARE

		assert_gt(
			ExplosionSpell.nearest_for(ChargeCircles.reach_after(seconds)),
			hole + ExplosionSpell.CASTER_SAFE_RADIUS,
			"no hole under the caster at %.1f s" % seconds
		)


## A mira anda pelo mapa inteiro do alcance, para qualquer lado, sem entrar no buraco da cratera.
func test_the_aim_moves_any_way_within_reach() -> void:
	var spell: ExplosionSpell = _spell()

	await wait_physics_frames(2)
	spell.begin_charge()
	assert_almost_eq(
		spell.aim_point(1.0),
		Vector3(0.0, 0.0, ExplosionSpell.FULL_CAST_DISTANCE),
		Vector3.ONE * 0.01
	)

	for way: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		spell.move_aim(way * 1.0e5)
		assert_almost_eq(
			spell.aim_point(1.0),
			Vector3(way.x, 0.0, way.y) * ExplosionSpell.MAX_CAST_DISTANCE,
			Vector3.ONE * 0.1
		)
		spell.aim_offset = way * 40.0
		assert_almost_eq(spell.aim_point(0.0).length(), 40.0, 0.01, "weak, near")
		assert_almost_eq(
			spell.aim_point(1.0).length(),
			ExplosionSpell.FULL_CAST_DISTANCE,
			0.01,
			"full, no nearer"
		)

	spell.cancel()


func _half_charge_distance() -> float:
	return ExplosionSpell.nearest_for(
		ChargeCircles.reach_after(ExplosionSpell.FULL_CHARGE_SECONDS / 2.0)
	)


func test_a_fuller_charge_keeps_the_hole_farther() -> void:
	assert_eq(ExplosionSpell.nearest_for(0.0), ExplosionSpell.CAST_DISTANCE)
	assert_eq(ExplosionSpell.nearest_for(1.0), ExplosionSpell.FULL_CAST_DISTANCE)


## Com a mira livre até o fim o jogo não sabia onde a explosão ia cair e não adiantava as contas.
func test_the_aim_locks_at_the_fifth_circle_until_the_next_charge() -> void:
	var spell: ExplosionSpell = _spell()
	var lock_at: float = ChargeCircles.closes_at(ChargeCircles.AIM_CIRCLES - 1)
	var locked: Vector3

	await wait_physics_frames(2)
	spell.begin_charge()
	spell.charge_seconds = lock_at - 0.5
	await wait_physics_frames(3)
	assert_false(spell.locked_target.is_finite(), "still free")

	spell.move_aim(Vector2(30.0, 10.0))
	spell.charge_seconds = lock_at
	await wait_physics_frames(3)
	locked = spell.locked_target
	assert_true(locked.is_finite())
	assert_almost_eq(locked, spell.aim_point(), Vector3.ONE * 0.01, "where the caster last aimed")
	assert_false(spell.can_move_target(), "the mouse goes back to the camera")

	spell.move_aim(Vector2(50.0, 0.0))
	await wait_physics_frames(3)
	assert_eq(spell._effect.global_position, locked, "the look no longer moves it")
	spell.cancel()
	spell.begin_charge()
	assert_false(spell.locked_target.is_finite(), "the next charge aims again")
	spell.cancel()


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
	var target: Vector3 = Vector3(0, 0, _half_charge_distance())
	var aside: Vector3 = target + Vector3(58, 0, 0)

	ground.add_to_group(&"blast_ground")
	fire.add_to_group(&"fire_grid")
	fire.ground = ground
	fire.random_seed = 7
	fire.cell_size = WildsScar.WIDE_FIRE_CELL
	# O chão cobre de quem conjura (na origem) até o alvo lá longe.
	ground.size = snappedf(maxf(target.z + 12.0, 130.0), 2.0)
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
	var target: Vector3 = Vector3(0, 0, _half_charge_distance())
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
	spell.charge_seconds = ExplosionSpell.FULL_CHARGE_SECONDS
	spell._effect._charge_tween.custom_step(ExplosionSpell.FULL_CHARGE_SECONDS)
	await wait_seconds(1.5)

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


## A bola de fogo cheia vista de dentro vira uma parede chapada na tela: mirada longe, ela tem de
## caber entre o alvo e quem conjura, com folga para o novelo inteiro aparecer.
func test_a_full_fireball_stays_in_front_of_the_caster() -> void:
	var fireball: float = MushroomCloud.fireball_radius_for(1.0)

	assert_lt(
		fireball * 1.3, ExplosionSpell.MAX_CAST_DISTANCE, "the caster sees the fireball whole"
	)


func test_full_blast_debris_lands_before_the_caster() -> void:
	var fireball: float = MushroomCloud.fireball_radius_for(1.0)

	assert_lt(
		BlastDebris.farthest_landing(fireball),
		ExplosionSpell.MAX_CAST_DISTANCE,
		"no rock falls on the caster"
	)
