extends GutTest
## Os bichos de duas pernas golpeiam com os pés no chão (CreatureFeet, Footwork): o corpo avança por
## cima do pé parado, que não escorrega, e no acerto os dois pés estão na posição do clipe.

const STEP: float = 1.0 / 60.0
## Quanto (m) o pé parado pode andar num quadro; o corpo anda 0,063 na estocada do bandido.
const MAX_SLIP: float = 0.03
## Quanto (m) o pé pode estar longe da posição do clipe na hora do acerto.
const MAX_STANCE_ERROR: float = 0.03

var _slips: Array[float] = []
var _last_toes: Array[Vector3] = [Vector3.INF, Vector3.INF]


func before_each() -> void:
	_slips.clear()
	_last_toes = [Vector3.INF, Vector3.INF]


func test_the_bandit_lunges_on_his_feet() -> void:
	await _strike_on_his_feet(Creature.Species.BANDIT, &"lunge", 3.6)


func test_the_bandit_keeps_contact_at_the_sampled_strike_pace() -> void:
	await _strike_on_his_feet(Creature.Species.BANDIT, &"lunge", 3.6, 3)


## The same planted-foot and contact limits at the low and high ends of the real pace spread.
func test_a_slow_bandit_lunge_keeps_its_leading_foot_planted() -> void:
	await _strike_on_his_feet(Creature.Species.BANDIT, &"lunge", 3.6, 60)


func test_a_fast_bandit_lunge_keeps_its_leading_foot_planted() -> void:
	await _strike_on_his_feet(Creature.Species.BANDIT, &"lunge", 3.6, 14)


func test_the_bandit_keeps_his_footing_across_attack_speeds(
	rate: float = use_parameters([0.9, 0.95, 1.0, 1.05, 1.1])
) -> void:
	await _strike_on_his_feet(Creature.Species.BANDIT, &"lunge", 3.6, -1, rate)


func test_the_goblin_pokes_on_his_feet() -> void:
	await _strike_on_his_feet(Creature.Species.GOBLIN, &"low_poke", 3.0)


func test_the_armor_thrusts_on_its_feet() -> void:
	await _strike_on_his_feet(Creature.Species.LIVING_ARMOR, &"long_thrust", 3.6)


## O clipe do slime grande estica as pernas dele: o pé não pode acabar na ponta, como de bailarina.
func test_a_swollen_leg_keeps_its_foot_flat() -> void:
	var foe: Creature = _spawn(Creature.Species.SLIME_BRUTE, 2.6)
	var feet: Footwork = foe._artist._feet._feet
	var skeleton: Skeleton3D = feet.get_skeleton()
	var player: AnimationPlayer = foe._body._animation_player
	var tilts: Array[float] = []
	var shown: Array[float] = [0.0]

	await wait_physics_frames(5)
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	skeleton.modifier_callback_mode_process = Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_MANUAL
	foe._artist._begin(&"undertow")
	foe._artist._hold_at = INF
	skeleton.skeleton_updated.connect(func() -> void: shown[0] = _toes_down(feet))

	while foe._artist._done == 0:
		foe._artist.act(STEP)
		player.advance(STEP)
		skeleton.advance(STEP)
		await get_tree().process_frame
		# Fora dos modificadores a pose volta a ser a do clipe.
		tilts.append(shown[0] - _toes_down(feet))

	assert_gt(tilts.size(), 10)
	assert_lt(tilts.max(), 0.35, "rad que a ponta do pé desce além do clipe")


## Parado, o peso fica entre os pés até o golpe acabar (RootedStance).
func test_on_the_spot_the_weight_stays_between_the_feet() -> void:
	var foe: Creature = _spawn(Creature.Species.BANDIT, 3.0)
	var feet: CreatureFeet = foe._artist._feet
	var rooted: RootedStance = feet._feet.rooted

	feet.plant()
	feet.follow(STEP, 0.5)
	assert_true(rooted.is_on)
	assert_false(rooted.is_striking, "ainda armando")

	feet.follow(STEP, 0.05)
	assert_true(rooted.is_striking, "nenhum pé sai enquanto a arma passa")

	foe.global_position += Vector3.BACK * 0.1
	feet.follow(STEP, 0.5)
	assert_false(rooted.is_on, "avançando, dá passos")

	feet.plant()
	feet.follow(STEP, INF)
	assert_false(rooted.is_on, "acabou o golpe")


func test_after_the_blow_the_legs_are_the_clips_again() -> void:
	var foe: Creature = _spawn(Creature.Species.BANDIT, 3.0)
	var feet: Footwork = foe._artist._feet._feet

	foe._artist._begin(&"lunge")
	foe._artist.act(STEP)

	assert_true(feet.is_held())
	assert_false(feet.uses_rooted_carry, "the lunge already carries its hips")

	foe._artist.drop()

	assert_false(feet.is_held())
	assert_true(feet.uses_rooted_carry, "other moves keep the normal carry")


func test_round_the_prey_the_hips_go_where_the_body_goes() -> void:
	for species: Creature.Species in [Creature.Species.BANDIT, Creature.Species.GOBLIN]:
		var foe: Creature = _spawn(species, 3.0)
		var stride: StrideTurn = foe._body._feet._stride

		assert_eq(_walk(foe, foe.global_basis.x), 1.0, "de lado o passo segue para a frente")
		assert_gt(stride._wanted, 0.8, "o quadril vira para a esquerda dele")
		assert_eq(_walk(foe, -foe.global_basis.z), -1.0, "recuando, a passada corre para trás")
		assert_almost_eq(stride._wanted, 0.0, 0.05)
		assert_eq(_walk(foe, foe.global_basis.z), 1.0)
		assert_almost_eq(stride._wanted, 0.0, 0.05)


func test_four_legs_and_none_have_no_such_feet() -> void:
	for species: Creature.Species in [Creature.Species.WOLF, Creature.Species.SHELLTICK]:
		assert_null(_spawn(species, 3.0)._artist._feet._feet, str(species))


func test_a_boss_treads_only_in_his_blow() -> void:
	for id: StringName in [&"floor_boss", &"boss_2", &"mini_east"]:
		var boss: Boss = Boss.new(id)
		var prey: Node3D = Node3D.new()

		add_child_autofree(prey)
		prey.global_position = Vector3(0.0, 0.0, 4.0)
		boss.prey = prey
		boss.ground = func(_x: float, _z: float) -> float: return 0.0
		add_child_autofree(boss)
		boss.set_physics_process(false)
		boss._start_move(boss._info["moves"].keys()[0])
		boss._physics_process(STEP)

		assert_true(boss._boss_body()._feet._feet.is_held(), String(id))

		boss._open_for(Boss.State.OPEN, 1.0)
		boss._physics_process(STEP)

		assert_false(boss._boss_body()._feet._feet.is_held(), String(id))


## Quanto a ponta do pé mais inclinado desce, contra o pé em repouso.
func _toes_down(feet: Footwork) -> float:
	var skeleton: Skeleton3D = feet.get_skeleton()
	var most: float = 0.0

	for side in 2:
		var foot: int = skeleton.find_bone(feet._legs[side][2])
		var now: Vector3 = skeleton.get_bone_global_pose(foot).basis.y.normalized()
		var rest: Vector3 = skeleton.get_bone_global_rest(foot).basis.y.normalized()

		most = maxf(most, asin(rest.dot(feet._up)) - asin(now.dot(feet._up)))

	return most


## Meio segundo andando nesse rumo sem virar o corpo: o sentido do clipe.
func _walk(foe: Creature, way: Vector3) -> float:
	var direction: float = 0.0

	for tick in 30:
		foe.global_position += way * 1.5 * STEP
		direction = foe._body._feet.walk(STEP, 1.5)

	return direction


func test_a_wolf_goes_round_side_on_and_keeps_its_eyes_on_the_prey() -> void:
	var wolf: Creature = _spawn(Creature.Species.WOLF, 4.0)
	var skeleton: Skeleton3D = wolf._body._feet._stride.get_skeleton()
	var way: Vector3 = wolf.global_basis.x
	var turns: Array[float] = []

	await wait_physics_frames(3)

	for bone: String in ["hips", "head"]:
		turns.append(_bearing(skeleton, bone))

	_walk(wolf, way)

	for step in 40:
		wolf._body._feet._stride._process_modification_with_delta(STEP)
		skeleton.reset_bone_poses()

	wolf._body._feet._stride._process_modification_with_delta(STEP)

	assert_gt(absf(angle_difference(turns[0], _bearing(skeleton, "hips"))), 0.7, "o corpo vira")
	assert_lt(absf(angle_difference(turns[1], _bearing(skeleton, "head"))), 0.3, "a cabeça volta")


func _bearing(skeleton: Skeleton3D, bone: String) -> float:
	var pose: Basis = (
		skeleton.global_basis * skeleton.get_bone_global_pose(skeleton.find_bone(bone)).basis
	)
	var side: Vector3 = pose.x

	return atan2(side.x, side.z)


func _strike_on_his_feet(
	species: Creature.Species, move: StringName, away: float, seed: int = -1, rate: float = 0.0
) -> void:
	var foe: Creature = _spawn(species, away)
	var artist: CreatureArtist = foe._artist
	var feet: Footwork = artist._feet._feet
	var skeleton: Skeleton3D = feet.get_skeleton()
	var start: Vector3 = foe.global_position
	var player: AnimationPlayer = foe._body._animation_player
	var stance_error: float = INF

	await wait_physics_frames(5)
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	skeleton.modifier_callback_mode_process = Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_MANUAL
	if seed >= 0:
		# The additional cases keep the clip and strike on the same pace, as in the game.
		foe.seed_random(seed)
	artist._begin(move)
	if rate > 0.0:
		player.speed_scale = rate / artist._pace
		artist._pace = rate
	elif seed < 0:
		# Preserve the original probe, including its fixed strike clock.
		artist._pace = 1.0
	artist._hold_at = INF
	skeleton.skeleton_updated.connect(_measure.bind(feet))

	while artist.is_striking():
		artist.act(STEP)
		player.advance(STEP)
		skeleton.advance(STEP)
		# O esqueleto só passa pelos pés no fim do quadro.
		await get_tree().process_frame

		# No quadro do acerto; no seguinte o clipe já foi adiante e um passo novo começa.
		if artist.is_striking():
			stance_error = maxf(
				feet._error(0, skeleton.global_transform * feet._foot(skeleton, 0)),
				feet._error(1, skeleton.global_transform * feet._foot(skeleton, 1))
			)

	assert_gt(start.distance_to(foe.global_position), 0.15, "o corpo avançou")
	# A estocada da armadura é um salto: só há pé parado até ela sair do chão.
	assert_gt(_slips.size(), 4, "pés parados medidos")
	_slips.append(0.0)
	assert_lt(_slips.max(), MAX_SLIP, "metros num quadro")
	assert_lt(stance_error, MAX_STANCE_ERROR, "metros da posição do clipe no acerto")


## O pé que não está em passo nem no alto, quadro contra quadro.
func _measure(feet: Footwork) -> void:
	var skeleton: Skeleton3D = feet.get_skeleton()

	for side in 2:
		var toes: Vector3 = skeleton.global_transform * feet._foot(skeleton, side).origin
		var is_standing: bool = (
			feet._weight >= 1.0
			and not feet.is_stepping(side)
			and not feet._is_lifted(skeleton, side)
		)

		toes.y = 0.0

		if is_standing and _last_toes[side].is_finite():
			_slips.append(toes.distance_to(_last_toes[side]))

		_last_toes[side] = toes if is_standing else Vector3.INF


func _spawn(species: Creature.Species, away: float) -> Creature:
	var prey: Node3D = Node3D.new()
	var foe: Creature = Creature.new()

	add_child_autofree(prey)
	prey.global_position = Vector3(0.0, 0.0, away)
	foe.species = species
	foe.group = [foe]
	foe.ground = func(_x: float, _z: float) -> float: return 0.0
	add_child_autofree(foe)
	foe.prey = prey
	foe.set_physics_process(false)

	return foe
