class_name Boss
extends Creature
## Um chefe do andar (BossCatalog diz quem e com que números). É um Creature: a mira, a música, a
## câmera, as magias e a marca do golpe valem para ele como para qualquer bicho; o que muda é a
## cabeça. Espera sentado, levanta quando a luta começa (rouse), anda até o herói e escolhe um golpe
## pela distância, sem repetir o último. Cada golpe acompanha o herói até pouco antes de sair
## (COMMIT_SECONDS) e aí não vira mais: é o que faz a rolada para o lado funcionar. Depois vem a
## abertura. Apanhar muito quebra a postura; na metade da vida os grandes juram de novo (VOW) e
## ganham golpes. Um golpe pode emendar noutro sem abertura (then), e quem se cura no meio da luta
## é punido (punish). Porquês em docs/review/chefes_e_masmorras.md.

signal phase_changed(phase: int)
signal move_started(move: StringName)

enum State { WAITING, RISING, CHASE, MOVE, OPEN, BROKEN, VOW }

const WAITING_CLIP: StringName = &"Waiting"
const RISE_CLIP: StringName = &"Rise"
const BROKEN_CLIP: StringName = &"Broken"
const VOW_CLIP: StringName = &"Vow"
const RISE_SECONDS: float = 2.4
## Daqui para o acerto ele não vira mais para o herói: meia rolada (0,5 s) já tira o herói da linha.
const COMMIT_SECONDS: float = 0.3
## Quanto vira por segundo acompanhando o herói no aviso (rad).
const TRACK_TURN: float = 3.6
## O avanço do golpe para a isto do herói, para a lâmina e não o corpo chegar nele.
const STOP_SHORT: float = 1.9
## Espera entre a abertura e o próximo golpe (pause no BossCatalog troca).
const PAUSE_SECONDS: Vector2 = Vector2(0.35, 0.9)
## Perto disto ele anda; de mais longe, corre.
const WALK_WITHIN: float = 6.0
const STAND_WITHIN: float = 2.4
## Dano (parte da vida) que quebra a postura, e quanto ela fica quebrada; poise_share no
## BossCatalog troca a parte.
const POISE_SHARE: float = 0.2
const BROKEN_SECONDS: float = 2.4
## O juramento da fase 2: o estouro no chão em VOW_BLAST.x segundos, dano y, raio z.
const VOW_SECONDS: float = 2.6
const VOW_BLAST: Vector4 = Vector4(1.5, 40.0, 4.5, 360.0)
## Na fase 2 a abertura encurta para isto; os avisos ficam iguais.
const SECOND_PHASE_RECOVER: float = 0.85
## A lâmina risca o ar deste tempo antes do acerto até este depois.
const CUT_SPAN: Vector2 = Vector2(0.18, 0.12)
const STRIKE_HEIGHT: float = 1.0
## Com folga, para a energia chegar inteira ao peito do herói.
const HIT_RADIUS: float = 0.6
const SLAM_DUST_HEIGHT: float = 2.2

var boss_id: StringName
var phase: int = 1
## A arena: ele não sai deste círculo (raio 0, sem limite).
var arena_center: Vector3
var arena_radius: float = 0.0

var _info: Dictionary = {}
var _state: State = State.WAITING
## Segundos no estado de agora.
var _clock: float = 0.0
var _move: Dictionary = {}
var _last_move: StringName = &""
var _strikes_done: int = 0
var _open_seconds: float = 0.0
var _pause: float = 0.0
var _step_speeds: Array[float] = []
var _poise: float = 0.0
var _health_before: float = 0.0
var _has_blasted: bool = false
## O golpe de agora veio emendado: ele não emenda de novo.
var _is_chained: bool = false
## O herói se curou: o próximo golpe sai sem espera e, se algum alcança, é um que fecha distância.
var _wants_punish: bool = false
## Enquanto um golpe chega: chefe não tem broquel (CreatureBlows só o dá a quem não está ocupado).
var _is_taking_blow: bool = false
var _act_by_state: Dictionary[State, Callable] = {
	State.WAITING: _wait,
	State.RISING: _rise,
	State.CHASE: _chase,
	State.MOVE: _perform,
	State.OPEN: _stay_open,
	State.BROKEN: _stay_open,
	State.VOW: _swear,
}


func _init(id: StringName = &"boss_2") -> void:
	var boss_body: BossBody = BossBody.new()

	boss_id = id
	_info = BossCatalog.of(id)
	species = _info["species"]
	size = _info["size"]
	boss_body.scene_path = _info.get("scene", "")
	boss_body.trappings_path = _info.get("trappings", "")
	boss_body.sheds_shield = _info.get("sheds_shield", false)
	boss_body.outfit = _info.get("outfit", {})
	_body.free()
	_body = boss_body
	vitals.free()
	vitals = BossVitals.new()


func _ready() -> void:
	super()
	vitals.max_by_pool = {Vitals.Pool.HEALTH: _info["health"]}
	vitals.refill()
	_poise = _full_poise()
	_boss_body().rest(WAITING_CLIP)


func _physics_process(delta: float) -> void:
	var act: Callable = _act_by_state[_state]

	_seconds += delta
	_clock += delta
	_pause = maxf(_pause - delta, 0.0)

	if is_fighting() and prey != null:
		PlayerCombat.feel_hunted(prey, self)

	act.call(delta)
	_body.follow(delta, vitals.share(Vitals.Pool.HEALTH), _ground_speed, _info["speed"].x)
	_ground_speed = 0.0
	_keep_apart()
	_hold_in_arena()
	_stick_to_ground()


## A luta começou: levanta.
func rouse() -> void:
	if _state != State.WAITING:
		return

	_enter(State.RISING)
	_boss_body().perform(RISE_CLIP, RISE_SECONDS)
	_voice.sound(CreatureVoice.Phase.WINDUP)


## O herói se curou no meio da luta: sem espera, e o próximo golpe fecha distância (as adagas da
## Margit e o salto do Artorias em quem bebe).
func punish() -> void:
	_pause = 0.0
	_wants_punish = true


## O herói caiu: para onde está, sem bater em mais ninguém.
func stand_down() -> void:
	_enter(State.WAITING)
	_boss_body().cut(false)
	_boss_body().hop(0.0)
	_boss_body().settle()


func state() -> State:
	return _state


func is_fighting() -> bool:
	return _state != State.WAITING and not vitals.is_dead()


## O nome do golpe de agora (vazio fora de um).
func current_move() -> StringName:
	return _last_move if _state == State.MOVE else &""


## Quanto falta para o próximo acerto do golpe de agora; INF sem nenhum a caminho.
func seconds_to_strike() -> float:
	if _state == State.VOW and not _has_blasted:
		return VOW_BLAST.x - _clock

	if _state != State.MOVE or _strikes_done >= _move["strikes"].size():
		return INF

	return _next_strike().x - _clock


## Até onde chega o próximo acerto, contando o que ele ainda vai avançar até lá.
func strike_reach() -> float:
	var reach: float = VOW_BLAST.z

	if _state == State.VOW or seconds_to_strike() == INF:
		return reach

	reach = _next_strike().z

	for step: Vector3 in _move.get("steps", []):
		if step.y > _clock and step.y <= _next_strike().x:
			reach += step.z

	return reach


func is_winding_up() -> bool:
	return _is_taking_blow or seconds_to_strike() < INF


func is_recovering() -> bool:
	return _state in [State.OPEN, State.BROKEN]


func take_world_impact(impact: Impact, context: Node3D) -> void:
	var boss_vitals: BossVitals = vitals as BossVitals

	# Sentado ele não luta: de fora da arena não se tira vida dele.
	if not is_fighting():
		return

	boss_vitals.passing = 1.0 if context is PlayerController else _info["magic_share"]
	boss_vitals.passing *= HeroLevel.boss_share(boss_id)
	_health_before = vitals.value(Vitals.Pool.HEALTH)
	_is_taking_blow = true
	super(impact, context)
	_is_taking_blow = false

	if not vitals.is_dead() and _is_due_to_swear():
		_start_vow()


## O golpe tira da postura o que tirou da vida; quebrada, ele fica aberto.
func _stagger(_is_blocked: bool, _forced: float = 0.0) -> void:
	var damage: float = _health_before - vitals.value(Vitals.Pool.HEALTH)

	if vitals.is_dead() or _state in [State.BROKEN, State.VOW, State.RISING]:
		return

	_poise -= damage

	if _poise > 0.0:
		return

	_poise = _full_poise()
	_open_for(State.BROKEN, BROKEN_SECONDS)
	_boss_body().hop(0.0)
	_boss_body().perform(BROKEN_CLIP, BROKEN_SECONDS)


func _wait(_delta: float) -> void:
	pass


func _rise(delta: float) -> void:
	_track(delta)

	if _clock >= RISE_SECONDS:
		_enter(State.CHASE)


func _chase(delta: float) -> void:
	var to_prey: Vector3 = _flat(prey.global_position - global_position)
	var distance: float = to_prey.length()
	var speed: Vector2 = _info["speed"]
	var move: StringName = &""

	if _pause <= 0.0:
		move = pick_move(distance)

	if move != &"":
		_start_move(move)

		return

	if distance <= STAND_WITHIN:
		_track(delta)

		return

	_move_along(to_prey, speed.x if distance < WALK_WITHIN else speed.y, delta)


## Um golpe da fase que alcança a esta distância, sorteado pelo peso; o último só se for o único.
func pick_move(distance: float) -> StringName:
	var names: Array = BossCatalog.moves_in_reach(boss_id, phase, distance, _wants_punish)
	var fresh: Array = names.filter(func(move: StringName) -> bool: return move != _last_move)
	var choices: Array = fresh if not fresh.is_empty() else names
	var weights: PackedFloat32Array = PackedFloat32Array()

	if choices.is_empty():
		return &""

	for move: StringName in choices:
		weights.append(_info["moves"][move].get("weight", 1.0))

	return choices[_random.rand_weighted(weights)]


func _start_move(move: StringName, is_chained: bool = false) -> void:
	_move = _info["moves"][move]
	_last_move = move
	_is_chained = is_chained
	_wants_punish = false
	_strikes_done = 0
	_step_speeds.clear()
	_enter(State.MOVE)
	_boss_body().perform(move, _next_strike().x)
	_voice.sound(CreatureVoice.Phase.WINDUP)
	move_started.emit(move)


func _perform(delta: float) -> void:
	var strikes: Array = _move["strikes"]
	var until_strike: float = seconds_to_strike()

	_advance(delta)

	if until_strike > COMMIT_SECONDS and until_strike < INF:
		_track(delta)

	_boss_body().cut(_is_blade_cutting())

	if until_strike <= 0.0:
		_land(_next_strike(), _move.get("slams", false) and _strikes_done == strikes.size() - 1)
		_strikes_done += 1
		_warn_again(strikes)

	if _strikes_done >= strikes.size() and _clock >= strikes[-1].x + CUT_SPAN.y:
		_boss_body().cut(false)
		_follow_up()


## Depois do último acerto: o golpe emendado (then) sai na hora; sem ele, a abertura.
func _follow_up() -> void:
	var next: StringName = &"" if _is_chained else _move.get("then", {}).get(phase, &"")

	if next != &"":
		_start_move(next, true)

		return

	_open_for(State.OPEN, _move["recover"] * _recover_share() - CUT_SPAN.y)


## Corpo sem o clipe do golpe: cada acerto seguinte tem o ataque da espécie de novo como aviso.
func _warn_again(strikes: Array) -> void:
	if _strikes_done < strikes.size():
		_boss_body().warn_again(_last_move, strikes[_strikes_done].x - _clock, _strikes_done)


## A lâmina corta perto de cada acerto, antes e depois.
func _is_blade_cutting() -> bool:
	for strike: Vector4 in _move["strikes"]:
		if _clock >= strike.x - CUT_SPAN.x and _clock <= strike.x + CUT_SPAN.y:
			return true

	return false


## Os avanços do golpe: cada um leva o chefe até perto do herói, sem passar da distância dele; a
## velocidade sai de onde o herói está quando o avanço começa.
func _advance(delta: float) -> void:
	var steps: Array = _move.get("steps", [])

	for index in steps.size():
		var step: Vector3 = steps[index]

		if _clock < step.x or _clock - delta >= step.y:
			continue

		if index >= _step_speeds.size():
			_step_speeds.append(_gap_to(step.z) / (step.y - step.x))

		global_position += CreatureShape.slide_past_walls(
			self, global_basis.z * _step_speeds[index] * delta
		)
		_hop_along(step)


func _gap_to(furthest: float) -> float:
	return clampf(_distance_to_prey() - STOP_SHORT, 0.0, furthest)


func _hop_along(step: Vector3) -> void:
	var share: float = clampf(inverse_lerp(step.x, step.y, _clock), 0.0, 1.0)

	if _move.has("hop"):
		_boss_body().hop(sin(share * PI) * _move["hop"])


## O acerto: pega o herói se ele está no alcance e dentro do arco; a poeira sobe onde a arma bate.
func _land(strike: Vector4, is_slam: bool) -> void:
	var to_prey: Vector3 = _flat(prey.global_position - global_position)
	var forward: Vector3 = global_basis.z
	var is_ring: bool = strike.w >= 360.0
	var is_in_arc: bool = is_ring or forward.angle_to(to_prey) <= deg_to_rad(strike.w * 0.5)
	var direction: Vector3 = to_prey.normalized() if not to_prey.is_zero_approx() else forward
	var chest: Vector3 = prey.global_position + Vector3.UP * STRIKE_HEIGHT

	_voice.sound(CreatureVoice.Phase.STRIKE)

	if is_slam:
		_raise_dust(global_position + (Vector3.ZERO if is_ring else forward * strike.z * 0.7))

	if to_prey.length() > strike.z or not is_in_arc or PlayerCombat.is_fallen(prey):
		return

	# Lá no alto (pulo de montaria, voo do modo GM) o golpe passa por baixo.
	if absf(prey.global_position.y - global_position.y) > strike.z:
		return

	Destruction.strike(Impact.new(chest, direction, HIT_RADIUS, strike.y), self)


func _raise_dust(point: Vector3) -> void:
	FallDust.burst(get_parent(), point, SLAM_DUST_HEIGHT)


func _stay_open(_delta: float) -> void:
	var pause: Vector2 = _info.get("pause", PAUSE_SECONDS)

	if _clock < _open_seconds:
		return

	_pause = 0.0 if _wants_punish else _random.randf_range(pause.x, pause.y)
	_boss_body().settle()
	_enter(State.CHASE)


func _is_due_to_swear() -> bool:
	var is_hurt_enough: bool = (
		vitals.share(Vitals.Pool.HEALTH) <= BossCatalog.second_phase_of(boss_id)
	)

	return phase < _info["phases"] and is_hurt_enough


## A segunda fase: ele jura de novo, o chão estoura em volta e a arma acende.
func _start_vow() -> void:
	phase = 2
	_has_blasted = false
	_poise = _full_poise()
	_boss_body().cut(false)
	_boss_body().hop(0.0)
	_enter(State.VOW)
	_boss_body().perform(VOW_CLIP, VOW_BLAST.x)
	_voice.sound(CreatureVoice.Phase.WINDUP)
	phase_changed.emit(phase)


func _swear(_delta: float) -> void:
	if not _has_blasted and _clock >= VOW_BLAST.x:
		_has_blasted = true
		_boss_body().kindle()
		_land(VOW_BLAST, true)

	if _clock >= VOW_SECONDS:
		_boss_body().settle()
		_enter(State.CHASE)


func _recover_share() -> float:
	return SECOND_PHASE_RECOVER if phase > 1 else 1.0


func _open_for(open_state: State, seconds: float) -> void:
	_boss_body().cut(false)
	_open_seconds = seconds
	_enter(open_state)


func _enter(next: State) -> void:
	_state = next
	_clock = 0.0


func _next_strike() -> Vector4:
	return _move["strikes"][_strikes_done]


## Vira para o herói, devagar o bastante para ele sair da linha.
func _track(delta: float) -> void:
	var to_prey: Vector3 = prey.global_position - global_position

	rotation.y = rotate_toward(rotation.y, atan2(to_prey.x, to_prey.z), TRACK_TURN * delta)


func _hold_in_arena() -> void:
	var offset: Vector3 = _flat(global_position - arena_center)
	var edge: float = arena_radius - body_size().x

	if arena_radius > 0.0 and offset.length() > edge:
		global_position -= offset.normalized() * (offset.length() - edge)


func _full_poise() -> float:
	return _info["health"] * _info.get("poise_share", POISE_SHARE)


func _boss_body() -> BossBody:
	return _body as BossBody


func _die() -> void:
	_boss_body().cut(false)
	_boss_body().hop(0.0)
	get_tree().call_group(PlayerCombat.XP_GROUP, &"earn_xp", _info["xp"])
	set_physics_process(false)
	remove_from_group(Destruction.WORLD_IMPACT_GROUP)
	died.emit(self)
	_body.die(_random.randi(), queue_free)
