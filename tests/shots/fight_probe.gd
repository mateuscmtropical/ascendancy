extends CreatureFight
## PROBE (untracked): the balance fight with a log of every blow taken or held and of the pilot
## every 0.25 s, and the guard-facing variant from --guard=N (PlayerController.guard_mode).

const GUARD_ARGUMENT: String = "--guard="
const SAMPLE_SECONDS: float = 0.25

var _sample_wait: float = 0.0
var _held: float = 0.0


func _ready() -> void:
	super._ready()
	_combat.blocked.connect(func(held: float) -> void: _held = held)
	_combat.hurt.connect(_log_blow)


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	_sample_wait -= delta

	if _sample_wait > 0.0 or _is_over:
		return

	_sample_wait = SAMPLE_SECONDS
	print(
		(
			"S t=%.2f x=%.2f z=%.2f face=%.0f cam=%.0f guard=%d move=%d roll=%d st=%.0f hp=%.0f near=%.2f alive=%d wind=%d"
			% [
				_seconds,
				_player.global_position.x,
				_player.global_position.z,
				rad_to_deg(atan2(_model.global_basis.z.x, _model.global_basis.z.z)),
				rad_to_deg(atan2(-_camera_yaw.global_basis.z.x, -_camera_yaw.global_basis.z.z)),
				int(_player.get_node("UnarmedFighter").is_blocking()),
				int(Input.is_action_pressed(&"move_forward")),
				int(_dodge.is_rolling()),
				_vitals.value(Vitals.Pool.STAMINA),
				_vitals.value(Vitals.Pool.HEALTH),
				_nearest_distance(),
				_alive_count(),
				_winding_count(),
			]
		)
	)


func _log_blow(damage: float, from_point: Vector3) -> void:
	var facing: Vector3 = _model.global_basis.z
	var toward: Vector3 = from_point - _player.global_position

	print(
		(
			"B t=%.2f dmg=%.1f held=%.1f angle=%.0f guard=%d roll=%d st=%.0f wind=%d"
			% [
				_seconds,
				damage,
				_held,
				rad_to_deg(Vector2(facing.x, facing.z).angle_to(Vector2(toward.x, toward.z))),
				int(_player.get_node("UnarmedFighter").is_blocking()),
				int(_dodge.is_rolling()),
				_vitals.value(Vitals.Pool.STAMINA),
				_winding_count(),
			]
		)
	)
	_held = 0.0


func _alive_count() -> int:
	return _creatures.filter(func(c: Creature) -> bool: return is_instance_valid(c) and not c.vitals.is_dead()).size()


func _winding_count() -> int:
	return _creatures.filter(func(c: Creature) -> bool: return is_instance_valid(c) and c.is_winding_up()).size()
