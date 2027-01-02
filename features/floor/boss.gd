class_name Boss
extends Creature
## Um chefe do andar (BossCatalog diz quem e com que números). É um Creature com outra cabeça: a
## mira, a música, as magias e a marca do golpe valem para ele. Espera sentado, levanta quando a
## luta começa (rouse, BossEntrance), vai até o herói e escolhe um golpe pela distância, sem
## repetir o último.
## Cada golpe acompanha o herói até pouco antes de sair (COMMIT_SECONDS) e aí não vira mais: a
## rolada para o lado funciona. Depois vem a abertura. Apanhar muito quebra a postura; na fase nova
## ele jura de novo (VOW) e ganha golpes. Porquês: docs/review/chefes_e_masmorras.md.

@warning_ignore("unused_signal")
signal phase_changed(phase: int)
signal move_started(move: StringName)
## Um acerto dele chegou, pegue alguém ou não (BossCatalog: segundo, força, alcance, arco).
signal landed(strike: Vector4)

enum State { WAITING, RISING, CHASE, MOVE, OPEN, BROKEN, VOW, DEAD, MARCH }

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
## Com a postura quebrada, o golpe do herói dói isto a mais.
const BROKEN_SCALE: float = 1.4
## A lâmina risca o ar deste tempo antes do acerto até este depois.
const CUT_SPAN: Vector2 = Vector2(0.18, 0.12)

var boss_id: StringName
var phase: int = 1
## O nível em que ele luta: o do BossCatalog ou o do herói que passou dele (HeroLevel.met_by).
var level: int = 1
## A sala onde ele luta e de onde não sai (nenhuma, sem limite).
var room: BossRoom
## O acerto de agora se apara com o escudo na hora (TimelyDefence); o que pega em volta toda, não.
var is_deflectable: bool = false
## Correndo por baixo do herói (BogDive): os corpos não se empurram.
var is_sunk: bool = false

var _info: Dictionary = {}
var _state: State = State.WAITING
## Segundos no estado de agora.
var _clock: float = 0.0
var _move: Dictionary = {}
var _last_move: StringName = &""
## O clipe do golpe de agora: o do nome dele, ou o de outro que ele usa ("clip").
var _clip: StringName = &""
var _strikes_done: int = 0
var _open_seconds: float = 0.0
var _pause: float = 0.0
var _steps: BossSteps = BossSteps.new()
var _tempo: BossTempo = BossTempo.new()
var _footing: BossFooting = BossFooting.new()
var _entrance: BossEntrance = BossEntrance.new()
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
## Acertos deste golpe já avisados com o brilho (StrikeGlint).
var _glints_shown: int = 0
## Enquanto um golpe chega: chefe não tem broquel (CreatureBlows só o dá a quem não está ocupado).
var _is_taking_blow: bool = false
var _act_by_state: Dictionary[State, Callable] = {
	State.WAITING: func(_delta: float) -> void: pass,
	State.RISING: _entrance.rise.bind(self),
	State.MARCH: _entrance.march.bind(self),
	State.CHASE: _chase,
	State.MOVE: _perform,
	State.OPEN: _stay_open,
	State.BROKEN: _stay_open,
	State.VOW: BossVow.swear.bind(self),
}


func _init(id: StringName = &"boss_2") -> void:
	var boss_body: BossBody = BossBody.new()

	super(boss_body)
	boss_id = id
	_info = BossCatalog.of(id)
	level = _info["level"]
	species = _info["species"]
	size = _info["size"]
	boss_body.wear(_info)
	vitals.free()
	vitals = BossVitals.new()
	_weapon = _info.get("arms", {}).get(phase, &"")

	if _info.has("voice"):
		_voice.free()
		_voice = (load(_info["voice"]) as GDScript).new()
		_voice.set(&"sounds", _info.get("sounds", {}))


func _ready() -> void:
	super()
	vitals.max_by_pool = {Vitals.Pool.HEALTH: _info["health"]}
	vitals.refill()
	vitals.changed.connect(BossVow.watch_health.bind(self))
	(vitals as BossVitals).hold(boss_id, phase)
	_poise = _full_poise()
	_boss_body().rest(WAITING_CLIP)


func _arts() -> Dictionary:
	return {}


func _physics_process(delta: float) -> void:
	if _state == State.DEAD or HitFreeze.is_held(self):
		return
	var act: Callable = _act_by_state[_state]
	var walk: float = _info["speed"].x

	_seconds += delta
	_clock += _tempo.advance(self, delta) if _state == State.MOVE else delta
	_pause = maxf(_pause - delta, 0.0)

	if is_fighting() and prey != null:
		PlayerCombat.feel_hunted(prey, self)

	act.call(delta)
	_body.follow(delta, vitals.share(Vitals.Pool.HEALTH), _ground_speed, walk, _footing.steps())
	_ground_speed = 0.0

	if not is_sunk:
		_keep_apart()

	BossSteps.hold_in(self, room)
	_stick_to_ground()


## A luta começou: levanta.
func rouse() -> void:
	if _state != State.WAITING:
		return

	level = HeroLevel.met_by(prey, _info["level"])
	_enter(State.RISING)
	if _voice is KnightVoice:
		_voice.cue(&"rise")
	_boss_body().perform(RISE_CLIP, BossEntrance.seconds_of(self))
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


func move_seconds() -> float:
	return _clock


## Onde fica a mão que não segura a arma.
func free_hand() -> Vector3:
	return _boss_body().hand_spot()


## Quanto falta para o próximo acerto do golpe de agora; INF sem nenhum a caminho.
func seconds_to_strike() -> float:
	if _state == State.VOW and not _has_blasted:
		return VOW_BLAST.x - _clock

	if _state != State.MOVE or _strikes_done >= _move["strikes"].size():
		return INF

	return (_next_strike().x - _clock) / _tempo.pace


## Até onde chega o próximo acerto, contando o que ele ainda vai avançar até lá.
func strike_reach() -> float:
	if _state == State.VOW or seconds_to_strike() == INF:
		return VOW_BLAST.z

	return BossStrike.reach_of(_next_strike(), _move, _clock)


## O próximo acerto se apara com o escudo na hora (TimelyDefence).
func is_next_deflectable() -> bool:
	return _state == State.MOVE and seconds_to_strike() < INF and _next_strike().w < 360.0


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
	boss_vitals.passing *= BROKEN_SCALE if _state == State.BROKEN else 1.0
	_health_before = vitals.value(Vitals.Pool.HEALTH)
	_is_taking_blow = true
	super(impact, context)
	_is_taking_blow = false


## O golpe tira da postura o que tirou da vida; quebrada, ele fica aberto.
func _stagger(_is_blocked: bool, _forced: float = 0.0, author: Node = null) -> void:
	_drain_poise(_health_before - vitals.value(Vitals.Pool.HEALTH), author)
	_footing.take_blow(self)


## O herói se defendeu na hora: parte da postura cheia vai embora.
func lose_poise(share: float) -> void:
	_drain_poise(_full_poise() * share)


## A carga que cai (FallingLoad) leva de uma vez toda a postura que resta.
func break_posture() -> void:
	_drain_poise(_poise)


## author: quem bateu; sem ele (a defesa na hora, a carga que caiu), vale o herói que ele enfrenta.
## Toda quebra passa por aqui: a Força pedida por um chefe se confere só neste ponto.
func _drain_poise(amount: float, author: Node = null) -> void:
	if not is_fighting() or _state in [State.BROKEN, State.VOW, State.RISING]:
		return

	if not CreatureBlows.can_stun_boss(boss_id, author if author != null else prey):
		return

	_poise -= amount

	if _poise > 0.0:
		return

	_poise = _full_poise()
	_open_for(State.BROKEN, BROKEN_SECONDS)
	_boss_body().hop(0.0)
	_boss_body().arm(_weapon)
	_boss_body().perform(BROKEN_CLIP, BROKEN_SECONDS)
	if get_parent() != null:
		var broken := KeepSounds.pick(self, "armor_break", BlowSounds.GUARD_BROKEN)
		BlowSounds.play(get_parent(), broken, global_position + Vector3.UP * 1.3, 3.0)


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

	if distance < (WALK_WITHIN if _pause > 0.0 else STAND_WITHIN):
		_footing.shift(self, delta)

		return

	_move_along(to_prey, speed.x if distance < WALK_WITHIN else speed.y, delta)


## Um golpe da fase que alcança a esta distância, sorteado pelo peso; o último só se for o único.
func pick_move(distance: float) -> StringName:
	var last: StringName = BossChain.opener(_last_move, _info["moves"])

	return BossChain.pick(_in_reach(distance), _info["moves"], last, _random, prey)


func _in_reach(distance: float) -> Array:
	var names: Array = BossCatalog.moves_in_reach(boss_id, phase, distance, _wants_punish, _weapon)

	return BossChain.against(names, _info["moves"], self, prey)


func _start_move(move: StringName, is_chained: bool = false) -> void:
	var before: StringName = _clip if is_chained else &""

	_move = _info["moves"][move]
	_clip = _move.get("clip", move)
	_last_move = move
	_weapon = _move.get("draws", _weapon)
	_chain = _chain + 1 if is_chained else 1
	_wants_punish = false
	_strikes_done = 0
	_cuts_heard = 0
	_glints_shown = 0
	_steps.restart(_info.get("stance", 0.0))
	_enter(State.MOVE)
	_clock = _move.get("link", 0.0) if is_chained else 0.0
	_tempo.start(_info, phase, _move, _random)
	_boss_body().perform(_clip, _next_strike().x - _clock, _clock, before)
	_voice.sound(CreatureVoice.Phase.WINDUP)
	move_started.emit(move)


func _perform(delta: float) -> void:
	var strikes: Array = _move["strikes"]
	var until_strike: float = seconds_to_strike()
	var carry: float = _move.get("carry", CUT_SPAN.y)
	var rage: Dictionary = BossCatalog.rage_of(boss_id, phase)

	_steps.advance(self, _boss_body(), _move, _clock, _tempo.step, _distance_to_prey())
	_boss_body().tread(delta, until_strike)
	var commit: float = _move.get("commit", _info.get("commit", COMMIT_SECONDS))
	if _strikes_done > 0 and _strikes_done < strikes.size():
		commit = minf(commit, (strikes[_strikes_done].x - strikes[_strikes_done - 1].x) * 0.5)
	if until_strike > commit and until_strike < INF:
		_track(delta)

	_boss_body().cut(BossStrike.is_cutting(strikes, _clock, CUT_SPAN))

	if until_strike <= StrikeGlint.AHEAD and _glints_shown == _strikes_done:
		_glints_shown += 1
		_boss_body().glint(_next_strike())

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
	var next: StringName = BossChain.next(self)
	var rage: Dictionary = BossCatalog.rage_of(boss_id, phase)

	if next != &"":
		_links[_last_move] = next
		_start_move(next, true)

		return

	_open_for(
		State.OPEN,
		rage.get("opening", _move["recover"] * _recover_share() - _move.get("carry", CUT_SPAN.y))
	)


## Corpo sem o clipe do golpe: cada acerto seguinte tem o ataque da espécie de novo como aviso.
func _warn_again(strikes: Array) -> void:
	if _strikes_done < strikes.size():
		_boss_body().warn_again(_last_move, strikes[_strikes_done].x - _clock, _strikes_done)


func _land(strike: Vector4, is_slam: bool) -> void:
	_voice.sound(CreatureVoice.Phase.STRIKE)
	is_deflectable = strike.w < 360.0
	BossStrike.land(self, prey, strike, is_slam, not _move.get("own_dust", false))
	is_deflectable = false
	landed.emit(strike)

	if is_slam:
		_voice.cue(&"slam")


func _stay_open(delta: float) -> void:
	var rage: Dictionary = BossCatalog.rage_of(boss_id, phase)
	var pause: Vector2 = rage.get("pause", _info.get("pause", PAUSE_SECONDS))

	if _state == State.OPEN and _footing.leaves(self, delta):
		return

	if _clock < _open_seconds:
		return

	_pause = 0.0 if _wants_punish else _random.randf_range(pause.x, pause.y)
	_boss_body().settle()
	_enter(State.CHASE)


func _recover_share() -> float:
	return LAST_PHASE_RECOVER if phase > 1 and phase == _info["phases"] else 1.0


func _open_for(open_state: State, seconds: float) -> void:
	_boss_body().cut(false)
	_open_seconds = seconds
	_footing.begin(_random)
	_enter(open_state)


func _enter(next: State) -> void:
	_boss_body().is_marching = _boss_body().is_marching and next == State.MARCH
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
	# End the move for BossHazards and clear the queued clip before Death finishes.
	_enter(State.DEAD)
	_boss_body().settle()
	_voice.cue(&"fall")
	_boss_body().cut(false)
	_boss_body().hop(0.0)
	get_tree().call_group(PlayerCombat.XP_GROUP, &"earn_xp", _info["xp"])
	set_physics_process(false)
	remove_from_group(Destruction.WORLD_IMPACT_GROUP)
	died.emit(self)
	_blows.show_death(self, _random.randi(), _was_burned)
