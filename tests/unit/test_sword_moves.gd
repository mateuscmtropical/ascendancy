extends GutTest
## Os golpes de espada e broquel (tools_src/sword_moves.py) medidos no esqueleto contra a ficha do
## dono: guarda baixa com o broquel junto do peito, o corpo todo corta (o quadril desce, um pé dá
## o passo, o tronco gira inteiro), a continuação fica segurada longe da guarda e cada corte do
## combo começa na pose em que o anterior parou. Os clipes de antes (KayKit e os capturados de
## vídeo) falham: broquel aberto para o lado, guarda em pé, tronco quase sem girar e todo corte
## saindo da guarda.

const MELEE_LIBRARY: AnimationLibrary = preload("res://art/animations/melee.glb")
const COMBAT_LIBRARY: AnimationLibrary = preload("res://art/animations/combat.glb")
const UAL1_LIBRARY: AnimationLibrary = preload("res://art/animations/ual1.glb")
const CHARACTER_SCENE: PackedScene = preload("res://art/characters/adventurer_male.gltf")
const SAMPLE_SECONDS: float = 1.0 / 30.0
## A lâmina da espada curta, do punho à ponta (art/weapons/espada_curta.glb).
const BLADE_LENGTH: float = 0.7
const CHEST_BONE: StringName = &"spine_03"
const HIPS_BONE: StringName = &"pelvis"
const GUARD_CLIP: StringName = &"melee/Sword_Idle"
const BLOCK_CLIP: StringName = &"melee/Blocking"
const CUTS: Array[UnarmedFighter.Move] = [
	UnarmedFighter.Move.SLASH_DIAGONAL,
	UnarmedFighter.Move.SLASH_HORIZONTAL,
	UnarmedFighter.Move.SLASH_CHOP,
	UnarmedFighter.Move.SLASH_RISING,
	UnarmedFighter.Move.SLASH_CHOP_HIGH,
	UnarmedFighter.Move.SMASH_SIDE,
]
const LUNGING_CUTS: Array[UnarmedFighter.Move] = [
	UnarmedFighter.Move.SLASH_DIAGONAL,
	UnarmedFighter.Move.SLASH_HORIZONTAL,
	UnarmedFighter.Move.SLASH_CHOP,
	UnarmedFighter.Move.SLASH_CHOP_HIGH,
	UnarmedFighter.Move.SMASH_SIDE,
]
## Todo clipe em que o broquel tem de ficar junto do peito, do começo ao fim.
const SHIELD_CLIPS: Array[StringName] = [
	&"melee/Sword_Idle",
	&"melee/Slash_Diagonal",
	&"melee/Slash_Horizontal",
	&"melee/Chop",
	&"melee/Slash_Rising",
	&"melee/Chop_High",
	&"melee/Stab_Quick",
	&"melee/Slice",
	&"melee/Smash_Side",
	&"melee/Slash_Windup",
	&"melee/Blocking",
	&"melee/Idle_Armed",
	&"melee/Walk_Armed",
	&"melee/Run_Armed",
	&"melee/Block_Walk",
	&"melee/Block_Run",
]
## Da mão do broquel ao osso do peito (m). Na guarda antiga o braço abria a mais de 0,5 m.
const SHIELD_MAX_FROM_CHEST: float = 0.45
## Joelhos dobrados: o quadril da guarda fica abaixo do da pose de descanso, e o do corte mais.
const GUARD_HIP_DROP: float = 0.1
const CUT_HIP_DROP: float = 0.15
## O tronco gira inteiro no corte: a linha dos ombros varre pelo menos isto (graus).
const CUT_SHOULDER_SWEEP_DEGREES: float = 70.0
## A continuação baixa não enterra a espada: a ponta fica do chão para cima (m, com folga).
const BLADE_TIP_MIN_HEIGHT: float = -0.05
const STRIKE_BLADE_MIN_FORWARD: float = 0.6
const STRIKE_TIP_MIN_FORWARD: float = 0.45
## A continuação: a ponta ainda longe de onde fica na guarda quando o corte seguinte pode sair, e
## o quadril subindo desde o afundo até lá (parado no afundo, o boneco congelava até um terço de
## segundo depois de cada corte: relatório de 2026-12-09, A01 a A03).
const HELD_TIP_MIN_FROM_GUARD: float = 0.5
const SUNK_SECONDS: float = 0.17
const RISE_MIN_METERS: float = 0.03
const POSE_TOLERANCE_DEGREES: float = 3.0
## O corte 1 dá o passo com o pé esquerdo e deixa o direito plantado até a continuação.
const STEP_MIN_METERS: float = 0.2
const PLANTED_MAX_SLIDE: float = 0.03
const GROUND_BONES: Array[StringName] = [&"ball_l", &"ball_r"]
const GROUNDED_TOLERANCE: float = 0.03
## Pernas do andar armado: as mesmas do clipe sem armas, então o pé não patina mais que antes.
const LEG_BONES: Array[StringName] = [&"thigh_l", &"calf_l", &"thigh_r", &"calf_r"]
const CALF_BONES: Array[StringName] = [&"calf_l", &"calf_r"]
## A05 (14/12, dae6e459): the armed run folds the knee of the foot that is up and behind the hips
## by up to this much more (KICK_DEGREES of tools_src/build_melee_animations.py); the thighs stay
## the unarmed clip's. Number of Claude, the owner did not choose it.
const RUN_HEEL_KICK_DEGREES: float = 35.0
const UNARMED_BY_ARMED: Dictionary[StringName, StringName] = {
	&"melee/Run_Armed": &"ual1/Jog_Fwd",
}
## O passo de escudo é tocado no ritmo do andar e do trote (PlayerController): o pé plantado tem
## de correr a estas velocidades no clipe (m/s), senão patina.
## Golpe levado: o tronco vai para trás pelo menos isto além da guarda (o susto antigo mal se via).
const HIT_THROWN_BACK_DEGREES: float = 20.0
const HIT_CLIP: StringName = &"melee/Hit"
## Bloqueio andando e correndo: a pose parada de cada um. Andando, o broquel seguia o giro do
## peito da passada e ia para o lado (0,28 m da pose parada andando e 0,43 m correndo; item A21).
const STANDING_BY_MOVING_BLOCK: Dictionary[StringName, StringName] = {
	&"melee/Block_Walk": &"melee/Blocking",
	&"melee/Block_Run": &"melee/Blocking",
	&"melee/Block_Walk_Shield_2H": &"melee/Block_Shield_2H",
	&"melee/Block_Run_Shield_2H": &"melee/Block_Shield_2H",
}
## Quanto a mão do broquel pode sair do lugar da pose parada, medida a partir do peito (m).
## Correndo o peito ainda sobe, desce e balança de lado com a passada. Números do Claude, dono não
## escolheu.
const MOVING_BLOCK_MAX_DRIFT: Dictionary[StringName, float] = {
	&"melee/Block_Walk": 0.1,
	&"melee/Block_Run": 0.15,
	&"melee/Block_Walk_Shield_2H": 0.1,
	&"melee/Block_Run_Shield_2H": 0.15,
}
const SHIELD_WALK_SPEED: float = 1.03
const STEP_SPEED_TOLERANCE: float = 0.12
const PLANTED_HEIGHT: float = 0.02
const STEP_SAMPLE_SECONDS: float = 1.0 / 120.0

var _skeleton: Skeleton3D
var _player: AnimationPlayer


func before_each() -> void:
	var holder: Node3D = Node3D.new()
	var body: Node3D = CHARACTER_SCENE.instantiate()

	_player = AnimationPlayer.new()
	body.name = &"Body"
	holder.add_child(body)
	holder.add_child(_player)
	add_child_autofree(holder)
	_player.root_node = NodePath("../Body")
	_player.add_animation_library(&"melee", MELEE_LIBRARY)
	_player.add_animation_library(&"links", MeleePoser.LINKS_LIBRARY)
	_player.add_animation_library(&"twin_flow", MeleePoser.TWIN_FLOW_LIBRARY)
	_player.add_animation_library(&"twin_solo", MeleePoser.TWIN_SOLO_LIBRARY)
	_player.add_animation_library(&"combat", COMBAT_LIBRARY)
	_player.add_animation_library(&"ual1", UAL1_LIBRARY)
	_skeleton = body.find_children("*", "Skeleton3D", true, false)[0]


func test_the_fighter_times_are_the_clip_times(
	cut: UnarmedFighter.Move = use_parameters(CUTS)
) -> void:
	var length: float = _clip_of(cut).length

	assert_almost_eq(UnarmedFighter.LENGTH_SECONDS_BY_MOVE[cut], length, SAMPLE_SECONDS)
	assert_lt(UnarmedFighter.STRIKE_SECONDS_BY_MOVE[cut], UnarmedFighter.CHAIN_SECONDS_BY_MOVE[cut])
	assert_lt(UnarmedFighter.CHAIN_SECONDS_BY_MOVE[cut], length)


func test_the_buckler_stays_at_the_chest(clip: StringName = use_parameters(SHIELD_CLIPS)) -> void:
	var farthest: float = 0.0

	for seconds in _moments_of(clip):
		_pose(clip, seconds)
		farthest = maxf(
			farthest, _bone_origin(WeaponHands.OFF_BONE).distance_to(_bone_origin(CHEST_BONE))
		)

	assert_lt(farthest, SHIELD_MAX_FROM_CHEST, "%s: buckler hand to chest" % clip)


func test_the_guard_stands_low_on_bent_knees() -> void:
	var hips: int = _skeleton.find_bone(HIPS_BONE)
	var rest_height: float = _skeleton.get_bone_global_rest(hips).origin.y

	_pose(GUARD_CLIP, 0.0)

	assert_lt(_bone_origin(HIPS_BONE).y, rest_height - GUARD_HIP_DROP)
	assert_almost_eq(_lowest_foot_lift(), 0.0, GROUNDED_TOLERANCE, "both feet on the ground")


func test_the_whole_body_cuts(cut: UnarmedFighter.Move = use_parameters(CUTS)) -> void:
	var clip: StringName = UnarmedFighter.ANIMATION_BY_MOVE[cut]
	var hips: int = _skeleton.find_bone(HIPS_BONE)
	var rest_height: float = _skeleton.get_bone_global_rest(hips).origin.y
	var lowest_hips: float = INF
	var turns: Array[float] = []

	for seconds in _moments_of(clip):
		_pose(clip, seconds)
		lowest_hips = minf(lowest_hips, _bone_origin(HIPS_BONE).y)
		turns.append(_shoulder_turn_degrees())
		assert_almost_eq(
			_lowest_foot_lift(), 0.0, GROUNDED_TOLERANCE, "%.2f s: a foot down" % seconds
		)
		assert_gt(_blade_tip().y, BLADE_TIP_MIN_HEIGHT, "%.2f s: blade above ground" % seconds)

	assert_lt(lowest_hips, rest_height - CUT_HIP_DROP, "the hips sink into the cut")
	assert_gt(turns.max() - turns.min(), CUT_SHOULDER_SWEEP_DEGREES, "the trunk turns through it")


func test_the_blade_is_out_in_front_at_the_strike(
	cut: UnarmedFighter.Move = use_parameters(CUTS)
) -> void:
	_pose(UnarmedFighter.ANIMATION_BY_MOVE[cut], UnarmedFighter.STRIKE_SECONDS_BY_MOVE[cut])

	assert_gt(_blade_direction().z, STRIKE_BLADE_MIN_FORWARD, "blade points at the target")
	assert_gt(_blade_tip().z, STRIKE_TIP_MIN_FORWARD, "tip ahead of the body")


## The rising cut ends with the body already up: it has no lunge to rise from.
func test_the_follow_through_rises_from_the_lunge_still_far_from_the_guard(
	cut: UnarmedFighter.Move = use_parameters(LUNGING_CUTS)
) -> void:
	var clip: StringName = UnarmedFighter.ANIMATION_BY_MOVE[cut]
	var chain_seconds: float = UnarmedFighter.CHAIN_SECONDS_BY_MOVE[cut]
	var guard_tip: Vector3
	var sunk_hips: float
	var middle_hips: float
	var sunk_seconds: float = UnarmedFighter.STRIKE_SECONDS_BY_MOVE[cut] + SUNK_SECONDS

	_pose(GUARD_CLIP, 0.0)
	guard_tip = _blade_tip()
	_pose(clip, sunk_seconds)
	sunk_hips = _bone_origin(HIPS_BONE).y
	_pose(clip, (sunk_seconds + chain_seconds) * 0.5)
	middle_hips = _bone_origin(HIPS_BONE).y
	_pose(clip, chain_seconds)

	assert_gt(_blade_tip().distance_to(guard_tip), HELD_TIP_MIN_FROM_GUARD, "a pose of its own")
	assert_gt(middle_hips, sunk_hips, "already rising halfway")
	assert_gt(_bone_origin(HIPS_BONE).y - sunk_hips, RISE_MIN_METERS, "risen, not frozen")


func test_each_cut_starts_where_the_last_one_stopped(
	chain: Array = use_parameters(
		FighterMoves.CHAIN_BY_MOVESET.values() + FighterMoves.GREAT_CHAIN_BY_MOVESET.values()
	)
) -> void:
	for step in chain.size() - 1:
		var before: UnarmedFighter.Move = chain[step]
		var cut: UnarmedFighter.Move = chain[step + 1]
		var chain_seconds: float = UnarmedFighter.CHAIN_SECONDS_BY_MOVE[before]
		var apart: float = _degrees_apart(_clip_of(cut), 0.0, _clip_of(before), chain_seconds)
		var names: Array = [UnarmedFighter.Move.find_key(before), UnarmedFighter.Move.find_key(cut)]

		assert_lt(apart, POSE_TOLERANCE_DEGREES, "%s -> %s" % names)


func test_every_blade_move_lasts_as_long_as_its_clip(
	move: UnarmedFighter.Move = use_parameters(FighterMoves.SLASH_MOVES.keys())
) -> void:
	assert_almost_eq(
		UnarmedFighter.LENGTH_SECONDS_BY_MOVE[move], _clip_of(move).length, SAMPLE_SECONDS
	)


func test_every_cut_ends_back_in_the_guard(cut: UnarmedFighter.Move = use_parameters(CUTS)) -> void:
	var clip: Animation = _clip_of(cut)
	var guard: Animation = MELEE_LIBRARY.get_animation(&"Sword_Idle")

	assert_lt(_degrees_apart(clip, clip.length, guard, 0.0), POSE_TOLERANCE_DEGREES)


func test_the_first_cut_steps_in_on_a_planted_back_foot() -> void:
	var clip: StringName = UnarmedFighter.ANIMATION_BY_MOVE[UnarmedFighter.Move.SLASH_DIAGONAL]
	var chain_seconds: float = UnarmedFighter.CHAIN_SECONDS_BY_MOVE[
		UnarmedFighter.Move.SLASH_DIAGONAL
	]
	var front_start: Vector3
	var back_start: Vector3

	_pose(clip, 0.0)
	front_start = _bone_origin(&"ball_l")
	back_start = _bone_origin(&"ball_r")
	_pose(clip, chain_seconds)

	assert_gt(_bone_origin(&"ball_l").z - front_start.z, STEP_MIN_METERS, "front foot steps in")
	assert_lt(_bone_origin(&"ball_r").distance_to(back_start), PLANTED_MAX_SLIDE, "back foot stays")


func test_the_bandit_cut_strikes_as_his_warning_ends() -> void:
	var warning: float = CreatureStats.WINDUP_BY_SPECIES[Creature.Species.BANDIT]

	_pose(BanditModel.CLIP_SOURCES[&"Attack"], warning)

	assert_gt(_blade_direction().z, STRIKE_BLADE_MIN_FORWARD, "blade points at the target")
	assert_gt(_blade_tip().z, STRIKE_TIP_MIN_FORWARD, "tip ahead of the body")
	_pose(BanditModel.CLIP_SOURCES[&"Attack"], warning * 0.5)
	assert_lt(_blade_tip().z, 0.0, "half way through the warning the blade is still cocked behind")


## A armadura viva veste o mesmo corte com um aviso mais longo: o clipe vai mais devagar.
func test_the_living_armor_cut_strikes_as_its_warning_ends() -> void:
	var armor: Creature.Species = Creature.Species.LIVING_ARMOR
	var pace: float = CreatureStats.ATTACK_PACE_BY_SPECIES[armor]
	var warning: float = CreatureStats.WINDUP_BY_SPECIES[armor] * pace

	_pose(LivingArmorModel.CLIP_SOURCES[&"Attack"], warning)
	assert_gt(_blade_direction().z, STRIKE_BLADE_MIN_FORWARD, "blade points at the target")
	assert_gt(_blade_tip().z, STRIKE_TIP_MIN_FORWARD, "tip ahead of the body")

	_pose(LivingArmorModel.CLIP_SOURCES[&"Attack"], warning * 0.5)
	assert_lt(_blade_tip().z, 0.0, "half way through the warning the blade is still cocked behind")


## Clipe de uma vez que fica em laço nunca avisa que acabou, e o bandido fica preso nele.
func test_the_clips_the_bandit_plays_once_do_not_loop(
	clip: StringName = use_parameters([&"Attack", &"Hit", &"Block"])
) -> void:
	var source: PackedStringArray = String(BanditModel.CLIP_SOURCES[clip]).split("/")
	var animation: Animation = BanditModel.LIBRARIES[StringName(source[0])].get_animation(source[1])

	assert_eq(animation.loop_mode, Animation.LOOP_NONE, "%s ends" % clip)


func test_a_blow_taken_throws_the_trunk_back() -> void:
	_pose(GUARD_CLIP, 0.0)

	var guard_lean: float = _trunk_lean_degrees()
	var leans: Array = _moments_of(HIT_CLIP).map(
		func(seconds: float) -> float:
			_pose(HIT_CLIP, seconds)

			return _trunk_lean_degrees()
	)

	assert_gt(guard_lean - leans.min(), HIT_THROWN_BACK_DEGREES, "the trunk is thrown back")


func test_the_shield_guard_covers_chest_and_chin_on_bent_knees() -> void:
	var guard_hips: float
	var hand: Vector3

	_pose(GUARD_CLIP, 0.0)
	guard_hips = _bone_origin(HIPS_BONE).y
	_pose(BLOCK_CLIP, 0.0)
	hand = _bone_origin(WeaponHands.OFF_BONE)

	assert_gt(hand.z, _bone_origin(CHEST_BONE).z + 0.2, "buckler out in front of the chest")
	assert_gt(hand.y, _bone_origin(CHEST_BONE).y, "above the base of the chest")
	assert_lt(hand.y, _bone_origin(&"Head").y, "below the eyes")
	assert_lt(_bone_origin(HIPS_BONE).y, guard_hips - 0.03, "lower than the guard")
	assert_lt(_blade_tip().y, _bone_origin(CHEST_BONE).y, "sword drawn back low")


func test_the_buckler_held_up_on_the_move_stays_where_the_standing_block_has_it(
	moving: StringName = use_parameters(STANDING_BY_MOVING_BLOCK.keys())
) -> void:
	var standing: Vector3
	var farthest: float = 0.0

	_pose(STANDING_BY_MOVING_BLOCK[moving], 0.0)
	standing = _bone_origin(WeaponHands.OFF_BONE) - _bone_origin(CHEST_BONE)

	for seconds in _moments_of(moving):
		_pose(moving, seconds)
		farthest = maxf(
			farthest,
			(_bone_origin(WeaponHands.OFF_BONE) - _bone_origin(CHEST_BONE)).distance_to(standing)
		)

	assert_lt(
		farthest, MOVING_BLOCK_MAX_DRIFT[moving], "%s: buckler hand off the standing block" % moving
	)


func test_the_armed_run_keeps_the_legs_of_the_unarmed_one(
	armed: StringName = use_parameters(UNARMED_BY_ARMED.keys())
) -> void:
	var unarmed: StringName = UNARMED_BY_ARMED[armed]

	for seconds: float in [0.0, 0.2, 0.4, 0.6]:
		var armed_turns: Array[Quaternion] = _turns_at(armed, seconds)
		var unarmed_turns: Array[Quaternion] = _turns_at(unarmed, seconds)

		for index in LEG_BONES.size():
			var apart: float = rad_to_deg(armed_turns[index].angle_to(unarmed_turns[index]))
			var allowed: float = RUN_HEEL_KICK_DEGREES if LEG_BONES[index] in CALF_BONES else 0.0

			assert_lt(apart, allowed + 1.0, "%s at %.1f s" % [LEG_BONES[index], seconds])


func test_the_shield_step_walks_at_the_speed_the_game_plays_it() -> void:
	# As pernas são as do andar e as da corrida de sempre (o passo agachado foi embora).
	var walk_speed: float = _planted_foot_speed(&"melee/Block_Walk")
	var run_seconds: float = _player.get_animation(&"melee/Block_Run").length
	var armed_run_seconds: float = _player.get_animation(&"melee/Run_Armed").length

	assert_almost_eq(walk_speed, SHIELD_WALK_SPEED, SHIELD_WALK_SPEED * STEP_SPEED_TOLERANCE)
	# A corrida tem poucos quadros por passada: mede pela duração, igual à corrida armada.
	assert_almost_eq(run_seconds, armed_run_seconds, 0.02, "the run")


func _clip_of(move: UnarmedFighter.Move) -> Animation:
	return _player.get_animation(UnarmedFighter.ANIMATION_BY_MOVE[move])


func _moments_of(clip: StringName) -> Array[float]:
	var moments: Array[float] = []
	var frames: int = int(_player.get_animation(clip).length / SAMPLE_SECONDS)

	for frame in frames + 1:
		moments.append(frame * SAMPLE_SECONDS)

	return moments


func _pose(clip: StringName, seconds: float) -> void:
	_player.play(clip)
	_player.seek(seconds, true)


func _turns_at(clip: StringName, seconds: float) -> Array[Quaternion]:
	var turns: Array[Quaternion] = []

	_pose(clip, seconds)

	for bone in LEG_BONES:
		turns.append(_skeleton.get_bone_pose_rotation(_skeleton.find_bone(bone)))

	return turns


## Maior diferença de giro, osso a osso, entre dois clipes em dois instantes (graus).
func _degrees_apart(
	clip: Animation, seconds: float, other: Animation, other_seconds: float
) -> float:
	var largest: float = 0.0

	for track in clip.get_track_count():
		var other_track: int = other.find_track(
			clip.track_get_path(track), Animation.TYPE_ROTATION_3D
		)

		if clip.track_get_type(track) != Animation.TYPE_ROTATION_3D or other_track == -1:
			continue

		var turn: Quaternion = clip.rotation_track_interpolate(track, seconds)
		var other_turn: Quaternion = other.rotation_track_interpolate(other_track, other_seconds)

		largest = maxf(largest, rad_to_deg(turn.angle_to(other_turn)))

	return largest


## Para onde a linha dos ombros aponta, vista de cima (graus).
func _shoulder_turn_degrees() -> float:
	var line: Vector3 = _bone_origin(&"upperarm_l") - _bone_origin(&"upperarm_r")

	return rad_to_deg(atan2(line.z, line.x))


## Velocidade mediana (m/s) com que o pé esquerdo, plantado, corre para trás no clipe.
func _planted_foot_speed(clip: StringName) -> float:
	var spots: Array[Vector3] = []
	var speeds: Array[float] = []
	var floor_height: float = INF

	for sample in int(_player.get_animation(clip).length / STEP_SAMPLE_SECONDS):
		_pose(clip, sample * STEP_SAMPLE_SECONDS)
		spots.append(_bone_origin(&"ball_l"))
		floor_height = minf(floor_height, spots[-1].y)

	for index in spots.size() - 1:
		if maxf(spots[index].y, spots[index + 1].y) < floor_height + PLANTED_HEIGHT:
			speeds.append((spots[index].z - spots[index + 1].z) / STEP_SAMPLE_SECONDS)

	speeds.sort()

	return speeds[speeds.size() / 2]


## A lâmina sai do osso da mão pela pegada da espada (WeaponHands.MAIN_GRIP_BASIS, +Y da arma).
func _blade_direction() -> Vector3:
	var hand: Transform3D = _skeleton.get_bone_global_pose(
		_skeleton.find_bone(WeaponHands.MAIN_BONE)
	)

	return (hand.basis * WeaponHands.MAIN_GRIP_BASIS * Vector3.UP).normalized()


func _blade_tip() -> Vector3:
	return _bone_origin(WeaponHands.MAIN_BONE) + _blade_direction() * BLADE_LENGTH


func _bone_origin(bone: StringName) -> Vector3:
	return _skeleton.get_bone_global_pose(_skeleton.find_bone(bone)).origin


func _lowest_foot_lift() -> float:
	var lowest: float = INF

	for bone in GROUND_BONES:
		var index: int = _skeleton.find_bone(bone)
		var rest_height: float = _skeleton.get_bone_global_rest(index).origin.y

		lowest = minf(lowest, _skeleton.get_bone_global_pose(index).origin.y - rest_height)

	return lowest


## Quanto o tronco (quadril ao peito) pende para a frente, em graus; negativo para trás.
func _trunk_lean_degrees() -> float:
	var trunk: Vector3 = _bone_origin(CHEST_BONE) - _bone_origin(HIPS_BONE)

	return rad_to_deg(atan2(trunk.z, trunk.y))
