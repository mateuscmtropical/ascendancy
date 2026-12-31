extends GutTest
## As pernas da armadura viva entre os golpes (ArmorGait): cada rumo toca o clipe dele, na beira
## entre dois ele não fica trocando, a passada continua de um clipe para o outro com os pés onde
## estavam, e do parado ela sai da pose mais perto da guarda.

const STEP: float = 1.0 / 60.0
const FEET: Array[StringName] = [&"ball_l", &"ball_r"]
const WAYS: Dictionary[StringName, Vector3] = {
	&"Side_L": Vector3.RIGHT, &"Side_R": Vector3.LEFT, &"Back": Vector3.FORWARD
}

var _prey: Node3D


func before_each() -> void:
	_prey = Node3D.new()
	add_child_autofree(_prey)


func test_every_way_has_its_own_step() -> void:
	for role: String in ArmorGait.STEPS:
		var armor: Creature = _armor(role)

		for clip: StringName in WAYS:
			_go(armor, WAYS[clip] * ArmorGait.STEPS[role][clip].x * _size(armor), 0.6)
			assert_eq(_clip(armor), clip, role)
			assert_almost_eq(_player(armor).speed_scale, 1.0, 0.05, "%s %s" % [role, clip])
			assert_almost_eq(_hips_turn(armor), 0.0, 0.05, "the clip opens the hips by itself")

		_go(armor, Vector3.BACK * 1.2 * _size(armor), 0.6)
		assert_eq(_clip(armor), &"Walk", role)
		_go(armor, Vector3.BACK * 5.0 * _size(armor), 0.6)
		assert_eq(_clip(armor), &"Run", role)
		_go(armor, Vector3.ZERO, 0.3)
		assert_eq(_clip(armor), &"Idle", role)


func test_the_assassin_prowls_between_the_walk_and_the_run() -> void:
	var armor: Creature = _armor(ArmorTactics.ASSASSIN)

	_go(armor, Vector3.BACK * 2.4 * _size(armor), 0.4)
	assert_eq(_clip(armor), &"Prowl")


## Em diagonal o quadril dá o resto do rumo, e na beira o clipe não treme.
func test_on_the_edge_between_two_ways_the_clip_stays() -> void:
	var armor: Creature = _armor(ArmorTactics.WARRIOR)
	var speed: float = 1.8 * _size(armor)
	var seen: Array[StringName] = []

	for turn in 24:
		var angle: float = PI * 0.25 + (0.12 if turn % 2 == 0 else -0.12)

		_go(armor, Vector3.BACK.rotated(Vector3.UP, angle) * speed, 0.1)

		if seen.is_empty() or seen.back() != _clip(armor):
			seen.append(_clip(armor))

	assert_lt(seen.size(), 3, str(seen))
	assert_gt(absf(_hips_turn(armor)), 0.5, "the hips turn the rest of the way")


## O clipe novo começa com o pé do chão perto de onde ele estava: sem isto as pernas trocavam de
## lugar no meio do passo.
func test_the_stride_goes_on_from_one_clip_to_the_other() -> void:
	for role: String in ArmorGait.STEPS:
		var armor: Creature = _armor(role)
		var size: float = _size(armor)

		_go(armor, Vector3.BACK * 1.2 * size, 0.5)
		assert_lt(_jump_into(armor, Vector3.BACK * 5.0 * size), 0.34, "%s runs" % role)
		_go(armor, Vector3.RIGHT * 1.8 * size, 0.55)
		assert_lt(_jump_into(armor, Vector3.LEFT * 1.8 * size), 0.34, "%s turns back" % role)


## A conta dos pés é a dos clipes: sem isto a troca escolheria o instante errado.
func test_the_feet_are_where_the_gait_says() -> void:
	for role: String in ArmorGait.STEPS:
		var armor: Creature = _armor(role)
		var gait: ArmorGait = armor._body._gait

		assert_lt(_off(ArmorGait.GUARDS[role], _feet_in(armor, &"Idle", 0.0)), 0.06, role)

		for clip: StringName in ArmorGait.STEPS[role]:
			var length: float = _player(armor).get_animation(clip).length

			for tenth in 10:
				var told: Array = gait._feet_at(clip, tenth * 0.1)

				assert_lt(
					_off(told, _feet_in(armor, clip, tenth * 0.1 * length)),
					0.27,
					"%s %s %d" % [role, clip, tenth]
				)


func test_from_the_guard_the_foot_on_the_ground_is_near_its_place() -> void:
	for role: String in ArmorGait.STEPS:
		for clip: StringName in WAYS:
			var armor: Creature = _armor(role)
			var guard: Array = _feet_in(armor, &"Idle", 0.0)
			var second: float

			_player(armor).play(&"Idle", 0.0)
			_go(armor, WAYS[clip] * 1.8 * _size(armor), STEP * 2.0)
			second = _player(armor).current_animation_position
			assert_eq(_clip(armor), clip, role)
			assert_lt(_slid(armor, guard, clip, second), 0.26, "%s %s" % [role, clip])


func _off(told: Array, feet: Array) -> float:
	return _apart(told.map(func(at: Vector2) -> Vector3: return Vector3(at.x, 0.0, at.y)), feet)


## Quanto o pé que mais muda anda de uma pose para a outra na troca de clipe (m).
func _jump_into(armor: Creature, velocity: Vector3) -> float:
	var from: StringName = _clip(armor)
	var player: AnimationPlayer = _player(armor)

	for frame in 60:
		var at: float = player.current_animation_position
		var clip: StringName
		var second: float

		_go(armor, velocity, STEP)
		clip = _clip(armor)
		second = player.current_animation_position

		if clip != from:
			return _slid(armor, _feet_in(armor, from, at), clip, second)

	fail_test("the clip did not change")

	return INF


## Quanto muda de lugar o pé que clip tem no chão neste segundo, de feet para lá.
func _slid(armor: Creature, feet: Array, clip: StringName, second: float) -> float:
	var there: Array = _feet_in(armor, clip, second)
	var step: Vector2 = ArmorGait.STEPS[armor.tactics.role][clip]
	var at: float = second / _player(armor).get_animation(clip).length
	var most: float = 0.0

	for side in 2:
		if fposmod(at - side * 0.5, 1.0) <= step.y:
			most = maxf(most, feet[side].distance_to(there[side]))

	return most


func _apart(one: Array, other: Array) -> float:
	return maxf(one[0].distance_to(other[0]), one[1].distance_to(other[1]))


## Onde os dois pés estão, no chão, neste segundo do clipe.
func _feet_in(armor: Creature, clip: StringName, second: float) -> Array:
	var skeleton: Skeleton3D = _model(armor)._body.get_node(CharacterModel.SKELETON_PATH)
	var player: AnimationPlayer = _player(armor)

	player.play(clip, 0.0)
	player.seek(second, true)

	return FEET.map(
		func(foot: StringName) -> Vector3:
			return skeleton.get_bone_global_pose(skeleton.find_bone(foot)).origin * Vector3(1, 0, 1)
	)


## Anda a velocity (m/s) por seconds, sem virar o corpo.
func _go(armor: Creature, velocity: Vector3, seconds: float) -> void:
	for frame in roundi(seconds / STEP):
		armor.global_position += velocity * STEP
		armor._body.follow(STEP, 1.0, velocity.length(), 1.6, true)
		_player(armor).advance(STEP)


func _hips_turn(armor: Creature) -> float:
	return armor._body._feet._stride._wanted


func _size(armor: Creature) -> float:
	return armor._body._model_scale * armor._body.scale.x


func _clip(armor: Creature) -> StringName:
	return _player(armor).current_animation


func _player(armor: Creature) -> AnimationPlayer:
	return armor._body._animation_player


func _model(armor: Creature) -> LivingArmorModel:
	return armor._body._model as LivingArmorModel


func _armor(role: String) -> Creature:
	var armor: Creature = Creature.new()

	armor.species = Creature.Species.LIVING_ARMOR
	armor.tactics = ArmorTactics.of_role(role)
	armor.prey = _prey
	armor.ground = func(_x: float, _z: float) -> float: return 0.0
	armor.position = Vector3(0.0, 0.0, 5.0)
	armor.group = [armor]
	add_child_autofree(armor)
	armor.set_physics_process(false)
	armor._body._animation_player.active = true
	armor._body._is_busy = false

	return armor
