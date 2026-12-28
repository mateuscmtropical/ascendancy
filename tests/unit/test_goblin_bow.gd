extends GutTest
## O goblin arqueiro (Creature.is_archer) tem arco, aljava e flecha no lugar da cimitarra e do
## escudo, e a corda vem com a mão até o tiro sair.

const STEP: float = 1.0 / 60.0

var _prey: Node3D
var _archer: Creature
var _bow: GoblinBow


func before_each() -> void:
	_prey = Node3D.new()
	add_child_autofree(_prey)
	_archer = _spawn(true)
	_bow = _archer.find_children("*", "GoblinBow", true, false)[0]


func test_only_the_archer_trades_blade_and_shield_for_a_bow() -> void:
	var warrior: Creature = _spawn(false)

	assert_eq(warrior.find_children("*", "GoblinBow", true, false).size(), 0)
	assert_lt(_corners(_archer), _corners(warrior), "a cimitarra e o escudo saem da malha")


func test_the_string_follows_the_hand_until_the_shot_leaves() -> void:
	await _step_to(&"shot", 0.45)

	assert_true(_bow.is_drawn())
	assert_true(_bow._arrow.visible, "a flecha encaixada")
	assert_gt(_pull(), 0.3, "a corda puxada até a bochecha")

	await _step_to(&"shot", 0.6)

	assert_false(_bow.is_drawn())
	assert_false(_bow._arrow.visible, "a flecha já voa")
	assert_lt(_pull(), 0.01)


func test_the_arrow_on_the_string_points_at_the_hero() -> void:
	await _step_to(&"shot", 0.47)

	var ahead: Vector3 = _bow._arrow.global_basis.z.normalized()

	assert_gt(ahead.dot(_archer.global_basis.z.normalized()), 0.93)
	assert_gt(_bow.global_basis.y.normalized().y, 0.8, "o arco de pé")


func test_cornered_he_stabs_with_the_arrow() -> void:
	await _step_to(&"arrow_stab", 0.3)

	assert_false(_bow.is_drawn())
	assert_true(_bow._arrow.visible)


## Quanto o meio da corda saiu do lugar.
func _pull() -> float:
	var string: MeshInstance3D = _bow._strings[0]
	var nock: Vector3 = string.transform * Vector3.UP

	return nock.distance_to(_bow._resting())


func _step_to(move: StringName, second: float) -> void:
	var player: AnimationPlayer = _archer._body._animation_player

	_archer._artist.drop()
	# One blow alone: by chance it could link the next shot and draw again.
	_archer._artist.longest = 1
	_archer._mood = Creature.Mood.HUNT
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	_archer._artist._begin(move)
	_archer._artist._pace = 1.0
	_archer._artist._hold_at = INF
	player.play("arts/" + _archer._artist._moves[move]["clip"])

	while _archer._artist.is_busy() and _archer._artist._clock < second:
		_archer._artist.act(STEP)
		player.advance(STEP)

	# O relógio do golpe parou aqui; os ossos chegam às peças e o arco se alinha.
	for frame in 20:
		await get_tree().process_frame


func _corners(creature: Creature) -> int:
	var skin: MeshInstance3D = (
		creature._body._model.find_children("*", "MeshInstance3D", true, false)[0]
	)

	return (skin.mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX] as PackedInt32Array).size()


func _spawn(is_archer: bool) -> Creature:
	var creature: Creature = Creature.new()

	creature.species = Creature.Species.GOBLIN
	creature.is_archer = is_archer
	creature.prey = _prey
	creature.ground = func(_x: float, _z: float) -> float: return 0.0
	creature.position = Vector3(0.0, 0.0, -10.0)
	creature.group = [creature]
	add_child_autofree(creature)
	creature.set_physics_process(false)

	return creature


func test_draw_flexes_the_horns_and_string_together_then_relaxes() -> void:
	var top: MeshInstance3D = _bow._strings[0]
	var rest: Vector3 = ArcheryKit.tip(1.0)

	await _step_to(&"shot", 0.47)
	assert_gt(_bow._bend, 0.5)
	assert_lt(top.position.z, rest.z - 0.075, "horn follows the draw")
	assert_lt(top.position.y, rest.y - 0.04)
	assert_almost_eq(
		top.position, rest + ArcheryKit.deflection(rest.y) * _bow._bend, Vector3.ONE * 0.001
	)
	assert_almost_eq(top.to_global(Vector3.UP), _bow._fist.global_position, Vector3.ONE * 0.001)
	await _step_to(&"shot", 0.65)
	assert_eq(_bow._bend, 0.0)
	assert_almost_eq(top.position, rest, Vector3.ONE * 0.001)


func test_string_hand_follows_the_forearm_instead_of_holding_a_sword() -> void:
	var rig: Skeleton3D = _archer._body._model.find_children("*", "Skeleton3D", true, false)[0]
	var hand: int = rig.find_bone("hand.R")
	var rest: Quaternion = rig.get_bone_rest(hand).basis.get_rotation_quaternion()
	var player: AnimationPlayer = _archer._body._animation_player

	for move: String in ["bow_shot", "bow_snap", "bow_fan", "hop_shot"]:
		var clip: String = "arts/" + move
		var worst: float = 0.0
		player.play(clip, 0.0)
		for frame in ceili(player.get_animation(clip).length / STEP):
			player.seek(frame * STEP, true)
			worst = maxf(worst, rest.angle_to(rig.get_bone_pose_rotation(hand)))
		assert_lt(rad_to_deg(worst), 30.0, move + " wrist flexion")


func test_fingers_let_go_then_close_even_after_the_string_has_settled() -> void:
	await _step_to(&"shot", 0.47)
	assert_eq(_bow._fist.get_blend_shape_value(0), 0.0, "hooked round the string")
	_archer._artist.drop()
	for frame in 3:
		_bow._process(STEP)
	assert_gt(_bow._fist.get_blend_shape_value(0), 0.95)
	for frame in 36:
		_bow._process(STEP)
	assert_almost_eq(_bow._fist.get_blend_shape_value(0), 0.0, 0.001)
