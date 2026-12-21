extends GutTest
## O corpo do Cavaleiro renegado (KnightModel): um clipe para cada golpe do BossCatalog, do tamanho
## que os tempos pedem, a espada na mão, a lâmina que alcança na hora do acerto e o fogo da fase 2.

const MODEL: PackedScene = preload("res://features/floor/knight_model.tscn")
const BOSS_CLIPS: Array[StringName] = [&"Waiting", &"Rise", &"Vow", &"Broken", &"Death"]
## A ponta da lâmina chega ao menos a isto do meio do corpo em cada acerto (m, no tamanho do herói).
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

		assert_true(_player.has_animation(move), move)
		assert_gt(_player.get_animation(move).length, last_strike + 0.3, "%s lands inside" % move)
		assert_lte(
			_player.get_animation(move).length,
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
		var weapon: StringName = BossCatalog.of(&"boss_2")["arms"][moves[move]["phases"][0]]

		_model.arm(weapon)
		_player.play(move)

		for strike: Vector4 in moves[move]["strikes"]:
			_player.seek(strike.x, true)
			_model._body.get_node(CharacterModel.SKELETON_PATH).force_update_all_bone_transforms()
			assert_gt(
				_model.arms().tips().map(_reach_of).max(),
				LEAST_REACH[weapon],
				"%s at %.2f s" % [move, strike.x]
			)


func test_he_starts_with_two_daggers_and_the_sword_on_his_back() -> void:
	assert_eq(_model.arms().in_hand, KnightArms.DAGGERS)
	assert_eq(_model.arms().tips().size(), 2)
	assert_eq(_player.get_animation(&"Idle"), KnightModel.MOVES.get_animation(&"Dagger_Idle"))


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
	assert_eq(_player.get_animation(&"Idle"), KnightModel.MELEE.get_animation(&"Guard_Heavy_2H"))


func test_the_last_phase_lights_him_up() -> void:
	assert_false(_model.is_kindled())
	assert_lt(_model._runes.emission_energy_multiplier, KnightModel.KINDLED_GLOW)
	_model.kindle()

	assert_true(_model.is_kindled())
	assert_eq(_model._runes.emission_energy_multiplier, KnightModel.KINDLED_GLOW)


func test_the_prize_is_the_sword_he_fights_with() -> void:
	assert_eq(ItemCatalog.info(&"oathbreaker")["model"], KnightModel.SWORD.resource_path)


func _reach_of(tip: Node3D) -> float:
	return Vector2(tip.global_position.x, tip.global_position.z).length()
