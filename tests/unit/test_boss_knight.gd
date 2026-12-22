extends GutTest
## O corpo do Cavaleiro renegado (KnightModel): um clipe para cada golpe do BossCatalog, do tamanho
## que os tempos pedem, a espada na mão, a lâmina que alcança na hora do acerto e o poder azul
## das placas, mais forte na fase 2.

const MODEL: PackedScene = preload("res://features/floor/knight_model.tscn")
const BOSS_CLIPS: Array[StringName] = [&"Waiting", &"Rise", &"Vow", &"Broken", &"Death"]
## A ponta da lâmina chega ao menos a isto do meio do corpo em cada acerto (m, no tamanho do herói).
const LEAST_REACH: float = 1.0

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
	var tip: Node3D = _model.find_child(WeaponHands.BLADE_TIP_MARKER, true, false)

	for move: StringName in moves:
		_player.play(move)

		for strike: Vector4 in moves[move]["strikes"]:
			_player.seek(strike.x, true)
			_model._body.get_node(CharacterModel.SKELETON_PATH).force_update_all_bone_transforms()
			assert_gt(
				Vector2(tip.global_position.x, tip.global_position.z).length(),
				LEAST_REACH,
				"%s at %.2f s" % [move, strike.x]
			)


func test_the_second_phase_lights_him_up() -> void:
	var is_furious: Callable = func(wisps: PowerWisps) -> bool:
		return wisps.power == PowerWisps.FURY

	assert_false(_model.is_kindled())
	assert_lt(_model._eyes.emission_energy_multiplier, KnightModel.KINDLED_GLOW)
	assert_false(_wisps().any(is_furious))
	_model.kindle()

	assert_true(_model.is_kindled())
	assert_eq(_model._eyes.emission_energy_multiplier, KnightModel.KINDLED_GLOW)
	assert_true(_wisps().all(is_furious), "the plates and the blade burn with him")


func test_he_glows_blue_from_the_start() -> void:
	var eyes: StandardMaterial3D = _model._eyes

	assert_eq(eyes.resource_name, KnightModel.EYES_MATERIAL)
	assert_true(eyes.emission_enabled)
	assert_gt(eyes.emission.b, eyes.emission.r, "blue")
	assert_eq(_wisps().size(), 4, "power on the visor, both shoulders and the blade")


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


func _wisps() -> Array[Node]:
	return _model.find_children("*", "PowerWisps", true, false)
