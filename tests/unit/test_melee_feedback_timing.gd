extends GutTest
## Real draw/sheath and damage events: exercise the player input path, not synthetic strike signals.

const PLAYER: PackedScene = preload("res://features/player/player.tscn")
const MAX_TICKS: int = 120

var _world: Node3D
var _player: PlayerController
var _hands: WeaponHands
var _model: ObservedModel
var _fighter: UnarmedFighter
var _frames: Dictionary[String, int] = {}
var _health_before: float
var _boar: Creature
var _contact_seconds: float
var _contact_voice: AudioStreamPlayer3D


## Observe the blend actually passed into AnimationPlayer through the real model.
class ObservedModel:
	extends CharacterModel
	var blends: Dictionary[StringName, float] = {}

	func play_animation(
		clip: StringName,
		speed: float = 1.0,
		blend: float = ANIMATION_BLEND_SECONDS,
		at: float = 0.0,
		until: float = 0.0
	) -> void:
		blends[clip] = blend
		super(clip, speed, blend, at, until)


func before_each() -> void:
	_world = Node3D.new()
	add_child_autofree(_world)
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(shape)
	_world.add_child(floor_body)
	_player = PLAYER.instantiate()
	var model: CharacterModel = _player.get_node(^"CharacterModel")
	var body := model.body_scene
	model.set_script(ObservedModel)
	_model = model as ObservedModel
	_model.body_scene = body
	_world.add_child(_player)
	_hands = _player.get_node(^"WeaponHands")
	_fighter = _player.get_node(^"UnarmedFighter")
	_frames.clear()
	_contact_voice = null
	await wait_physics_frames(5)


func test_draw_and_sheathe_use_the_draw_blend_for_both_layers() -> void:
	# Distinguish this inspector setting from stance and grip defaults.
	_model.draw_blend = 0.11
	for armed: bool in [true, false]:
		_model.blends.clear()
		_press_action(WeaponHands.TOGGLE_ACTION)
		assert_true(_hands.is_switching())
		assert_eq(_model._upper_body._blend_seconds, _model.draw_blend)
		for tick in MAX_TICKS:
			if not _hands.is_switching():
				break
			await get_tree().physics_frame
		assert_eq(_hands.is_armed(), armed)
		assert_false(_hands.is_switching())
		var idle := _hands.clip_for(&"ual1/Idle")
		assert_eq(_model.blends.get(idle, -1.0), _model.draw_blend, str(idle))


func test_grip_change_keeps_its_own_transition() -> void:
	_hands.set_armed(true)
	_hands._set_grip(false, true)
	await wait_seconds(1.5)
	assert_eq(_hands.hold(), WeaponPoses.Hold.SHIELD_TWO_HAND)
	var idle := _hands.clip_for(&"ual1/Idle")
	assert_eq(_model.blends.get(idle, -1.0), WeaponHands.HOLD_BLEND_SECONDS)


func test_roll_and_stagger_transition_on_the_real_player() -> void:
	_player._combat.dodge.start(_model.global_basis.z)
	assert_true(_player._combat.dodge.is_rolling())
	assert_eq(_model.blends.get(PlayerDodge.ROLL_ANIMATION, -1.0), _model.dash_blend)
	await wait_seconds(PlayerDodge.ROLL_SECONDS + 0.15)
	_player._combat.stagger.start(30.0, Vector3.BACK)
	assert_true(_player._combat.stagger.is_staggered())
	assert_eq(_model.blends.get(PlayerStagger.UNARMED_CLIP, -1.0), _model.hit_blend)


func test_real_melee_contact_deals_damage_and_starts_feedback_in_one_physics_tick() -> void:
	_boar = Creature.new()
	_boar.species = Creature.Species.BOAR
	_boar.prey = _player
	_boar.group = [_boar]
	_boar.ground = func(_x: float, _z: float) -> float: return 0.0
	_boar.position = _player.position + _model.global_basis.z
	_world.add_child(_boar)
	_boar.set_physics_process(false)
	_health_before = _boar.vitals.value(Vitals.Pool.HEALTH)
	_boar.vitals.changed.connect(_health_changed)
	_hands.set_armed(true)
	_fighter.strike_reached.connect(_strike)
	get_tree().node_added.connect(_feedback)
	_fighter.swing_started.connect(
		func(_attack: UnarmedFighter.Attack) -> void: _frames["swing"] = Engine.get_physics_frames()
	)
	_fighter.arc_changed.connect(
		func(started: bool) -> void:
			if started:
				_frames["arc_start"] = Engine.get_physics_frames()
	)
	_press_action(&"attack_punch")
	_press_action(&"attack_punch", false)
	for tick in MAX_TICKS:
		if _frames.has("contact"):
			break
		await get_tree().physics_frame
	get_tree().node_added.disconnect(_feedback)
	assert_true(_frames.has("contact"), "strike track ran")
	assert_almost_eq(
		_contact_seconds, MoveTimes.STRIKE_SECONDS_BY_MOVE[_fighter.current_move()], 0.001
	)
	var clip: StringName = _fighter.animation_of(_fighter.current_move())
	assert_eq(_model.blends.get(clip, -1.0), _model.first_attack_blend)
	assert_lt(
		_frames.get("arc_start", MAX_TICKS + Engine.get_physics_frames()),
		_frames.get("contact", -1)
	)
	assert_lt(
		_frames.get("swing", MAX_TICKS + Engine.get_physics_frames()), _frames.get("contact", -1)
	)
	gut.p("Physics ticks for real melee: %s; pose %.3f s" % [_frames, _contact_seconds])
	for key: String in ["health", "sound", "playing", "sparks", "ribbon"]:
		assert_true(_frames.has(key), key)
		assert_eq(_frames.get(key, -1), _frames.get("contact", -2), key)


# The frame of the strike showed two frames of the clip in one, where the blade is fastest: the arc
# it leaves had a corner there.
func test_the_pose_does_not_skip_a_frame_at_the_strike() -> void:
	var tick: float = 1.0 / 60.0
	var poses: AnimationPlayer = _player.pose_player()
	var longest: float = 0.0
	var strike: float

	_hands.set_armed(true)
	_fighter.request_attack(UnarmedFighter.Attack.SLASH)
	_player._apply_stance(PlayerController.Stance.ATTACK)
	strike = MoveTimes.STRIKE_SECONDS_BY_MOVE[_fighter.current_move()]

	while poses.current_animation_position < strike + tick:
		var shown: float = poses.current_animation_position

		_fighter.advance(tick)
		poses.advance(tick)
		longest = maxf(longest, poses.current_animation_position - shown)

	assert_true(_fighter._has_struck)
	assert_almost_eq(longest, tick, 0.001, "seconds of the clip that one frame went")


func _press_action(action: StringName, held: bool = true) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = held
	_player._unhandled_input(event)


func _strike(_move: FighterMoves.Move) -> void:
	_frames["contact"] = Engine.get_physics_frames()
	_contact_seconds = _model.animation_seconds()
	if is_instance_valid(_contact_voice) and _contact_voice.playing:
		_frames["playing"] = Engine.get_physics_frames()
	if _hands._carried.main_trail.is_cutting_now():
		_frames["ribbon"] = Engine.get_physics_frames()


func _health_changed() -> void:
	if _boar.vitals.value(Vitals.Pool.HEALTH) < _health_before and not _frames.has("health"):
		_frames["health"] = Engine.get_physics_frames()


func _feedback(node: Node) -> void:
	if node is HitSparks:
		_frames["sparks"] = Engine.get_physics_frames()
	elif node is AudioStreamPlayer3D and node.stream == BlowSounds.CUT_FLESH:
		_contact_voice = node
		_frames["sound"] = Engine.get_physics_frames()
