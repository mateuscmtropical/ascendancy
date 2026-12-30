class_name PlayerSlide
extends Node
## Deslize em corrida do herói (Ctrl durante o sprint): entra baixo com ual2/Slide_Start,
## desliza no chão com ual2/Slide_Loop soltando poeira e acompanhando o atrito/descida de rampa,
## e levanta fluido com ual2/Slide_Exit. Pode ser cancelado em pulo ou dash.
## Roda antes do PlayerController (como PlayerDodge) e desliga Footwork (stand_again), StrideTree,
## RunLean e SlopeFeet na entrada para os pés nunca ficarem presos no ponto de largada.

enum Phase { NONE, START, LOOP, EXIT }

const START_CLIP: StringName = &"ual2/Slide_Start"
const LOOP_CLIP: StringName = &"ual2/Slide_Loop"
const EXIT_CLIP: StringName = &"ual2/Slide_Exit"

## Velocidade horizontal mínima (m/s) para entrar em slide a partir da disparada.
const MIN_ENTRY_SPEED: float = 6.2
## Impulso inicial do slide (m/s), atrito no plano (m/s^2) e ganho em descida de rampa.
const ENTRY_BOOST: float = 9.4
const FRICTION: float = 10.5
const SLOPE_ACCEL: float = 14.0
const EXIT_SPEED: float = 3.2
const FALL_GRAVITY: float = 20.0
const START_SECONDS: float = 0.26
const MAX_LOOP_SECONDS: float = 0.55
const EXIT_SECONDS: float = 0.24
const BLEND_SECONDS: float = 0.08
const DUST_INTERVAL: float = 0.12
const COOLDOWN_SECONDS: float = 0.35

var _player: PlayerController
var _model: CharacterModel
var _fighter: UnarmedFighter
var _phase: Phase = Phase.NONE
var _direction: Vector3 = Vector3.ZERO
var _speed: float = 0.0
var _phase_clock: float = 0.0
var _dust_clock: float = 0.0
var _cooldown: float = 0.0


func setup(player: PlayerController, model: CharacterModel, fighter: UnarmedFighter) -> void:
	name = &"PlayerSlide"
	_player = player
	_model = model
	_fighter = fighter


func _ready() -> void:
	if _player != null:
		process_physics_priority = _player.process_physics_priority - 1


func is_sliding() -> bool:
	return _phase != Phase.NONE


func current_phase() -> Phase:
	return _phase


func _physics_process(delta: float) -> void:
	if _player == null:
		return

	_cooldown = maxf(_cooldown - delta, 0.0)

	if _phase == Phase.NONE:
		if _wants_start():
			start(_flat_direction())

		return

	if _player.is_flying or _player.is_riding() or _fighter.is_rolling:
		cancel()

		return

	if _player.is_input_enabled and Input.is_action_just_pressed(&"jump"):
		cancel()

		return

	if not HitFreeze.is_held(_player):
		_step(delta)


## Inicia o slide na direção plana dada (ou na direção atual do movimento).
func start(direction: Vector3) -> void:
	var flat: Vector3 = Vector3(direction.x, 0.0, direction.z).normalized()

	if flat.is_zero_approx() or not _player.is_on_floor():
		return

	_direction = flat
	_speed = maxf(Vector2(_player.velocity.x, _player.velocity.z).length(), ENTRY_BOOST)
	_phase = Phase.START
	_phase_clock = 0.0
	_dust_clock = 0.0
	_ensure_loop_mode()
	_player.set_physics_process(false)
	_release_motion_layers()
	_model.global_rotation.y = atan2(_direction.x, _direction.z)
	_play_scaled(START_CLIP, START_SECONDS)
	_kick_dust()


func cancel() -> void:
	if _phase == Phase.NONE:
		return

	_phase = Phase.NONE
	_cooldown = COOLDOWN_SECONDS
	if not _fighter.is_rolling:
		_player.set_physics_process(true)
		_player.replay_stance()


func _step(delta: float) -> void:
	var slope_push: float = 0.0

	if _player.is_on_floor():
		var floor_n: Vector3 = _player.get_floor_normal()
		# Em descida, a componente da normal na direção do slide é positiva e prolonga o deslize.
		slope_push = floor_n.dot(_direction) * SLOPE_ACCEL

	_speed = maxf(_speed - (FRICTION - slope_push) * delta, 0.0)
	_phase_clock += delta
	_dust_clock += delta

	var fall: float = _player.velocity.y - FALL_GRAVITY * delta

	_player.velocity = (_direction * _speed + Vector3.UP * (0.0 if _player.is_on_floor() else fall))
	_player.move_and_slide()

	if _player.is_on_floor() and _dust_clock >= DUST_INTERVAL:
		_dust_clock = 0.0
		_kick_dust()

	if not _player.is_on_floor():
		cancel()

		return

	match _phase:
		Phase.START:
			if _phase_clock >= START_SECONDS:
				_phase = Phase.LOOP
				_phase_clock = 0.0
				_model.play_animation(LOOP_CLIP, 1.0, BLEND_SECONDS)
		Phase.LOOP:
			var still_held: bool = _player.is_input_enabled and Input.is_action_pressed(&"walk")

			if (
				_speed <= EXIT_SPEED
				or _phase_clock >= MAX_LOOP_SECONDS
				or (not still_held and _phase_clock >= 0.14)
			):
				_phase = Phase.EXIT
				_phase_clock = 0.0
				_play_scaled(EXIT_CLIP, EXIT_SECONDS)
		Phase.EXIT:
			if _phase_clock >= EXIT_SECONDS:
				cancel()


func _kick_dust() -> void:
	var dust: StepDust = _player.get_node_or_null(^"StepDust") as StepDust

	if dust != null:
		dust.skid_at(_player.global_position, _direction * _speed)


func _wants_start() -> bool:
	if _cooldown > 0.0 or not _player.is_input_enabled:
		return false

	if _player.is_flying or _player.is_riding() or not _player.is_on_floor():
		return false

	if _fighter.is_attacking() or _fighter.is_blocking() or _fighter.is_rolling:
		return false

	if not (Input.is_action_pressed(&"sprint") and Input.is_action_just_pressed(&"walk")):
		return false

	return Vector2(_player.velocity.x, _player.velocity.z).length() >= MIN_ENTRY_SPEED


func _flat_direction() -> Vector3:
	var flat: Vector3 = Vector3(_player.velocity.x, 0.0, _player.velocity.z)

	return flat.normalized() if not flat.is_zero_approx() else _model.global_basis.z


func _ensure_loop_mode() -> void:
	var anim_player: AnimationPlayer = _player.pose_player()

	if anim_player != null and anim_player.has_animation(LOOP_CLIP):
		anim_player.get_animation(LOOP_CLIP).loop_mode = Animation.LOOP_LINEAR


func _play_scaled(clip: StringName, target_seconds: float) -> void:
	var clip_len: float = _model.animation_length(clip)
	var pace: float = clip_len / maxf(target_seconds, 0.05) if clip_len > 0.0 else 1.0

	_model.play_animation(clip, pace, BLEND_SECONDS, 0.0)


func _release_motion_layers() -> void:
	if _model == null:
		return

	_model.flourish_yaw = 0.0

	var stride_tree: StrideTree = _model.get_node_or_null(^"StrideTree") as StrideTree

	if stride_tree != null:
		stride_tree.stop()

	var skeleton: Skeleton3D = _model.skeleton()

	if skeleton == null:
		return

	var feet: Footwork = skeleton.get_node_or_null(HeroFeet.NODE) as Footwork

	if feet != null:
		feet.stand_again()
		if feet.stride != null:
			feet.stride.travel(0.0)

	var lean: RunLean = skeleton.get_node_or_null(^"RunLean") as RunLean
	var slopes: SlopeFeet = skeleton.get_node_or_null(^"SlopeFeet") as SlopeFeet

	if lean != null:
		lean._untold_seconds = RunLean.LOOSE_SECONDS + 1.0

	if slopes != null:
		slopes._found.fill(Vector3.ZERO)
		slopes._shown.fill(Vector3.ZERO)
		slopes._sink = 0.0
		slopes._sleep()
