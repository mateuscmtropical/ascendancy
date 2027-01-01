extends GutTest
## A espada do Cavaleiro (1,415 m da pegada à ponta, a lâmina de verdade) não afunda no chão: num
## golpe ou num passo a ponta pode raspar, e só onde ele a finca de propósito entra uns
## centímetros. Regressão de 22/12: a arte alongou a espada depois de os clipes assados com 1,17 m,
## e a ponta entrava até 48 cm no golpe rasteiro dele e 41 cm no corte de corrida do herói.

const WEAPON: String = "espada_renegada"
const SAMPLE_SECONDS: float = 1.0 / 60.0
## Até onde a ponta desce (m, no tamanho do herói): raspando, e fincada.
const SCRAPE: float = -0.03
const PLANTED: float = -0.1
## Onde ele crava a lâmina, se apoia nela ou cai sobre ela. Nos golpes que acabam no chão, também.
const PLANTED_CLIPS: Array[StringName] = [
	&"Waiting",
	&"Rise",
	&"Vow",
	&"Broken",
	&"Winded",
	&"Death",
	&"held_overhead",
	&"broken_vow",
	&"falling_judgement",
	&"drawn_judgement",
	&"storm_onset",
	&"storm_fall",
	&"storm_step",
]
## Onde ele a enterra: até quanto (m).
const DRIVEN: Dictionary[StringName, float] = {&"storm_snare": -0.45, &"storm_verdict": -0.33}
const KNIGHT_POSES: Array[StringName] = [
	&"Waiting", &"Rise", &"Vow", &"Broken", &"Winded", &"Death", &"Idle", &"Walk", &"Run"
]
const KNIGHT_SCENE: PackedScene = preload("res://features/floor/knight_model.tscn")
const KNIGHT: StringName = &"boss_2"
const HOLDS: Dictionary[WeaponPoses.Hold, MovesetBlows.Grip] = {
	WeaponPoses.Hold.SHIELD: MovesetBlows.Grip.ONE_HAND,
	WeaponPoses.Hold.FREE: MovesetBlows.Grip.ONE_HAND,
	WeaponPoses.Hold.TWO_HAND: MovesetBlows.Grip.TWO_HANDS,
}
const STEPS: Array[StringName] = [&"ual1/Idle", &"ual1/Walk", &"ual1/Jog_Fwd", &"ual1/Sprint"]

var _blade_length: float


func before_all() -> void:
	var sword: Node3D = (load(WeaponHands.WEAPON_PATH % WEAPON) as PackedScene).instantiate()
	var tip: Node3D = sword.find_child(WeaponHands.BLADE_TIP_MARKER, true, false)
	var grip: Node3D = sword.find_child(WeaponHands.GRIP_MARKER, true, false)

	_blade_length = tip.position.y - grip.position.y
	sword.free()
	assert_gt(_blade_length, 1.2, "the real blade")


func test_the_knights_blade_stays_above_the_floor() -> void:
	var model: KnightModel = KNIGHT_SCENE.instantiate()
	var clips: Array = KNIGHT_POSES.duplicate()

	add_child_autofree(model)

	for library in KnightModel.SOURCES:
		clips.append_array(
			Array(library.get_animation_list()).filter(
				func(clip: StringName) -> bool: return KnightMoves.MOVES.has(_move_of(clip))
			)
		)

	for clip: StringName in clips:
		_assert_above(
			clip,
			_knight_lowest(model, clip),
			DRIVEN.get(clip, PLANTED if _is_planted(clip) else SCRAPE)
		)


func test_the_heros_blade_stays_above_the_floor(
	hold: WeaponPoses.Hold = use_parameters(HOLDS.keys())
) -> void:
	var poser: MeleePoser = MeleePoser.new()

	add_child_autofree(poser)

	for clip: StringName in _hero_clips(hold):
		_assert_above(clip, _hero_lowest(poser, clip), SCRAPE)


func _assert_above(clip: StringName, lowest: Vector2, least: float) -> void:
	assert_gt(lowest.x, least, "FLOOR %s: tip at %.2f m, %.2f s" % [clip, lowest.x, lowest.y])


## Ligado a um golpe que acaba com a ponta no chão, ele começa arrancando-a de lá.
func _is_planted(clip: StringName) -> bool:
	return (
		PLANTED_CLIPS.has(_move_of(clip))
		or PLANTED_CLIPS.has(StringName(String(clip).get_slice("_from_", 1)))
	)


## O golpe de um clipe de ligação ("low_reap_from_cross_cuts") é o que vem.
func _move_of(clip: StringName) -> StringName:
	return StringName(String(clip).get_slice("_from_", 0))


## O mais baixo da ponta no clipe e quando (m, s), com a espada na mão; sem ela, longe do chão.
func _knight_lowest(model: KnightModel, clip: StringName) -> Vector2:
	var player: AnimationPlayer = model.get_node(^"AnimationPlayer")
	var skeleton: Skeleton3D = model._body.get_node(CharacterModel.SKELETON_PATH)

	model.arm(KnightMoves.MOVES.get(_move_of(clip), {}).get("with", KnightArms.SWORD))
	player.play(clip)

	return _lowest(
		player.get_animation(clip).length,
		func(seconds: float) -> float:
			player.seek(seconds, true)
			model._process(0.0)
			skeleton.force_update_all_bone_transforms()

			return (
				_tip_of(skeleton) + _risen(clip, seconds)
				if model.arms().in_hand == KnightArms.SWORD
				else INF
			)
	)


## How high the leap of the blow has him by then (m, at the size of the hero): in it he goes head
## over heels with the blade in his hands.
func _risen(clip: StringName, seconds: float) -> float:
	var move: Dictionary = KnightMoves.MOVES.get(clip, {})
	var steps: Array = move.get("steps", [])

	if move.has("flight"):
		return BossSteps.height_at(move["flight"], seconds) / BossCatalog.of(KNIGHT)["size"]

	for index in steps.size():
		var share: float = inverse_lerp(steps[index].x, steps[index].y, seconds)

		if share > 0.0 and share < 1.0:
			return sin(share * PI) * BossSteps.hop_of(move, index) / BossCatalog.of(KNIGHT)["size"]

	return 0.0


## A altura da ponta tirada do osso da mão: a arma presa a ele só o segue no quadro seguinte.
func _tip_of(skeleton: Skeleton3D) -> float:
	var hand: Transform3D = (
		skeleton.global_transform
		* skeleton.get_bone_global_pose(skeleton.find_bone(WeaponHands.MAIN_BONE))
	)
	var blade: Vector3 = hand.basis.orthonormalized() * WeaponHands.MAIN_GRIP_BASIS * Vector3.UP

	return (hand * WeaponHands.MAIN_GRIP_OFFSET + blade * _blade_length).y


func _hero_lowest(poser: MeleePoser, clip: StringName) -> Vector2:
	return _lowest(
		poser.length_of(clip),
		func(seconds: float) -> float:
			poser.pose(clip, seconds)

			return poser.blade_point(_blade_length).y
	)


func _lowest(length: float, height_at: Callable) -> Vector2:
	var heights: Array = range(int(length / SAMPLE_SECONDS) + 1).map(
		func(sample: int) -> float: return height_at.call(sample * SAMPLE_SECONDS)
	)

	return Vector2(heights.min(), heights.find(heights.min()) * SAMPLE_SECONDS)


## O que o herói toca com esta espada nesta pegada: os golpes do botão, o segurado, o da rolada, o
## da corrida, o mergulho, e a postura e os passos.
func _hero_clips(hold: WeaponPoses.Hold) -> Array:
	var grip: MovesetBlows.Grip = HOLDS[hold]
	var own: Dictionary = WeaponPoses.move_clips(hold, WEAPON)
	var moves: Array = MovesetBlows.CHAIN_BY_GRIP[grip][FighterMoves.Moveset.CUT].duplicate()

	moves.append(MovesetBlows.HEAVY_BY_GRIP[grip][FighterMoves.Moveset.CUT])
	moves.append(MovesetBlows.ROLL_BY_GRIP[grip][FighterMoves.Moveset.CUT])
	moves.append(MovesetBlows.RUNNING_BY_GRIP[grip][FighterMoves.Moveset.CUT])
	moves.append(FighterMoves.Move.SLASH_PLUNGE)

	return moves.map(_clip_of.bind(own)) + STEPS.map(_step_of.bind(hold))


func _clip_of(move: FighterMoves.Move, own: Dictionary) -> StringName:
	return own.get(move, FighterMoves.ANIMATION_BY_MOVE[move])


func _step_of(step: StringName, hold: WeaponPoses.Hold) -> StringName:
	return WeaponPoses.stance_clip(hold, step, WEAPON)
