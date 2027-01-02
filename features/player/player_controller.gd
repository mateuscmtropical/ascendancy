class_name PlayerController
extends CharacterBody3D
## Personagem do jogador em terceira pessoa: anda relativo à câmera, corpo gira para a direção.
## Golpes: UnarmedFighter (espada: WeaponHands); vida, mana, estamina e dano: PlayerCombat;
## esquiva: PlayerDodge; peso do corpo: BodySway. Debug: dois toques no pulo ligam o voo livre.

enum Stance { IDLE, WALK, RUN, SPRINT, AIRBORNE, HOVER, FLY, GUARD, ATTACK, BLOCK }

const SPEED_BY_STANCE: Dictionary[Stance, float] = {
	Stance.IDLE: 0.0,
	Stance.WALK: 1.6,
	Stance.RUN: 5.2,
	Stance.SPRINT: 8.2,
	Stance.HOVER: 0.0,
	Stance.FLY: 16.0,
	Stance.GUARD: 0.0,
	Stance.ATTACK: 0.0,
	Stance.BLOCK: 0.0,
}
const ANIMATION_BY_STANCE: Dictionary[Stance, StringName] = {
	Stance.IDLE: &"ual1/Idle",
	Stance.WALK: &"ual1/Walk",
	Stance.RUN: &"ual1/Jog_Fwd",
	Stance.SPRINT: &"ual1/Sprint",
	Stance.AIRBORNE: &"combat/Jump_Air",
	Stance.HOVER: &"ual1/Swim_Idle",
	Stance.FLY: &"ual1/Swim_Fwd",
	Stance.GUARD: &"combat/Fight_Idle",
	Stance.BLOCK: WeaponHands.BLOCK_ANIMATION,
}
## Ritmo do ciclo na velocidade cheia da postura, para o pé de apoio não escorregar: velocidade
## do corpo dividida pela do pé no clipe (medida: 1,03 m/s no passo, 6,20 na corrida ual1/Jog_Fwd,
## 9,58 no sprint). A corrida é a da mesma família do sprint (o dono: a antiga abria os braços e
## balançava o tronco). O corpo fica nos 5,2 m/s de sempre (a 6 m/s as lutas mudavam). No jogo o
## ritmo e a mistura dos passos são de StrideTree, pela velocidade real; estes ficam para os filmes.
const ANIMATION_SPEED_BY_STANCE: Dictionary[Stance, float] = {
	Stance.WALK: 1.55,
	Stance.RUN: 0.92,
	Stance.SPRINT: 0.86,
}
const FACE_BY_STANCE: Dictionary[Stance, FaceAnimator.Mood] = {
	Stance.GUARD: FaceAnimator.Mood.FOCUSED,
	Stance.ATTACK: FaceAnimator.Mood.FOCUSED,
	Stance.BLOCK: FaceAnimator.Mood.FOCUSED,
}
## O esforço aparece no rosto no instante do acerto e some logo.
const STRIKE_FACE_SECONDS: float = 0.22
const IDLE_SETTLE_SECONDS: float = 0.83
const AIR_ACCELERATION: float = 6.0
const FLY_ACCELERATION: float = 40.0
const FLY_BOOST: float = 2.5
## Pulo curto e firme: ~1,1 m de altura, ~0,6 s no ar; cai mais rápido do que sobe.
const JUMP_VELOCITY: float = 7.0
const DOUBLE_TAP_SECONDS: float = 0.3
## Câmera mais perto que isso do pivô esconde o corpo.
const HIDE_MODEL_DISTANCE: float = 0.7
## O mergulho da espada desce depressa: o golpe é para baixo, não um pulo comprido.
const PLUNGE_FALL_SPEED: float = 12.0
## Round a locked enemy the whole body turns this much of the way to where he goes.
const LOCKED_BODY_SHARE: float = 0.28
## Fora do chão menos que isso (degrau, meio-fio) ainda é chão: o golpe segue e a pose não cai.
const OFF_FLOOR_GRACE_SECONDS: float = 0.12

@export var is_input_enabled: bool = true

var is_flying: bool = false
## Fração da velocidade de caminhada que o chão deixa (a água funda segura o passo: WaterWading).
var move_speed_scale: float = 1.0
var lock_facing: Vector3 = Vector3.ZERO

var _stance: Stance = Stance.IDLE
var _gait: GroundGait = GroundGait.new()
## Um golpe acabou de começar e o corpo ainda não entrou no clipe dele.
var _is_blow_fresh: bool = false
var _sway: BodySway = BodySway.new()
var _takeoff_speed: float = 0.0
var _seconds_off_floor: float = 0.0
var _last_jump_press_seconds: float = -1.0
var _ground_collision_mask: int
var _rider: MountRider
var _hands: WeaponHands = WeaponHands.new()
var _travel: BlowTravel = BlowTravel.new()
var _soft_aim: SoftAim = SoftAim.new()
var _finish: ComboFinish = ComboFinish.new()
var _feet: HeroFeet = HeroFeet.new()
var _glide: StepGlide = StepGlide.new()
var _shift: MoveShift = MoveShift.new()
var _dust: StepDust
var _floor_body: Node3D = null
var _motion: HeroMotion = HeroMotion.new()
var _tuning: MotionTuning = HeroMotion.TUNING
## Rumo do escudo erguido parado (_guard_facing); zero andando ou sem escudo.
var _guard_turn: Vector3 = Vector3.ZERO

@onready var _model: CharacterModel = $CharacterModel
@onready var _fighter: UnarmedFighter = $UnarmedFighter
@onready var _camera_yaw: PlayerCamera = $CameraYaw
@onready var _avoidance_obstacle: NavigationObstacle3D = $AvoidanceObstacle
@onready var _mount_collision: CollisionShape3D = $MountCollision
@onready var _footsteps: FootstepPlayer = $Footsteps
@onready var _ground_probe: RayCast3D = $Footsteps/GroundProbe
@onready var _swings: AudioStreamPlayer3D = $Swings
@onready var _caster: SpellCaster = $SpellCaster
@onready var _combat: PlayerCombat = $PlayerCombat


func _ready() -> void:
	_ground_collision_mask = collision_mask
	_camera_yaw.ignore_body(get_rid())
	_rider = MountRider.new(self, _model, _camera_yaw, _avoidance_obstacle)
	add_child(_hands)
	_hands.setup(_model, _fighter)
	_shift.setup(_model, _hands, _motion.ease_pose)
	_feet.shift = _shift
	_motion.shift = _shift
	_fighter.sprint_requested = wants_sprint
	_fighter.move_started.connect(_on_move_started)
	_fighter.strike_reached.connect(_on_strike_reached)
	_fighter.swing_started.connect(_on_swing_started)
	_fighter.move_finished.connect(_model.stop_upper_body)
	_footsteps.follows_stride = true
	_dust = StepDust.new()
	add_child(_dust)
	add_child(_finish)
	_finish.setup(_model, _fighter, _hands)


func _unhandled_input(event: InputEvent) -> void:
	var is_mouse_captured: bool = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	var is_on_foot: bool = not is_flying and not is_riding()

	if not is_input_enabled:
		return

	if event is InputEventMouseButton and event.pressed and not is_mouse_captured:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

		return

	if event.is_action_pressed(&"jump") and not event.is_echo():
		_detect_double_jump_tap()

	if event.is_action_pressed(&"summon_mount") and not is_riding():
		_summon_mount()

	_hands.take_input(event, is_on_floor() and is_on_foot, not is_on_floor() and is_on_foot)

	if event is InputEventMouseMotion and is_mouse_captured:
		_camera_yaw.rotate_by_mouse(_caster.take_mouse(event.relative))


func _process(delta: float) -> void:
	# Câmera colada no pivô (parede atrás, olhar para cima): o corpo só taparia a tela por dentro.
	_model.visible = _camera_yaw.distance_to_pivot() > HIDE_MODEL_DISTANCE

	if is_riding():
		_glide.reset()
		_rider.seat_rider()

	_glide.show(delta, self, _model, _camera_yaw)


func _physics_process(delta: float) -> void:
	var input_vector: Vector2 = _read_move_input()

	_gait.tick_slow(delta)
	_fighter.is_on_the_move = not input_vector.is_zero_approx()
	_fighter.asked_flourish = BlowTravel.kind_toward(_asked_velocity(input_vector), lock_facing)
	_hands.watch_cut_button(delta, is_input_enabled)
	_fighter.advance(delta)
	if _combat.dodge.take_dash():
		return  # The roll owns the body from this first legal tick.
	if is_riding():
		_rider.advance(input_vector, delta)

		return

	if is_flying:
		_fly(input_vector, delta)

		return

	if not HitFreeze.is_held(self):
		_walk(input_vector, delta)


func replay_stance() -> void:
	_stance = Stance.HOVER


func make_camera_current() -> void:
	_camera_yaw.make_current()


func set_appearance(body_scene: PackedScene, hair_color: Color) -> void:
	_model.set_body(body_scene, hair_color)


## Sobe na mula: daí em diante quem anda é o MountRider.
func ride(mount: MulaSemCabeca) -> void:
	set_flying(false)
	_floor_body = null
	_stand_straight()
	_footsteps.follows_stride = false
	_mount_collision.disabled = false
	_rider.start(mount)


## Desce da mula, que fica parada onde está.
func dismount() -> void:
	if not is_riding():
		return

	_rider.stop()
	_footsteps.follows_stride = true
	_mount_collision.disabled = true
	_stance = Stance.AIRBORNE


## Chama a montaria: ela vem voando de onde estiver e pousa ao lado.
func _summon_mount() -> void:
	var mount: MulaMount = get_tree().get_first_node_in_group(MulaMount.GROUP) as MulaMount

	if mount != null:
		mount.summon_to(self)


## Who poses the body, for whoever has to hold it still (HitFreeze).
func pose_player() -> AnimationPlayer:
	return _model._animation_player


func freeze_upper_body(is_frozen: bool) -> void:
	if _model._upper_body != null:
		_model._upper_body.frozen = is_frozen


## Reduz andar e correr para share da velocidade normal por seconds (item 14: orbe da maga).
func slow(share: float = 0.6, seconds: float = 1.2) -> void:
	_gait.apply_slow(share, seconds)


func is_riding() -> bool:
	return _rider.mount != null


func set_flying(should_fly: bool) -> void:
	is_flying = should_fly
	_fighter.cancel()
	collision_mask = 0 if should_fly else _ground_collision_mask
	_camera_yaw.set_collides(not should_fly)
	velocity = Vector3.ZERO
	if should_fly:
		_floor_body = null
	_stand_straight()


func _walk(input_vector: Vector2, delta: float) -> void:
	var move_direction: Vector3 = (
		_camera_yaw.global_basis * Vector3(input_vector.x, 0.0, input_vector.y)
	)
	# Lançando magia de carga os pés ficam plantados e o corpo vira para a mira (o meio da tela);
	# nas iniciais ele segue andando, o peito na mira e as pernas no rumo do passo.
	var is_flicking: bool = _caster.is_flicking()
	var is_aiming: bool = _caster.plants_feet() or is_flicking
	var facing: Vector3 = _aim_spells() if is_aiming else move_direction
	if is_flicking and not input_vector.is_zero_approx():
		facing = StrideTurn.facing(facing, move_direction)
	var foe_way: Vector3 = _soft_aim.way_from(self, _fighter)
	# Golpeando ou de escudo erguido com a mira travada, o corpo fica de frente para o alvo.
	if (_fighter.is_attacking() or _fighter.is_blocking()) and not lock_facing.is_zero_approx():
		facing = lock_facing
	# Sem trava, o golpe vira de leve para o inimigo que achou à frente (SoftAim).
	elif not foe_way.is_zero_approx():
		facing = foe_way
	# Travado, o corpo rodeia o alvo de frente para ele (as pernas vão no rumo do passo); na
	# disparada ele corre de frente para onde vai.
	elif _circles_target(input_vector) and not is_flicking:
		facing = StrideTurn.facing(lock_facing, move_direction, LOCKED_BODY_SHARE)
	# Escudo erguido sem trava e parado: vira para onde a câmera olha se isso sai do arco do escudo
	# (o lobo que rodeava mordia por fora: 9 mordidas e 0 defesas, 13/12). Andando, vira para o
	# passo.
	elif _fighter.is_blocking() and input_vector.is_zero_approx():
		facing = _guard_facing()
	else:
		_guard_turn = Vector3.ZERO
	var travel_stance: Stance = GroundGait.asked_by(
		input_vector, _combat.can_sprint() and not is_flicking
	)
	var stance: Stance = _choose_ground_stance(travel_stance)
	var is_grounded: bool = is_on_floor()
	var ground_speed: float = SPEED_BY_STANCE[travel_stance] * _hands.ground_speed_scale()
	var speed: float = (ground_speed if is_grounded else _takeoff_speed) * move_speed_scale
	speed *= _caster.pace() * _gait.slow_scale()
	var target_velocity: Vector3 = move_direction.normalized() * speed
	var gravity: float = _tuning.rise_gravity if velocity.y > 0.0 else _tuning.fall_gravity
	var start_velocity: Vector3 = velocity
	var ground_velocity: Vector3 = Vector3(velocity.x, 0.0, velocity.z)

	_shift.advance(stance, delta)

	if is_grounded and _turns_back(stance, travel_stance, ground_velocity, move_direction):
		target_velocity *= 0.0 if _shift.is_braking() else 1.0

	if is_grounded:
		ground_velocity = _gait.smooth_velocity(ground_velocity, target_velocity, delta)
	else:
		_gait.leave_ground()
		ground_velocity = ground_velocity.move_toward(target_velocity, AIR_ACCELERATION * delta)

	if _travel.is_carrying(_fighter):
		_gait.leave_ground()
		ground_velocity = _travel.steer(_fighter, Vector3(velocity.x, 0.0, velocity.z), self, delta)
	else:
		ground_velocity = BlowStep.stepped(_fighter, ground_velocity, _model.global_basis.z, delta)

	velocity = Vector3(ground_velocity.x, velocity.y - gravity * delta, ground_velocity.z)

	if stance == travel_stance:
		stance = _gait.choose(travel_stance, ground_velocity.length())

	if _is_free_to_turn(stance, travel_stance) and not _shift.is_turning():
		if HeroFeet.brakes_to_turn(ground_velocity, move_direction):
			stance = Stance.IDLE
			facing = Vector3.ZERO

	if is_grounded:
		_takeoff_speed = maxf(SPEED_BY_STANCE[travel_stance], SPEED_BY_STANCE[Stance.RUN])

	if _can_leave_ground() and is_input_enabled and _combat.dodge.take_jump():
		velocity.y = JUMP_VELOCITY
		_seconds_off_floor = INF
		stance = Stance.AIRBORNE
		_sway.push_off()

	if stance == Stance.AIRBORNE and not _fighter.is_plunging():
		_fighter.cancel()

	if is_grounded:
		climb_step(velocity * delta)

	move_and_slide()

	if is_grounded and velocity.y <= 0.0:
		_glide.step_down(self)

	if is_on_floor() and _fighter.is_plunging():
		_fighter.land()
		_play_blow_on_body(true)

	_seconds_off_floor = 0.0 if is_on_floor() else _seconds_off_floor + delta
	_update_floor_body()
	# NPCs desviam do jogador prevendo para onde ele vai.
	_avoidance_obstacle.velocity = Vector3(velocity.x, 0.0, velocity.z)
	if _shift.is_turning():
		_shift.turn_model()
	else:
		_turn_model_toward(
			facing if facing.length_squared() > 0.01 else lock_facing,
			delta,
			_turn_rate(is_flicking, not foe_way.is_zero_approx())
		)
	_hands.face_foe(not lock_facing.is_zero_approx())
	_apply_stance(stance)
	_finish.advance(input_vector.is_zero_approx())
	if _fighter.is_plunging():
		PlungeLegs.hold(self, _model, _fighter)
	_feet.follow(stance, _fighter, _model, _sway, velocity, delta, _floor_body)
	_feet.turn_stride(stance, _model, velocity, not lock_facing.is_zero_approx(), is_flicking)
	_feet.pace_stride(stance, _model, GroundGait.travelled_velocity(self), _footsteps)
	_dust.scrape(_shift)
	# Nas passagens o clipe já inclina o corpo.
	_sway.follow(
		Vector3.ZERO if _shift.has_lean() else velocity - start_velocity,
		start_velocity.y,
		is_grounded,
		is_on_floor(),
		_model,
		delta
	)
	_motion.follow(self, _model, _sway, SPEED_BY_STANCE[travel_stance], stance, delta)


## O corpo de chão sob os pés (o casco/cesto da Old Barrow, etc.); mantém durante a folga de
## degrau (OFF_FLOOR_GRACE_SECONDS) para os pés não soltarem num ressalto.
func _update_floor_body() -> void:
	if not is_instance_valid(_floor_body):
		_floor_body = null

	if is_on_floor():
		var found: Node3D = _floor_collider()

		if found != null:
			_floor_body = found
	elif _seconds_off_floor >= OFF_FLOOR_GRACE_SECONDS:
		_floor_body = null


func _floor_collider() -> Node3D:
	var min_dot: float = cos(floor_max_angle) - 0.01

	for index in get_slide_collision_count():
		var hit: KinematicCollision3D = get_slide_collision(index)
		var body: Node3D = hit.get_collider() as Node3D

		if body != null and hit.get_normal().dot(up_direction) >= min_dot:
			return body

	return _ground_probe.get_collider() as Node3D if _ground_probe != null else null


## Passa às magias o ponto do meio da tela e devolve o rumo deitado até ele, para o corpo virar;
## mira colada nos pés não dá rumo e vale o da câmera.
func _aim_spells() -> Vector3:
	var aim: Vector3 = _caster.aim_at(_camera_yaw.aim_point(_caster.aim_offset()))
	var to_aim: Vector3 = Vector3(aim.x - global_position.x, 0.0, aim.z - global_position.z)

	if to_aim.length() < CleaveSpell.MIN_AIM_DISTANCE:
		return _camera_yaw.global_basis * Vector3.FORWARD

	return to_aim


## Põe o corpo em cima do degrau à frente, se o deslocamento horizontal motion (o deste quadro)
## bate numa parede baixa (até step_height) com chão firme em cima. Devolve se subiu.
func climb_step(motion: Vector3, step_height: float = StepClimber.STEP_HEIGHT) -> bool:
	var way_up: Vector3 = StepClimber.over(self, motion, step_height)

	if way_up == Vector3.ZERO:
		return false

	global_position += way_up
	_glide.jump(way_up)

	return true


func _fly(input_vector: Vector2, delta: float) -> void:
	var look_direction: Vector3 = (
		_camera_yaw.get_look_basis() * Vector3(input_vector.x, 0.0, input_vector.y)
	)
	var climb: float = read_climb_input()
	var stance: Stance = Stance.FLY if input_vector.length() > 0.0 or climb != 0.0 else Stance.HOVER
	var boost: float = FLY_BOOST if Input.is_action_pressed(&"sprint") else 1.0
	var target_velocity: Vector3 = (
		(look_direction + Vector3.UP * climb).limit_length(1.0)
		* SPEED_BY_STANCE[Stance.FLY]
		* boost
	)

	velocity = velocity.move_toward(target_velocity, FLY_ACCELERATION * boost * delta)
	move_and_slide()

	_avoidance_obstacle.velocity = Vector3.ZERO
	_turn_model_toward(Vector3(look_direction.x, 0.0, look_direction.z), delta)
	_apply_stance(stance)


## Entre dois passos da física a velocidade ainda é a do anterior. Um clique já vê a soltura.
func wants_sprint() -> bool:
	var allowed: bool = _combat.can_sprint() and not _caster.is_flicking()

	return GroundGait.asked_by(_read_move_input(), allowed) == Stance.SPRINT


func _read_move_input() -> Vector2:
	if not is_input_enabled or _caster.plants_feet():
		return Vector2.ZERO

	return Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")


## Subir (pulo) menos descer (Ctrl), para o voo.
func read_climb_input() -> float:
	return Input.get_axis(&"walk", &"jump") if is_input_enabled else 0.0


func _detect_double_jump_tap() -> void:
	var now_seconds: float = Time.get_ticks_msec() / 1000.0
	var is_double_tap: bool = now_seconds - _last_jump_press_seconds < DOUBLE_TAP_SECONDS

	_last_jump_press_seconds = now_seconds

	if not OS.is_debug_build() or not is_double_tap or is_riding():
		return

	_last_jump_press_seconds = -1.0
	set_flying(not is_flying)


func _circles_target(input_vector: Vector2) -> bool:
	var asked: Stance = GroundGait.asked_by(input_vector, _combat.can_sprint())

	return not lock_facing.is_zero_approx() and asked in [Stance.WALK, Stance.RUN]


## A velocidade no chão que as teclas pedem agora.
func _asked_velocity(input_vector: Vector2) -> Vector3:
	if input_vector == Vector2.ZERO:
		return Vector3.ZERO

	var stance: Stance = GroundGait.asked_by(input_vector, _combat.can_sprint())
	var direction: Vector3 = _camera_yaw.global_basis * Vector3(input_vector.x, 0.0, input_vector.y)

	return direction.normalized() * SPEED_BY_STANCE[stance] * move_speed_scale


## O corpo entra no clipe do golpe em _apply_stance.
func _on_move_started(_move: UnarmedFighter.Move) -> void:
	_is_blow_fresh = true
	_travel.begin(_fighter, _asked_velocity(_read_move_input()), self)
	_soft_aim.begin(_fighter, self, lock_facing, _asked_velocity(_read_move_input()), _model)
	_model.stop_upper_body()

	if _fighter.is_plunging():
		velocity.y = minf(velocity.y, -PLUNGE_FALL_SPEED)


func _on_swing_started(_attack: UnarmedFighter.Attack) -> void:
	BlowSounds.play_swing(get_parent(), _fighter, _swings, global_position + Vector3.UP)


## Por onde a lâmina passou no golpe de agora (WeaponHands.blade_sweep): quem apanha desenha a
## marca do corte no corpo (BlowMark).
func blade_sweep() -> PackedVector3Array:
	return _hands.blade_sweep()


## Para onde o corpo olha (o mapa vira a flecha dele para lá).
func model_forward() -> Vector3:
	return _model.global_basis.z


## No instante do acerto o golpe chega no que estiver à frente: madeira quebra, pedra só soa.
func _on_strike_reached(move: UnarmedFighter.Move) -> void:
	var forward: Vector3 = _model.global_basis.z if lock_facing.is_zero_approx() else lock_facing
	var impact: Impact = _fighter.impact_of(move, global_position, forward)

	_model.show_expression(FaceAnimator.Mood.EFFORT, STRIKE_FACE_SECONDS)
	Destruction.strike(impact, self)


## O que o corpo mostra: o golpe só toma o corpo todo com o jogador parado ou num chute.
func _choose_ground_stance(travel_stance: Stance) -> Stance:
	var is_still: bool = travel_stance == Stance.IDLE

	if _fighter.is_plunging():
		return Stance.ATTACK

	if not is_on_floor() and _seconds_off_floor >= OFF_FLOOR_GRACE_SECONDS:
		return Stance.AIRBORNE

	if is_still and _fighter.is_blocking():
		return Stance.BLOCK

	if _fighter.is_attacking() and (is_still or _fighter.is_committed()):
		return Stance.ATTACK

	if is_still and _fighter.is_on_guard():
		return Stance.GUARD

	return travel_stance


## On the ground, or just walked off an edge (not after a jump).
func _can_leave_ground() -> bool:
	return is_on_floor() or (velocity.y <= 0.0 and _combat.dodge.has_ground_grace())


func _apply_stance(stance: Stance) -> void:
	var was_guard_up: bool = _stance == Stance.GUARD or _stance == Stance.ATTACK
	var is_new_blow: bool = stance == Stance.ATTACK and _is_blow_fresh
	var previous_stance: Stance = _stance

	_is_blow_fresh = false

	if stance == _stance and not is_new_blow:
		return

	if stance != _stance:
		_model.rest_expression(FACE_BY_STANCE.get(stance, FaceAnimator.Mood.NEUTRAL))

	_stance = stance

	if stance == Stance.ATTACK:
		_play_blow_on_body(was_guard_up)

		return

	if _pass_between(previous_stance, stance):
		return

	if stance == Stance.IDLE and ANIMATION_SPEED_BY_STANCE.has(previous_stance):
		_hands.rest_on(ANIMATION_BY_STANCE[stance], _model.idle_blend, IDLE_SETTLE_SECONDS)

		return

	if stance in [Stance.IDLE, Stance.GUARD] and _finish.leads_to(ANIMATION_BY_STANCE[stance]):
		return

	_model.play_animation(
		_hands.animation_for(ANIMATION_BY_STANCE[stance]),
		1.0,
		_model.stance_blend,
		StrideTree.carried_seconds(_model, previous_stance, stance)
	)


## A passagem de uma postura à outra que tem movimento próprio (MoveShift): pulo, queda, pouso,
## freada e arrancada. Devolve se tomou o corpo.
func _pass_between(previous: Stance, stance: Stance) -> bool:
	var speed: float = Vector2(velocity.x, velocity.z).length()
	var is_step: bool = stance in [Stance.RUN, Stance.SPRINT]

	if stance == Stance.AIRBORNE:
		if velocity.y > 0.0:
			_shift.leap(previous, speed, Vector2(_tuning.jump_blend, _tuning.fall_blend))
		else:
			_shift.fall(_tuning.fall_blend)

		return true

	if previous == Stance.AIRBORNE:
		if stance == Stance.IDLE:
			_shift.land(ANIMATION_BY_STANCE[stance], speed)
		elif is_step:
			_shift.run_on(stance)

		return stance == Stance.IDLE or is_step

	if stance == Stance.IDLE:
		return _shift.stop(previous, ANIMATION_BY_STANCE[stance], speed)

	# Virando de volta ou arrancando, trocar de passo não tira o corpo do clipe.
	if is_step and _shift.is_leaving():
		return true

	return (
		is_step
		and previous in [Stance.IDLE, Stance.GUARD]
		and lock_facing.is_zero_approx()
		and not _fighter.is_blocking()
		and _shift.start(stance, speed)
	)


func _is_free_to_turn(stance: Stance, travel_stance: Stance) -> bool:
	return (
		stance == travel_stance
		and lock_facing.is_zero_approx()
		and not _fighter.is_blocking()
		and not _fighter.is_attacking()
	)


## Pedido para trás na corrida: vira por cima do pé plantado (MoveShift).
func _turns_back(
	stance: Stance, travel_stance: Stance, ground_velocity: Vector3, asked: Vector3
) -> bool:
	return (
		_is_free_to_turn(stance, travel_stance)
		and not _caster.is_casting()
		and _shift.turn_back(stance, ground_velocity, asked, _combat.is_fighting())
	)


## Põe o corpo todo no clipe do golpe, do ponto em que o golpe já está (o jogador pode ter parado
## no meio de um soco que vinha só no tronco).
func _play_blow_on_body(was_guard_up: bool) -> void:
	var move: UnarmedFighter.Move = _fighter.current_move()
	var animation: StringName = _fighter.animation_of(move)
	var animation_speed: float = _fighter.animation_speed_of(move)
	var blend_seconds: float = _model.attack_blend if was_guard_up else _model.first_attack_blend

	blend_seconds = BlowEntry.blend_into(_model, _fighter, blend_seconds)
	_model.play_animation(animation, animation_speed, blend_seconds, _fighter.move_seconds())

	# No mergulho PlungeLegs segura o clipe num quadro dele, sem mistura.
	if _fighter.is_plunging():
		_motion.ease_pose(blend_seconds)


## Voando ou montado o corpo não leva a inclinação do passo.
func _stand_straight() -> void:
	_sway.reset()
	_model.set_sway(_sway)


## Parado de escudo erguido: o rumo em que a câmera olhava quando saiu do arco do escudo
## (PlayerCombat.SHIELD_COSINE). Com ela dentro do arco o corpo fica como está: girar sempre para a
## câmera deixava de fora a segunda mordida de um bando que mordia dos dois lados (13/12).
func _guard_facing() -> Vector3:
	var camera_forward: Vector3 = -_camera_yaw.global_basis.z
	var body_forward: Vector3 = Vector3(_model.global_basis.z.x, 0.0, _model.global_basis.z.z)

	if camera_forward.dot(body_forward.normalized()) < PlayerCombat.SHIELD_COSINE:
		_guard_turn = camera_forward

	return _guard_turn


## A magia inicial sai em um décimo de segundo: o corpo vira para ela tão depressa quanto na
## rolagem.
func _turn_rate(is_flicking: bool, has_foe: bool) -> float:
	if is_flicking:
		return _tuning.roll_turn_rate

	return SoftAim.TUNING.aim_turn_speed if has_foe else _tuning.turn_rate


func _turn_model_toward(
	direction: Vector3, delta: float, turn_rate: float = _tuning.turn_rate
) -> void:
	var share: float = minf(turn_rate * delta, 1.0)
	var target_yaw: float

	if direction.length_squared() < 0.01:
		return

	target_yaw = atan2(direction.x, direction.z)
	_model.global_rotation.y = lerp_angle(_model.global_rotation.y, target_yaw, share)
