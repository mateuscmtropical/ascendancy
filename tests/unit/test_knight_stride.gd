extends GutTest
## A velocidade do chefe vem do mundo. A bota de apoio precisa devolver a mesma
## distância nos clipes de cada arma, mesmo com a escala do chefe e em marcha ré.

const MODEL: PackedScene = preload("res://features/floor/knight_model.tscn")
const BOOTS: Array[StringName] = [&"ball_l", &"ball_r"]
const SAMPLES: int = 120

var _model: KnightModel
var _player: AnimationPlayer
var _skeleton: Skeleton3D


func before_each() -> void:
	_model = MODEL.instantiate()
	add_child_autofree(_model)
	_model.scale = Vector3.ONE * BossCatalog.of(&"boss_2")["size"]
	_player = _model.get_node(^"AnimationPlayer")
	_skeleton = _model._body.get_node(CharacterModel.SKELETON_PATH)


func test_each_boot_rolls_in_place_through_support(
	weapon: StringName = use_parameters([KnightArms.DAGGERS, KnightArms.SWORD])
) -> void:
	var speeds: Vector2 = BossCatalog.of(&"boss_2")["speed"]

	_model.arm(weapon)
	_check_support(&"Idle", 0.0, 1.0)
	_check_support(&"Walk", speeds.x, 0.58)
	_check_support(&"Run", speeds.y, 0.33)


func _check_support(clip: StringName, speed: float, share: float) -> void:
	var rate: float = CreatureStride.playback_speed("knight_model", clip, speed, _model.scale.x)
	var duration: float = _player.get_animation(clip).length
	var start: Vector3
	var drift: float = 0.0
	var highest: float = 0.0

	_player.play(clip, 0.0)
	for side in BOOTS.size():
		var bone: int = _skeleton.find_bone(BOOTS[side])

		for sample in int(share * SAMPLES) + 1:
			var time: float = duration * sample / SAMPLES
			var phase: float = fmod(time + side * duration * 0.5, duration)
			var ball: Vector3

			_player.seek(phase, true)
			ball = _skeleton.global_transform * _skeleton.get_bone_global_pose(bone).origin
			ball.z += time * speed / rate
			if sample == 0:
				start = ball
			drift = maxf(drift, ball.distance_to(start))
			highest = maxf(highest, absf(ball.y))

	assert_lt(drift, 0.006, "%s, deslocamento em metros" % clip)
	assert_lt(highest, 0.03, "%s, apoio da bota" % clip)


func test_the_knight_turns_the_stride_all_the_way_across_the_ring() -> void:
	var boss: Boss = Boss.new(&"boss_2")
	var feet: CreatureFeet

	boss.ground = func(_x: float, _z: float) -> float: return 0.0
	add_child_autofree(boss)
	boss.set_physics_process(false)
	feet = CreatureFeet.new(boss)
	boss.global_position += boss.global_basis.x * 0.04
	feet.walk(1.0 / 60.0, 2.4)
	assert_almost_eq(feet._stride._wanted, PI * 0.5, 0.001)

	feet.plant()
	feet.follow(1.0 / 60.0, 0.1)
	assert_true(feet._feet._arrives_on_one_foot)
