extends GutTest
## O corpo do Cavaleiro renegado (KnightModel): um clipe para cada golpe do BossCatalog, do tamanho
## que os tempos pedem, a espada na mão, a lâmina que alcança na hora do acerto e o poder azul
## das placas, mais forte na fase 2.

const MODEL: PackedScene = preload("res://features/floor/knight_model.tscn")
const BOSS_CLIPS: Array[StringName] = [
	&"Waiting", &"Rise", &"Vow", &"Broken", &"Death", &"Winded", &"Dagger_Winded"
]
## A ponta da lâmina chega ao menos a isto do meio do corpo em cada acerto (m, no tamanho do herói).
## O antebraço não vira mais que isto entre dois quadros (o corte que nasceu com o punho do avesso
## no ramo da rolada, P45), e o corpo não pula mais que SEAM entre um clipe e o que ele emenda.
const MAX_TURN_DEGREES: float = 80.0
const SAMPLE_SECONDS: float = 1.0 / 60.0
const SEAM_DEGREES: float = 20.0
const SEAM_BONES: Array[String] = [
	"pelvis", "spine_03", "upperarm_r", "lowerarm_r", "hand_r", "lowerarm_l", "hand_l"
]
## O osso do antebraço passa ao menos a isto do eixo do tronco (m, no tamanho do herói): menos que
## isto é barriga. Medido em FOREARM_SHARES do osso, do cotovelo ao punho.
const LEAST_FROM_SPINE: float = 0.12
const FOREARM_SHARES: Array[float] = [0.0, 0.25, 0.5, 0.75]
const TRUNK_BONES: Array[String] = ["pelvis", "spine_01", "spine_02", "spine_03", "neck_01"]
## Wound up (s), how far apart (m) his feet stand and how high the toes of either may be.
const WOUND_UP: Dictionary[StringName, float] = {
	&"twin_fangs": 0.5,
	&"fang_flurry": 0.5,
	&"low_rake": 0.45,
	&"viper_lunge": 0.55,
	&"cross_cuts": 0.55,
}
const LEAST_STANCE: float = 0.6
const HIGHEST_TOES: float = 0.05
const LEAST_REACH: Dictionary[StringName, float] = {KnightArms.SWORD: 1.0, KnightArms.DAGGERS: 0.7}

var _model: KnightModel
var _player: AnimationPlayer


func before_each() -> void:
	_model = MODEL.instantiate()
	add_child_autofree(_model)
	_player = _model.get_node(^"AnimationPlayer")


func test_every_move_has_its_own_clip_as_long_as_the_move() -> void:
	var moves: Dictionary = BossCatalog.of(&"boss_2")["moves"]

	for move: StringName in moves:
		var last_strike: float = moves[move]["strikes"][-1].x
		var clip: StringName = KnightMoves.clip_of(move)

		assert_true(_player.has_animation(clip), move)
		assert_gt(_player.get_animation(clip).length, last_strike + 0.3, "%s lands inside" % move)
		assert_lte(
			_player.get_animation(clip).length,
			last_strike + moves[move]["recover"] + 0.5,
			"%s is back in guard when the opening ends" % move
		)


func test_he_has_the_poses_of_the_fight() -> void:
	for clip in BOSS_CLIPS:
		assert_true(_player.has_animation(clip), clip)

	assert_false(_player.has_animation(&"Hit"), "a blow never cuts his own")
	assert_almost_eq(_player.get_animation(&"Rise").length, Boss.RISE_SECONDS, 0.2)
	assert_almost_eq(_player.get_animation(&"Vow").length, Boss.VOW_SECONDS, 0.2)


func test_the_blade_reaches_out_when_each_blow_lands() -> void:
	var moves: Dictionary = BossCatalog.of(&"boss_2")["moves"]

	for move: StringName in moves:
		var weapon: StringName = moves[move].get("draws", moves[move]["with"])

		_model.arm(weapon)
		_player.play(KnightMoves.clip_of(move))

		for strike: Vector4 in moves[move]["strikes"]:
			_player.seek(strike.x, true)
			_model._body.get_node(CharacterModel.SKELETON_PATH).force_update_all_bone_transforms()
			assert_gt(
				_model.arms().tips().map(_reach_of).max(),
				LEAST_REACH[weapon],
				"%s at %.2f s" % [move, strike.x]
			)


func test_wound_up_he_stands_on_both_feet_apart() -> void:
	var skeleton: Skeleton3D = _model._body.get_node(CharacterModel.SKELETON_PATH)

	for move: StringName in WOUND_UP:
		var toes: Array[Vector3] = []

		_player.play(move)
		_player.seek(WOUND_UP[move], true)
		skeleton.force_update_all_bone_transforms()

		for bone: String in ["ball_l", "ball_r"]:
			toes.append(skeleton.global_transform * _bone_place(skeleton, bone))

		assert_gt(toes[0].distance_to(toes[1]), LEAST_STANCE, move)
		assert_lt(maxf(toes[0].y, toes[1].y), HIGHEST_TOES, move)


func test_he_starts_with_two_daggers_and_the_sword_on_his_back() -> void:
	assert_eq(_model.arms().in_hand, KnightArms.DAGGERS)
	assert_eq(_model.arms().tips().size(), 2)
	assert_eq(_player.get_animation(&"Idle"), KnightModel.STRIDE.get_animation(&"Dagger_Idle"))


func test_he_puts_the_daggers_away_and_draws_the_sword() -> void:
	var clip: Animation = _player.get_animation(KnightModel.DRAW_CLIP)

	assert_almost_eq(
		clip.length, BossCatalog.of(&"boss_2")["vows"][2]["seconds"], 0.1, "as long as the change"
	)
	_player.play(KnightModel.DRAW_CLIP)
	_player.seek(1.0, true)
	_model._process(0.0)
	assert_eq(_model.arms().in_hand, &"", "between the two")
	_player.seek(1.5, true)
	_model._process(0.0)

	assert_eq(_model.arms().in_hand, KnightArms.SWORD)
	assert_eq(_model.arms().tips().size(), 1)
	assert_eq(_player.current_animation, String(KnightModel.DRAW_CLIP), "the gesture goes on")
	assert_eq(_player.get_animation(&"Idle"), KnightModel.GREAT_SWORD.get_animation(&"Sword_Idle"))


func test_every_chain_starts_in_the_pose_the_blow_before_stopped_in() -> void:
	for before: StringName in KnightMoves.MOVES:
		for next: StringName in _followers_of(before):
			_assert_joined(before, next)


func test_the_forearms_never_snap() -> void:
	for clip in _library().get_animation_list():
		var animation: Animation = _library().get_animation(clip)

		assert_lt(_fastest_turn(animation, "lowerarm_r"), MAX_TURN_DEGREES, "%s, right" % clip)
		assert_lt(_fastest_turn(animation, "lowerarm_l"), MAX_TURN_DEGREES, "%s, left" % clip)


## Na estocada antiga o antebraço esquerdo entrava 18 cm na barriga para seguir o cabo.
func test_the_left_forearm_stays_out_of_the_belly_in_the_thrust() -> void:
	var skeleton: Skeleton3D = _model._body.get_node(CharacterModel.SKELETON_PATH)
	var clips: Array = Array(_library().get_animation_list()).filter(
		func(clip: StringName) -> bool: return clip.begins_with("lunging_thrust")
	)

	assert_gt(clips.size(), 1, "the thrust and what runs into it")
	_model.arm(KnightArms.SWORD)

	for clip: StringName in clips:
		assert_gt(_nearest_to_spine(clip, skeleton), LEAST_FROM_SPINE, clip)


func test_he_changes_weapons_within_a_blow() -> void:
	watch_signals(_model)
	_model.arm(KnightArms.SWORD)
	_player.play(&"drawn_fangs")
	_player.seek(0.1, true)
	_model._process(0.0)
	assert_eq(_model.arms().in_hand, KnightArms.SWORD)
	_player.seek(0.6, true)
	_model._process(0.0)

	assert_eq(_model.arms().in_hand, KnightArms.DAGGERS)
	assert_signal_emitted_with_parameters(_model, "drew", [KnightArms.DAGGERS])


## A luta que acaba no meio da troca o deixava de mãos vazias.
func test_a_change_cut_short_leaves_him_armed() -> void:
	_model.arm(KnightArms.SWORD)
	_player.play(&"drawn_fangs")
	_player.seek(0.4, true)
	_model._process(0.0)
	assert_eq(_model.arms().in_hand, &"", "between the two")

	_player.play(&"Idle")
	_model._process(0.0)

	assert_eq(_model.arms().in_hand, KnightArms.DAGGERS)


func test_the_last_phase_lights_him_up() -> void:
	var is_furious: Callable = func(wisps: PowerWisps) -> bool:
		return wisps.power == PowerWisps.FURY

	assert_false(_model.is_kindled())
	assert_lt(_model._eyes.emission_energy_multiplier, KnightModel.KINDLED_GLOW)
	assert_false(_wisps().any(is_furious))
	_model.kindle()

	assert_true(_model.is_kindled())
	assert_true(_model._rage.is_burning())
	assert_eq(_model._eyes.emission_energy_multiplier, KnightModel.KINDLED_GLOW)
	assert_true(_wisps().all(is_furious), "the plates and the blade burn with him")


# Dono, 23/12: "berserk deixe os efeitos azuis da armadura roxos. Com poder tipo fogo saindo dele".
func test_in_the_berserk_the_blue_turns_purple_and_fire_leaves_his_whole_body() -> void:
	var is_purple: Callable = func(wisps: PowerWisps) -> bool:
		return wisps.material_override == PowerWisps.FURY_MATERIAL
	var calm: int = _wisps().size()
	var other: KnightModel = MODEL.instantiate()

	add_child_autofree(other)
	_model.kindle()

	var body: MeshInstance3D = _model._body.find_child("Fire_spine_03", true, false).get_parent()
	var surface: int = PowerWisps.surface_of(body.mesh)

	assert_true(_wisps().all(is_purple))
	assert_eq(body.get_active_material(surface), PowerWisps.FURY_POWER)
	assert_gt(_model._eyes.emission.r, _model._eyes.emission.g, "purple")
	assert_gt(_model._eyes.emission.b, _model._eyes.emission.r, "purple")
	assert_eq(_wisps().size(), calm + 10, "chest, waist, arms and legs")
	assert_false(
		other.find_children("*", "PowerWisps", true, false).any(is_purple), "only he turns"
	)


func test_he_glows_blue_from_the_start() -> void:
	var eyes: StandardMaterial3D = _model._eyes

	assert_eq(eyes.resource_name, KnightModel.EYES_MATERIAL)
	assert_true(eyes.emission_enabled)
	assert_gt(eyes.emission.b, eyes.emission.r, "blue")
	assert_eq(_wisps().size(), 6, "power on the visor, both shoulders, the sword and both daggers")


# Regressão de 22/12: a malha só de sombra do corpo não tem material e cada nascimento dele dava
# erro de script.
func test_a_mesh_without_material_is_skipped() -> void:
	var bare: MeshInstance3D = MeshInstance3D.new()

	bare.mesh = ArrayMesh.new()
	bare.mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, BoxMesh.new().get_mesh_arrays())
	add_child_autofree(bare)

	assert_eq(_model._surface_of(bare, KnightModel.EYES_MATERIAL), -1)


func test_the_prize_is_the_sword_he_fights_with() -> void:
	assert_eq(ItemCatalog.info(&"oathbreaker")["model"], KnightModel.SWORD.resource_path)


## Every clip he can play, whichever file it came from.
func _library() -> AnimationLibrary:
	return _player.get_animation_library(&"")


func _reach_of(tip: Node3D) -> float:
	return Vector2(tip.global_position.x, tip.global_position.z).length()


## O mais perto que o antebraço esquerdo passa do eixo do tronco no clipe (m).
func _nearest_to_spine(clip: StringName, skeleton: Skeleton3D) -> float:
	var instants: Array = range(int(_player.get_animation(clip).length / SAMPLE_SECONDS))

	_player.play(clip)

	return instants.map(_forearm_from_spine.bind(skeleton)).min()


func _forearm_from_spine(sample: int, skeleton: Skeleton3D) -> float:
	var elbow: Vector3
	var wrist: Vector3
	var distances: Array

	_player.seek(sample * SAMPLE_SECONDS, true)
	skeleton.force_update_all_bone_transforms()
	elbow = _bone_place(skeleton, "lowerarm_l")
	wrist = _bone_place(skeleton, "hand_l")
	distances = FOREARM_SHARES.map(
		func(share: float) -> float: return _from_spine(elbow.lerp(wrist, share), skeleton)
	)

	return distances.min()


func _from_spine(point: Vector3, skeleton: Skeleton3D) -> float:
	var distances: Array = range(TRUNK_BONES.size() - 1).map(
		func(index: int) -> float:
			var low: Vector3 = _bone_place(skeleton, TRUNK_BONES[index])
			var high: Vector3 = _bone_place(skeleton, TRUNK_BONES[index + 1])

			return point.distance_to(Geometry3D.get_closest_point_to_segment(point, low, high))
	)

	return distances.min()


func _bone_place(skeleton: Skeleton3D, bone: String) -> Vector3:
	return skeleton.get_bone_global_pose(skeleton.find_bone(bone)).origin


## Tudo que emenda num golpe, em qualquer fase, e o fôlego perdido no fim da corrente. O que leva
## sempre ao mesmo golpe já acaba na pose dele, sem ligação (test_knight_storm_clips.gd).
func _followers_of(move: StringName) -> Array:
	var info: Dictionary = KnightMoves.MOVES[move]

	if info.has("leads"):
		return []

	var winded: Dictionary = BossCatalog.of(&"boss_2")["rage"]["winded"]
	var followers: Array = [winded[info.get("draws", info["with"])]]

	for options: Array in info.get("then", {}).values():
		followers.append_array(options)

	return followers


## O clipe de ligação sai de onde before parou e chega aonde next segue.
func _assert_joined(before: StringName, next: StringName) -> void:
	var library: AnimationLibrary = _library()
	var into: StringName = KnightMoves.clip_of(next)
	var out_of: StringName = KnightMoves.clip_of(before)
	var link: StringName = StringName("%s_from_%s" % [into, out_of])
	var info: Dictionary = KnightMoves.MOVES[before]
	var skipped: float = KnightMoves.MOVES.get(next, {}).get("link", 0.0)

	assert_true(library.has_animation(link), link)

	if not library.has_animation(link):
		return

	var length: float = library.get_animation(link).length
	var stop: float = info["strikes"][-1].x + info["carry"]

	assert_lt(_apart([out_of, stop], [link, 0.0]), SEAM_DEGREES, "%s starts" % link)
	assert_lt(_apart([link, length], [into, skipped + length]), SEAM_DEGREES, "%s ends" % link)


## O maior ângulo entre os ossos dos braços e do tronco em dois instantes ([clipe, segundos]).
func _apart(one: Array, other: Array) -> float:
	return SEAM_BONES.map(_angle_of.bind(one, other)).max()


func _angle_of(bone: String, one: Array, other: Array) -> float:
	return rad_to_deg(_turn_at(one, bone).angle_to(_turn_at(other, bone)))


func _turn_at(when: Array, bone: String) -> Quaternion:
	var animation: Animation = _library().get_animation(when[0])

	return animation.rotation_track_interpolate(_track_of(animation, bone), when[1])


func _fastest_turn(animation: Animation, bone: String) -> float:
	var samples: Array = range(int(animation.length / SAMPLE_SECONDS))

	return samples.map(_turn_after.bind(animation, _track_of(animation, bone))).max()


## Quanto o osso vira do quadro sample ao seguinte.
func _turn_after(sample: int, animation: Animation, track: int) -> float:
	var from: Quaternion = animation.rotation_track_interpolate(track, sample * SAMPLE_SECONDS)
	var to: Quaternion = animation.rotation_track_interpolate(track, (sample + 1) * SAMPLE_SECONDS)

	return rad_to_deg(from.angle_to(to))


func _track_of(animation: Animation, bone: String) -> int:
	for track in animation.get_track_count():
		var is_of_bone: bool = animation.track_get_path(track).get_concatenated_subnames() == bone

		if is_of_bone and animation.track_get_type(track) == Animation.TYPE_ROTATION_3D:
			return track

	return -1


func _wisps() -> Array[Node]:
	return _model.find_children("*", "PowerWisps", true, false)


## The trail of a dagger was 5 cm long and white: nobody saw the blow (owner, 2026-12-22).
func test_every_blade_leaves_a_wide_ribbon_of_his_power() -> void:
	var all: Array[Node] = _model.find_children("*", "BladeTrail", true, false)
	var trails: Array = all.filter(
		func(trail: BladeTrail) -> bool: return trail.inner_share == KnightArms.TRAIL_INNER_SHARE
	)

	assert_eq(trails.size(), 3, "the sword and the two daggers")
	assert_eq(all.size(), 6, "and the line each of them draws on the run")

	for trail: BladeTrail in trails:
		var blade: float = trail._base.global_position.distance_to(trail._tip.global_position)

		assert_gt(blade * (1.0 - trail.inner_share), 0.3, "metres of blade in the ribbon")
		assert_gt(trail.color.b, trail.color.r * 2.0, "blue")


func test_the_daggers_carry_the_power_of_the_sword() -> void:
	for tip: Node3D in _model.arms().tips():
		var dagger: Node = tip.get_parent()

		assert_eq(dagger.find_children("*", "PowerWisps", true, false).size(), 1)
