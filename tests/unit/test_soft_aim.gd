extends GutTest
## SoftAim (owner, 2026-12-26): with nobody locked, a blow turns the hero to the nearest enemy in
## front and closes the gap; behind, far or with a target locked, it leaves him alone.

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const TUNING: ImpactTuning = preload("res://features/combat/impact_tuning.tres")
const SLASH_ACTION: StringName = &"attack_punch"

var _player: PlayerController
var _fighter: UnarmedFighter
var _model: Node3D


func before_each() -> void:
	var floor_body: StaticBody3D = StaticBody3D.new()
	var floor_shape: CollisionShape3D = CollisionShape3D.new()

	floor_shape.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(floor_shape)
	add_child_autofree(floor_body)
	_player = PLAYER_SCENE.instantiate()
	add_child_autofree(_player)
	_fighter = _player.get_node("UnarmedFighter")
	_model = _player.get_node("CharacterModel")
	await wait_physics_frames(2)


func after_each() -> void:
	HitStop.release()
	Engine.time_scale = 1.0


func test_the_nearest_enemy_in_the_cone_is_the_one() -> void:
	var near: Creature = _spawn(2.0, 20.0)

	_spawn(2.8, 0.0)
	_spawn(1.2, 50.0)

	assert_same(SoftAim.nearest(_player, _model.global_basis.z), near._body)


func test_out_of_the_cone_or_of_reach_there_is_nobody() -> void:
	_spawn(1.5, 40.0)
	_spawn(1.5, 180.0)
	_spawn(TUNING.aim_range + 0.3, 0.0)

	assert_null(SoftAim.nearest(_player, _model.global_basis.z))


func test_a_blow_turns_the_hero_softly_and_brings_him_into_reach() -> void:
	var foe: Creature = _spawn(2.0, 25.0)
	var first_turn: float
	var way: Vector3
	var gap: float

	_attack()
	await wait_physics_frames(2)
	first_turn = _angle_to(foe)
	await wait_seconds(_seconds_to_the_strike())
	way = foe.global_position - _player.global_position
	gap = Vector2(way.x, way.z).length()

	assert_gt(first_turn, deg_to_rad(8.0), "not in one snap")
	assert_lt(_angle_to(foe), deg_to_rad(6.0), "facing it when it strikes")
	assert_almost_eq(gap, TUNING.lunge_stand_off, 0.2, "and beside it")


func test_with_nobody_ahead_the_blow_goes_where_he_looks_with_a_small_step() -> void:
	var start: Vector3 = _player.global_position
	var facing: Vector3 = _model.global_basis.z

	_attack()
	await wait_seconds(_seconds_to_the_strike() + 0.1)

	assert_almost_eq(_model.global_basis.z.angle_to(facing), 0.0, 0.02)
	assert_almost_eq(_player.global_position.distance_to(start), TUNING.lunge_alone, 0.06)


func test_a_locked_target_comes_first() -> void:
	var aim: SoftAim = SoftAim.new()

	_spawn(2.0, 0.0)
	_fighter.request_attack(UnarmedFighter.Attack.SLASH)
	aim.begin(_fighter, _player, Vector3.LEFT * 2.0, Vector3.ZERO, _model)

	assert_eq(aim.way_from(_player, _fighter), Vector3.ZERO)
	assert_almost_eq(_fighter.lunge_metres, 2.0 - TUNING.lunge_stand_off, 0.001)


func test_a_direction_held_moves_the_cone_with_it() -> void:
	var aim: SoftAim = SoftAim.new()
	var right: Creature = _spawn(2.0, 90.0)

	_spawn(1.6, 0.0)
	_fighter.request_attack(UnarmedFighter.Attack.SLASH)
	aim.begin(
		_fighter, _player, Vector3.ZERO, right.global_position - _player.global_position, _model
	)

	assert_almost_eq(aim.distance_from(_player), 2.0, 0.05)


func _attack() -> void:
	var press: InputEventAction = InputEventAction.new()
	var hands: WeaponHands = _player.get_node("WeaponHands")

	hands.set_armed(true)
	press.action = SLASH_ACTION
	press.pressed = true
	hands.take_input(press, true)


func _seconds_to_the_strike() -> float:
	var move: UnarmedFighter.Move = _fighter.current_move()

	return (
		(UnarmedFighter.STRIKE_SECONDS_BY_MOVE[move] - _fighter.move_seconds())
		/ _fighter.animation_speed_of(move)
	)


func _angle_to(foe: Node3D) -> float:
	var way: Vector3 = foe.global_position - _player.global_position

	return _model.global_basis.z.angle_to(Vector3(way.x, 0.0, way.z))


## A boar that stands still, `degrees` to the side of where the hero looks.
func _spawn(distance: float, degrees: float) -> Creature:
	var foe: Creature = Creature.new()
	var way: Vector3 = _model.global_basis.z.rotated(Vector3.UP, deg_to_rad(degrees))

	foe.species = Creature.Species.BOAR
	foe.prey = _player
	foe.ground = func(_x: float, _z: float) -> float: return 0.0
	foe.position = _player.global_position + way * distance
	foe.group = [foe]
	add_child_autofree(foe)
	foe.set_physics_process(false)

	return foe
