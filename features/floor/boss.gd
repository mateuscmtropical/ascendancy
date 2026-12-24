class_name Boss
extends Creature
## Um chefe do andar (BossCatalog diz quem e com que números). É um Creature: a mira, a música, a
## câmera, as magias e a marca do golpe valem para ele como para qualquer bicho; o que muda é a
## cabeça. Espera sentado, levanta quando a luta começa (rouse), anda até o herói e escolhe um golpe
## pela distância, sem repetir o último. Cada golpe acompanha o herói até pouco antes de sair
## (COMMIT_SECONDS) e aí não vira mais: é o que faz a rolada para o lado funcionar. Depois vem a
## abertura. Apanhar muito quebra a postura; na vida em que a fase troca os grandes juram de novo
## (VOW) e ganham golpes. Um golpe pode emendar noutro sem abertura (then), e quem se cura no meio
## da luta é punido (punish). Porquês em docs/review/chefes_e_masmorras.md.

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
## Espera entre a abertura e o próximo golpe (pause no BossCatalog troca).
const PAUSE_SECONDS: Vector2 = Vector2(0.35, 0.9)
## Perto disto ele anda; de mais longe, corre.
const WALK_WITHIN: float = 6.0
const STAND_WITHIN: float = 2.4
## Dano (parte da vida) que quebra a postura, e quanto ela fica quebrada; poise_share no
## BossCatalog troca a parte.
const POISE_SHARE: float = 0.2
const BROKEN_SECONDS: float = 2.4
## O juramento de cada fase nova: o estouro no chão em VOW_BLAST.x segundos, dano y, raio z.
const VOW_SECONDS: float = 2.6
const VOW_BLAST: Vector4 = Vector4(1.5, 40.0, 4.5, 360.0)
## Na última fase a abertura encurta para isto; os avisos ficam iguais.
const LAST_PHASE_RECOVER: float = 0.85
## A lâmina risca o ar deste tempo antes do acerto até este depois.
const CUT_SPAN: Vector2 = Vector2(0.18, 0.12)

var boss_id: StringName
var phase: int = 1
## O nível em que ele luta: o do BossCatalog ou o do herói que passou dele (HeroLevel.met_by).
var level: int = 1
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
var _steps: BossSteps = BossSteps.new()
## Acertos deste golpe cuja lâmina já soou.
var _cuts_heard: int = 0
## A arma nas mãos (arms no BossCatalog, draws no golpe); vazia em quem só tem uma.
var _weapon: StringName = &""
var _poise: float = 0.0
var _health_before: float = 0.0
var _has_blasted: bool = false
## Como ele entra na fase de agora (vows no BossCatalog).
var _vow: Dictionary = {}
## Golpes na corrente de agora, contando este.
var _chain: int = 0
## O que emendou em cada golpe da última vez.
var _links: Dictionary[StringName, StringName] = {}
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
	level = _info["level"]
	species = _info["species"]
	size = _info["size"]
	boss_body.scene_path = _info.get("scene", "")
	boss_body.trappings_path = _info.get("trappings", "")
	boss_body.sheds_shield = _info.get("sheds_shield", false)
	boss_body.outfit = _info.get("outfit", {})
	boss_body.phase_shares = _info.get("phase_shares", [])
	boss_body.shown_name = _info["name"]
	_body.free()
	_body = boss_body
	vitals.free()
	vitals = BossVitals.new()
	_weapon = _info.get("arms", {}).get(phase, &"")

	if _info.has("voice"):
		_voice.free()
		_voice = (load(_info["voice"]) as GDScript).new()


func _ready() -> void:
	super()
	vitals.max_by_pool = {Vitals.Pool.HEALTH: _info["health"]}
	vitals.refill()
	vitals.changed.connect(_watch_health)
	(vitals as BossVitals).hold(boss_id, phase)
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
	BossSteps.hold_in(self, arena_center, arena_radius)
	_stick_to_ground()


## A luta começou: levanta.
func rouse() -> void:
	if _state != State.WAITING:
		return

	level = HeroLevel.met_by(prey, _info["level"])
	_enter(State.RISING)
	_boss_body().keep_bar(true)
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
	_boss_body().keep_bar(false)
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

	if boss_vitals.is_warded:
		BossStrike.ward_off(self, impact)
		_voice.cue(&"ward")

		return

	boss_vitals.passing = 1.0 if context is PlayerController else _info["magic_share"]
	boss_vitals.passing *= HeroLevel.boss_share(level)
	_health_before = vitals.value(Vitals.Pool.HEALTH)
	_is_taking_blow = true
	super(impact, context)
	_is_taking_blow = false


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
	_boss_body().arm(_weapon)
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
	return BossChain.pick(_in_reach(distance), _info["moves"], _last_move, _random)


func _in_reach(distance: float) -> Array:
	var names: Array = BossCatalog.moves_in_reach(boss_id, phase, distance, _wants_punish, _weapon)

	return BossChain.against(names, _info["moves"], self, prey)


func _start_move(move: StringName, is_chained: bool = false) -> void:
	var before: StringName = _last_move if is_chained else &""

	_move = _info["moves"][move]
	_last_move = move
	_weapon = _move.get("draws", _weapon)
	_chain = _chain + 1 if is_chained else 1
	_wants_punish = false
	_strikes_done = 0
	_cuts_heard = 0
	_steps.restart()
	_enter(State.MOVE)
	_clock = _move.get("link", 0.0) if is_chained else 0.0
	_boss_body().perform(move, _next_strike().x - _clock, _clock, before)
	_voice.sound(CreatureVoice.Phase.WINDUP)
	move_started.emit(move)


func _perform(delta: float) -> void:
	var strikes: Array = _move["strikes"]
	var until_strike: float = seconds_to_strike()
	var carry: float = _move.get("carry", CUT_SPAN.y)
	var rage: Dictionary = BossCatalog.rage_of(boss_id, phase)

	_steps.advance(self, _boss_body(), _move, _clock, delta, _distance_to_prey())

	if until_strike > _info.get("commit", COMMIT_SECONDS) and until_strike < INF:
		_track(delta)

	_boss_body().cut(BossStrike.is_cutting(strikes, _clock, CUT_SPAN))

	if until_strike <= CUT_SPAN.x and _cuts_heard == _strikes_done:
		_cuts_heard += 1
		_voice.cue(&"cut")

	if until_strike <= 0.0:
		_land(
			BossStrike.angered(_next_strike(), rage),
			_move.get("slams", false) and _strikes_done == strikes.size() - 1
		)
		_strikes_done += 1
		_warn_again(strikes)

	if _strikes_done >= strikes.size() and _clock >= strikes[-1].x + carry:
		_boss_body().cut(false)
		_follow_up()


## Depois do último acerto: o golpe emendado (then) sai na hora; sem ele, a abertura.
func _follow_up() -> void:
	var options: Array = _move.get("then", {}).get(phase, [])
	var move: StringName = _last_move
	var next: StringName = &""
	var rage: Dictionary = BossCatalog.rage_of(boss_id, phase)

	if _chain < _info.get("chain", {}).get(phase, 1):
		next = BossChain.follow(
			options,
			_in_reach(_distance_to_prey()),
			_info["moves"],
			_links.get(move, &""),
			_random,
			rage.get("go_on", BossChain.GO_ON)
		)

	if next != &"":
		_links[move] = next
		_start_move(next, true)

		return

	if not rage.is_empty():
		_lose_breath(rage)

		return

	_open_for(State.OPEN, _move["recover"] * _recover_share() - _move.get("carry", CUT_SPAN.y))


## O fim da corrente no berserk: ele perde o fôlego e fica aberto.
func _lose_breath(rage: Dictionary) -> void:
	_open_for(State.OPEN, rage["opening"])
	_boss_body().perform(rage["winded"][_weapon], rage["opening"], 0.0, _last_move)
	_voice.cue(&"winded")


## Corpo sem o clipe do golpe: cada acerto seguinte tem o ataque da espécie de novo como aviso.
func _warn_again(strikes: Array) -> void:
	if _strikes_done < strikes.size():
		_boss_body().warn_again(_last_move, strikes[_strikes_done].x - _clock, _strikes_done)


func _land(strike: Vector4, is_slam: bool) -> void:
	_voice.sound(CreatureVoice.Phase.STRIKE)
	BossStrike.land(self, prey, strike, is_slam)

	if is_slam:
		_voice.cue(&"slam")


func _stay_open(_delta: float) -> void:
	var rage: Dictionary = BossCatalog.rage_of(boss_id, phase)
	var pause: Vector2 = rage.get("pause", _info.get("pause", PAUSE_SECONDS))

	if _clock < _open_seconds:
		return

	_pause = 0.0 if _wants_punish else _random.randf_range(pause.x, pause.y)
	_boss_body().settle()
	_enter(State.CHASE)


## A vida mudou: na parte que o catálogo marca, a fase troca, seja qual for o golpe que a tirou.
func _watch_health() -> void:
	if is_fighting() and (vitals as BossVitals).is_phase_over(boss_id, phase):
		_start_vow()


## A fase nova: ele jura de novo, o chão estoura em volta e a arma acende.
func _start_vow() -> void:
	phase += 1
	(vitals as BossVitals).is_warded = BossCatalog.has_stacked_bar(boss_id)
	_vow = _info.get("vows", {}).get(phase, {})
	_has_blasted = _vow.get("is_quiet", false)
	_poise = _full_poise()
	_boss_body().cut(false)
	_boss_body().hop(0.0)
	_enter(State.VOW)
	_boss_body().perform(_vow.get("clip", VOW_CLIP), VOW_BLAST.x)
	_voice.sound(CreatureVoice.Phase.WINDUP)
	phase_changed.emit(phase)


func _swear(_delta: float) -> void:
	if not _has_blasted and _clock >= VOW_BLAST.x:
		_has_blasted = true
		_boss_body().kindle()
		_voice.cue(&"roar")
		_land(VOW_BLAST, true)

	if _clock >= _vow.get("seconds", VOW_SECONDS):
		_end_vow()


func _end_vow() -> void:
	(vitals as BossVitals).is_warded = false
	(vitals as BossVitals).hold(boss_id, phase)
	_weapon = _info.get("arms", {}).get(phase, &"")
	_boss_body().arm(_weapon)
	_boss_body().settle()
	_enter(State.CHASE)


func _recover_share() -> float:
	return LAST_PHASE_RECOVER if phase > 1 and phase == _info["phases"] else 1.0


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
	var turn: float = _info.get("turn", TRACK_TURN) * delta

	# No mundo, não no pai: a masmorra é montada girada meia volta, e ele batia de costas.
	global_rotation.y = rotate_toward(global_rotation.y, atan2(to_prey.x, to_prey.z), turn)


func _full_poise() -> float:
	return _info["health"] * _info.get("poise_share", POISE_SHARE)


func _boss_body() -> BossBody:
	return _body as BossBody


func _die() -> void:
	_voice.cue(&"fall")
	_boss_body().cut(false)
	_boss_body().hop(0.0)
	get_tree().call_group(PlayerCombat.XP_GROUP, &"earn_xp", _info["xp"])
	set_physics_process(false)
	remove_from_group(Destruction.WORLD_IMPACT_GROUP)
	died.emit(self)
	_body.die(_random.randi(), queue_free)
