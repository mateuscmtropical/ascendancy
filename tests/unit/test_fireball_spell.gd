extends GutTest

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const BALL_SCENE: PackedScene = preload("res://features/combat/fireball.tscn")
const WALL_DISTANCE: float = 10.0
## Parede tão perto que a bola bate antes de o rugido terminar de subir.
const NEAR_WALL_DISTANCE: float = 3.0
const HAND_HEIGHT: float = 1.5
const FLIGHT_WAIT_SECONDS: float = 0.6
const THROW_WAIT_SECONDS: float = FireballSpell.THROW_SECONDS + FLIGHT_WAIT_SECONDS
## O estouro dura mais que o disparo: o rugido some devagar numa cauda longa e rouca (segundos).
const BURST_TAIL_SECONDS: float = 3.5

var _stage: Node3D


func before_each() -> void:
	_stage = Node3D.new()
	add_child_autofree(_stage)


func after_each() -> void:
	for mark in get_tree().get_nodes_in_group(ScorchMark.GROUP):
		mark.remove_from_group(ScorchMark.GROUP)
		mark.free()

	# As bolas arremessadas moram na raiz e voam ~3 s depois do teste: no chão de grama do próximo
	# arquivo (test_fireball_trail) deixavam um rastro que não era dele.
	for node in get_tree().root.get_children():
		if node is Fireball:
			node.free()


func test_longer_charge_burns_harder_up_to_the_full_charge() -> void:
	var tap: float = FireballSpell.energy_for(0.0)
	var half: float = FireballSpell.energy_for(FireballSpell.FULL_CHARGE_SECONDS / 2.0)
	var full: float = FireballSpell.energy_for(FireballSpell.FULL_CHARGE_SECONDS)

	assert_eq(tap, FireballSpell.MIN_ENERGY)
	assert_eq(full, FireballSpell.MAX_ENERGY)
	assert_between(half, tap, full)
	assert_eq(FireballSpell.energy_for(10.0), full, "holding longer adds nothing")


## Pedido do dono: nasce pequena, cheia tem 80% da altura do personagem masculino, e o estouro é do
## tamanho da bola que bateu.
func test_the_ball_grows_to_most_of_a_man_and_the_burst_grows_with_it() -> void:
	var player: PlayerController = autofree(PLAYER_SCENE.instantiate())
	var body: CapsuleShape3D = player.get_node("Collision").shape
	var full: float = Fireball.radius_for(FireballSpell.MAX_ENERGY)

	assert_lt(Fireball.ball_radius_for(0.0) * 2.0, 0.2, "a spark")
	assert_almost_eq(Fireball.ball_radius_for(1.0) * 2.0, body.height * 0.8, 0.01)
	assert_gt(full, Fireball.radius_for(FireballSpell.MIN_ENERGY) * 6.0)

	for step in 5:
		var ratio: float = step / 4.0
		var energy: float = FireballSpell.energy_for(ratio * FireballSpell.FULL_CHARGE_SECONDS)
		var grown: float = inverse_lerp(Fireball.WEAK_RADIUS, full, Fireball.radius_for(energy))

		assert_almost_eq(grown, ratio, 0.001, "the burst follows the charge at %.2f" % ratio)


func test_the_ball_explodes_on_the_first_wall_in_its_path() -> void:
	var ball: Fireball = _ball_at(Vector3.UP * HAND_HEIGHT)
	var impacts: Array[Impact] = []

	_add_wall(Vector3(0, 0, WALL_DISTANCE))
	ball.exploded.connect(func(impact: Impact) -> void: impacts.append(impact))
	await wait_physics_frames(2)
	ball.launch(Vector3.BACK, 800.0, null)
	await wait_seconds(FLIGHT_WAIT_SECONDS)

	assert_eq(impacts.size(), 1)
	assert_almost_eq(impacts[0].origin.z, WALL_DISTANCE - 0.5, 0.05, "on the face of the wall")
	assert_eq(impacts[0].energy, 800.0)
	assert_eq(impacts[0].radius, Fireball.radius_for(800.0))


func test_a_ball_that_hits_nothing_bursts_at_the_end_of_its_range() -> void:
	var ball: Fireball = _ball_at(Vector3.UP * HAND_HEIGHT)
	var impacts: Array[Impact] = []

	ball.exploded.connect(func(impact: Impact) -> void: impacts.append(impact))
	await wait_physics_frames(2)
	ball.launch(Vector3.BACK, 300.0, null)
	await wait_seconds(Fireball.MAX_RANGE / Fireball.SPEED + 0.3)

	assert_eq(impacts.size(), 1)
	assert_almost_eq(impacts[0].origin.z, Fireball.MAX_RANGE, 1.0)


func test_a_ball_on_the_blast_ground_digs_a_scorched_pit() -> void:
	var ground: BlastGround = BlastGround.new()
	var ball: Fireball = _ball_at(Vector3(0, 3, 0))

	ground.size = 16.0
	ground.has_grass = false
	_stage.add_child(ground)
	await wait_physics_frames(2)
	ball.launch(Vector3.DOWN, FireballSpell.MAX_ENERGY, null)
	await wait_seconds(0.3)

	assert_lt(ground.height_at(Vector3.ZERO), -0.1, "a small crater where it hit")
	assert_gt(ground.burn_at(Vector3.ZERO), 0.3, "scorched around it")


## Quem jogou saiu da cena com a bola no ar: ela ainda cava, sem guardar o nó apagado no chão.
func test_a_ball_whose_thrower_is_gone_still_digs_the_blast_ground() -> void:
	var ground: BlastGround = BlastGround.new()
	var ball: Fireball = _ball_at(Vector3(0, 3, 0))
	var thrower: Node3D = Node3D.new()

	ground.size = 16.0
	ground.has_grass = false
	_stage.add_child(ground)
	await wait_physics_frames(2)
	ball.launch(Vector3.DOWN, FireballSpell.MAX_ENERGY, thrower)
	thrower.free()
	await wait_seconds(0.3)

	assert_lt(ground.height_at(Vector3.ZERO), -0.1, "a small crater where it hit")
	assert_null(ground.keep_clear_of)


func test_a_tap_fizzles_and_leaves_no_ball() -> void:
	var spell: FireballSpell = _spell()

	watch_signals(spell)
	await wait_physics_frames(2)
	spell.begin_charge()
	await wait_physics_frames(3)
	spell.release()
	await wait_seconds(THROW_WAIT_SECONDS)

	assert_signal_emitted(spell, "fizzled")
	assert_signal_not_emitted(spell, "exploded")


func test_a_charged_ball_flies_to_the_aim_and_breaks_a_crate_there() -> void:
	var spell: FireballSpell = _spell()
	var crate: WoodenCrate = WoodenCrate.new()
	var aside: Vector3 = Vector3(6.0, 0.0, 8.0)
	var impacts: Array[Impact] = []

	crate.position = aside
	_stage.add_child(crate)
	spell.exploded.connect(func(impact: Impact) -> void: impacts.append(impact))
	await wait_physics_frames(2)
	spell.aim_at(aside + Vector3.UP * 0.5)
	spell.begin_charge()
	spell.charge_seconds = FireballSpell.FULL_CHARGE_SECONDS
	spell.release()
	await wait_seconds(THROW_WAIT_SECONDS)

	assert_eq(impacts.size(), 1)
	assert_lt(impacts[0].origin.distance_to(aside), 1.5, "it went where the aim was, not ahead")
	assert_gt(_loose_pieces(crate), 0, "the crate breaks")


func test_without_an_aim_the_ball_goes_ahead_of_the_body() -> void:
	var spell: FireballSpell = _spell()
	var from: Vector3 = spell.hand_point()

	assert_eq(spell.throw_direction(from), Vector3.BACK)

	spell.aim_at(from + Vector3(0.3, 0, 0.3))

	assert_eq(spell.throw_direction(from), Vector3.BACK, "an aim at the hands gives no heading")


func test_the_charge_hum_loops() -> void:
	var hum: AudioStreamWAV = FireballSpell.CHARGE_SOUND as AudioStreamWAV

	assert_eq(hum.loop_mode, AudioStreamWAV.LOOP_FORWARD)


func test_the_flight_roar_loops() -> void:
	var roar: AudioStreamWAV = FireballSpell.FLIGHT_SOUND as AudioStreamWAV

	assert_eq(roar.loop_mode, AudioStreamWAV.LOOP_FORWARD)


## Som de referência: o estouro é o segundo surto, com cauda escura longa; o disparo é o primeiro.
func test_the_burst_keeps_a_long_tail_and_both_sets_have_three_variants() -> void:
	var full: FireballSounds.Tier = FireballSounds.Tier.FULL
	var throws: AudioStreamRandomizer = FireballSounds.THROW_BY_TIER[full] as AudioStreamRandomizer
	var bursts: AudioStreamRandomizer = FireballSounds.BURST_BY_TIER[full] as AudioStreamRandomizer

	assert_eq(throws.streams_count, 3)
	assert_eq(bursts.streams_count, 3)

	for index: int in bursts.streams_count:
		var length: float = bursts.get_stream(index).get_length()

		assert_gt(length, BURST_TAIL_SECONDS, "burst %d keeps its tail" % index)


## Pedido do dono: o disparo tem um rugido que segue a bola em voo e se cala quando ela bate.
func test_the_roar_flies_with_the_ball_and_dies_at_the_burst() -> void:
	var spell: FireballSpell = _spell()
	var ball: Fireball
	var roar: AudioStreamPlayer3D

	_add_wall(Vector3(0, 0, WALL_DISTANCE))
	await wait_physics_frames(2)
	spell.begin_charge()
	ball = spell._held_ball
	spell.charge_seconds = FireballSpell.FULL_CHARGE_SECONDS
	spell.release()
	await wait_seconds(FireballSpell.THROW_SECONDS + 0.05)
	roar = _roar_of(ball)

	assert_not_null(roar, "the ball carries its roar")
	assert_true(roar != null and roar.playing, "it roars in flight")

	await wait_seconds(FLIGHT_WAIT_SECONDS)

	assert_true(is_instance_valid(ball), "the ball lingers after the burst (embers, smoke)")
	assert_true(roar != null and not roar.playing, "the burst silences the roar")


## Bola que bate logo na saída estoura com o rugido ainda subindo: a rampa não volta a subir o
## volume depois do sumiço (dois tweens no mesmo volume).
func test_a_burst_during_the_roar_rise_stays_silent() -> void:
	var spell: FireballSpell = _spell()
	var ball: Fireball
	var roar: AudioStreamPlayer3D

	_add_wall(Vector3(0, 0, NEAR_WALL_DISTANCE))
	await wait_physics_frames(2)
	spell.begin_charge()
	ball = spell._held_ball
	spell.charge_seconds = FireballSpell.FULL_CHARGE_SECONDS
	spell.release()
	await wait_seconds(FireballSpell.THROW_SECONDS + FireballSpell.FLIGHT_RISE_SECONDS + 0.2)
	roar = _roar_of(ball)

	assert_not_null(roar)
	assert_true(roar != null and not roar.playing, "silenced by the burst")
	assert_true(roar != null and roar.volume_db <= FireballSpell.SILENT_DB + 1.0, "and stays down")


## A carga não corta seco ao soltar: o crepitar ainda toca no empurrão das palmas e some depois.
func test_the_charge_fades_into_the_throw_instead_of_cutting() -> void:
	var spell: FireballSpell = _spell()

	await wait_physics_frames(2)
	spell.begin_charge()
	spell.charge_seconds = FireballSpell.FULL_CHARGE_SECONDS
	await wait_physics_frames(2)

	assert_gt(
		spell._charge_player.pitch_scale, FireballSpell.CHARGE_LOW_PITCH, "rises with the charge"
	)

	spell.release()
	await wait_physics_frames(2)

	assert_true(spell._charge_player.playing, "still fading while the palms push")

	await wait_seconds(FireballSpell.CHARGE_FADE_SECONDS + 0.1)

	assert_false(spell._charge_player.playing, "gone once the fade ends")


func test_a_spell_leaving_mid_charge_takes_the_ball_in_hand_along() -> void:
	var spell: FireballSpell = _spell()
	var ball: Fireball

	await wait_physics_frames(2)
	spell.begin_charge()
	ball = spell._held_ball
	_stage.remove_child(spell)
	spell.free()
	await wait_process_frames(1)

	assert_false(is_instance_valid(ball), "nada fica na raiz")


## Uma carga nova logo depois do arremesso não é calada pelo sumiço da anterior.
func test_a_new_charge_is_not_silenced_by_the_last_fade() -> void:
	var spell: FireballSpell = _spell()

	await wait_physics_frames(2)
	spell.begin_charge()
	spell.charge_seconds = FireballSpell.FULL_CHARGE_SECONDS
	spell.release()
	await wait_seconds(FireballSpell.THROW_SECONDS + 0.02)
	spell.begin_charge()
	await wait_seconds(FireballSpell.CHARGE_FADE_SECONDS)

	assert_true(spell._charge_player.playing)
	assert_gt(spell._charge_player.volume_db, FireballSpell.CHARGE_QUIET_DB - 1.0)


func _spell() -> FireballSpell:
	var body: Node3D = Node3D.new()
	var spell: FireballSpell = FireballSpell.new()

	_stage.add_child(body)
	spell.aim_from = body
	_stage.add_child(spell)

	return spell


func _ball_at(point: Vector3) -> Fireball:
	var ball: Fireball = BALL_SCENE.instantiate()

	_stage.add_child(ball)
	ball.global_position = point

	return ball


func _add_wall(center: Vector3) -> void:
	var wall: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()

	box.size = Vector3(6.0, 4.0, 1.0)
	shape.shape = box
	wall.add_child(shape)
	wall.position = center + Vector3.UP * 2.0
	_stage.add_child(wall)


func _roar_of(ball: Fireball) -> AudioStreamPlayer3D:
	var players: Array[Node] = ball.find_children("*", "AudioStreamPlayer3D", false, false)

	return players[0] if not players.is_empty() else null


func _loose_pieces(holder: Node) -> int:
	var pieces: Array[Node] = holder.find_children("*", "BreakablePiece", true, false)

	return pieces.filter(func(piece: BreakablePiece) -> bool: return piece.is_loose).size()
