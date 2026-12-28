class_name FireballSpell
extends Node3D
## Magia da bola de fogo do jogador. Escolhida na roda (SpellWheel), segurar o clique carrega: uma
## bola de fogo (Fireball) nasce na frente da palma da mão que vai à frente e cresce enquanto o
## mana junta, com um crepitar grave em laço que sobe de volume e de tom com a carga; a outra mão
## chega e a bola passa para a frente das duas palmas (hand_point); cheia, fica esperando. Soltar
## arremessa: o crepitar some, as palmas empurram (THROW_SECONDS), a bola sai com um estalo de
## ignição e voa rugindo (o rugido vai com ela) reta para o ponto mirado (aim_at, posto por quem
## controla o jogador; a magia não lê a câmera) ou, sem mira, para a frente do corpo. No que bater
## explode com a energia da carga (Fireball).

signal charge_started
signal released(energy: float)
signal fizzled
## A carga chegou ao máximo agora (uma vez por carga): toca o aviso e a bola dá um clarão.
signal fully_charged
signal exploded(impact: Impact)

const MIN_ENERGY: float = 200.0
const MAX_ENERGY: float = 1600.0
const FULL_CHARGE_SECONDS: float = 2.0
## Soltar antes disso apaga a bola sem arremessar.
const MIN_CHARGE_SECONDS: float = 0.2
## Entre soltar e a bola sair: as palmas cedem um pouco e empurram (o empurrão de
## combat/Cast_Fireball_Release chega em 0,15 s).
const THROW_SECONDS: float = 0.15
## Uma mão até TOGETHER_GAP atrás da outra segura a bola junto (ela fica na frente das duas);
## mais de APART_GAP atrás, só a da frente segura (na guarda a de trás já está 0,17 m atrás).
const TOGETHER_GAP: float = 0.06
const APART_GAP: float = 0.16
## A bola encosta quase na palma: o osso da mão é o pulso, a palma fica um pouco acima e à frente.
const PALM_LIFT: float = 0.05
const PALM_GAP: float = 0.07
## Sem modelo com mãos (testes), a bola fica aqui, na frente do peito, no espaço de quem dá o
## "para frente".
const HAND_FALLBACK: Vector3 = Vector3(0.0, 1.25, 0.8)
## Mira mais perto que isso da bola não dá rumo: vale a frente do corpo.
const MIN_AIM_DISTANCE: float = 1.5
const CHARGE_QUIET_DB: float = -17.0
const CHARGE_LOUD_DB: float = -5.0
## O crepitar da carga sobe de tom enquanto a bola cresce.
const CHARGE_LOW_PITCH: float = 0.9
const CHARGE_HIGH_PITCH: float = 1.12
## Solta ou desistiu: o crepitar some nesse tempo em vez de cortar seco; atravessa o empurrão
## das palmas (THROW_SECONDS) e entra por baixo do ataque do disparo.
const CHARGE_FADE_SECONDS: float = 0.3
## O rugido que voa com a bola: mais baixo que o disparo, cai com a distância (unit_size pequeno,
## a bola se afasta e some), entra em rampa enquanto o estalo da ignição passa (somados, os dois
## estourariam o teto) e se cala depressa no estouro, que cobre o corte.
const FLIGHT_QUIET_DB: float = -18.0
const FLIGHT_LOUD_DB: float = -5.0
## Grande: a bola some a 40 m/s e o rugido ainda tem de ser ouvido inteiro, sem abafar.
const FLIGHT_UNIT_SIZE: float = 40.0
const FLIGHT_RISE_SECONDS: float = 0.25
const FLIGHT_FADE_SECONDS: float = 0.08
const SILENT_DB: float = -60.0
## O sino da carga cheia: forte o bastante para vencer o crepitar no máximo.
const CUE_VOLUME_DB: float = 0.0
const CHARGE_SOUND: AudioStream = preload("res://art/audio/fireball_charge.wav")
## O dono achou o disparo baixo: acima dos outros estrondos (o limitador do Master segura o pico).
const THROW_BOOST_DB: float = 7.0
const FLIGHT_SOUND: AudioStream = preload("res://art/audio/fireball_flight.wav")
const BALL_SCENE_PATH: String = "res://features/combat/fireball.tscn"

## De onde sai o "para frente" sem mira (o modelo do personagem).
@export var aim_from: Node3D
## Mãos de quem lança: a bola fica na frente das palmas. Sem modelo, num ponto fixo.
@export var model: CharacterModel

var is_charging: bool = false
var charge_seconds: float = 0.0
var aim_target: Vector3 = Vector3.ZERO
var is_aimed: bool = false
## O aviso da carga cheia já tocou nesta carga.
var has_cued_full: bool = false

## O corpo travado na mira: a bola solta curva de leve atrás dele (Fireball.homing_target).
var aim_body: Node3D
## A bola entre as mãos, da carga até sair voando.
var _held_ball: Fireball
var _charge_player: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
## O sino que avisa a carga cheia (próprio, para não cortar o crepitar).
var _cue_player: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
## O sumiço do crepitar depois de soltar; uma carga nova o interrompe.
var _charge_fade: Tween
## O chão e as plantas que a bola queima enquanto carrega.
var _charge_burn: FireballChargeBurn

## Carrega no pré-aquecimento, depois que a cena do projétil terminou de carregar a magia.
@onready var _ball_scene: PackedScene = load(BALL_SCENE_PATH)


func _ready() -> void:
	_charge_player.stream = CHARGE_SOUND
	_charge_player.bus = &"Effects"
	_charge_player.unit_size = 6.0
	add_child(_charge_player)
	_cue_player.stream = FireballSounds.FULL_CHARGE_CUE
	_cue_player.bus = &"Effects"
	_cue_player.unit_size = 6.0
	_cue_player.volume_db = CUE_VOLUME_DB
	add_child(_cue_player)
	EffectPrewarm.warm(_ball_scene, self)
	ScorchTrail.prepare()
	ScorchMark.prepare()
	set_process(not ScorchTrail.are_textures_ready() or not ScorchMark.are_textures_ready())


func _process(_delta: float) -> void:
	var trail_ready: bool = ScorchTrail.poll_prepare()
	var mark_ready: bool = ScorchMark.poll_prepare()

	if trail_ready and mark_ready:
		set_process(false)


## Saindo da cena: as texturas de queimado já assadas sobem, e no meio da carga (o jogador some, a
## fase troca) a bola da mão vai junto: ela mora na raiz e ficaria lá para sempre.
func _exit_tree() -> void:
	ScorchTrail.finish_prepare()
	ScorchMark.finish_prepare()

	if _held_ball == null:
		return

	is_charging = false
	_drop_ball()


func _physics_process(delta: float) -> void:
	if _held_ball == null:
		return

	if is_charging:
		charge_seconds += delta
		_cue_full_charge()
		_charge_player.volume_db = lerpf(CHARGE_QUIET_DB, CHARGE_LOUD_DB, charge_ratio())
		_charge_player.pitch_scale = lerpf(CHARGE_LOW_PITCH, CHARGE_HIGH_PITCH, charge_ratio())

	_held_ball.global_position = hand_point()
	_held_ball.set_charge(charge_ratio())

	if is_charging:
		_charge_burn.update(charge_ratio())


## Energia da bola depois de carregar seconds (cresce até a carga cheia).
static func energy_for(seconds: float) -> float:
	var ratio: float = clampf(seconds / FULL_CHARGE_SECONDS, 0.0, 1.0)

	return lerpf(MIN_ENERGY, MAX_ENERGY, ratio * ratio)


## A carga (0 a 1) que dá essa energia: o contrário de energy_for.
static func charge_for(energy: float) -> float:
	return sqrt(clampf(inverse_lerp(MIN_ENERGY, MAX_ENERGY, energy), 0.0, 1.0))


func charge_ratio() -> float:
	return clampf(charge_seconds / FULL_CHARGE_SECONDS, 0.0, 1.0)


## Ponto para onde a bola vai (o meio da tela do jogador); vale até a próxima mira.
func aim_at(point: Vector3) -> void:
	aim_target = point
	is_aimed = true


## Uma bola ainda nas mãos (arremesso em curso) impede outra carga.
func begin_charge() -> void:
	if is_charging or _held_ball != null:
		return

	is_charging = true
	charge_seconds = 0.0
	has_cued_full = false
	_held_ball = _ball_scene.instantiate()
	get_tree().root.add_child(_held_ball)
	_held_ball.global_position = hand_point()
	_charge_burn = FireballChargeBurn.new(_held_ball, self)

	if _charge_fade != null:
		_charge_fade.kill()

	_charge_player.volume_db = CHARGE_QUIET_DB
	_charge_player.pitch_scale = CHARGE_LOW_PITCH
	_charge_player.play()
	charge_started.emit()


## Desiste da carga (botão direito): a bola apaga, nada sai.
func cancel() -> void:
	if not is_charging:
		return

	is_charging = false
	_charge_fade = _fade_out(_charge_player, CHARGE_FADE_SECONDS)
	_drop_ball()
	fizzled.emit()


## Solta a carga: curta demais apaga; senão as mãos empurram e a bola sai voando.
func release() -> void:
	var energy: float = energy_for(charge_seconds)

	if not is_charging:
		return

	is_charging = false
	_charge_fade = _fade_out(_charge_player, CHARGE_FADE_SECONDS)

	if charge_seconds < MIN_CHARGE_SECONDS:
		_drop_ball()
		fizzled.emit()

		return

	released.emit(energy)
	await get_tree().create_timer(THROW_SECONDS, false, true).timeout
	_throw(energy)


## Onde a bola fica: na frente da palma da mão que vai à frente e, quando a outra chega junto
## dela, na frente das duas; a borda da bola quase encosta nas palmas em qualquer tamanho.
func hand_point() -> Vector3:
	var forward: Vector3
	var left: Vector3
	var right: Vector3
	var is_left_ahead: bool
	var lead: Vector3
	var gap: float
	var both_share: float
	var palms: Vector3
	var radius: float = Fireball.ball_radius_for(charge_ratio())

	if model == null:
		return aim_from.global_transform * HAND_FALLBACK

	forward = _flat_forward()
	left = model.hand_point(&"hand_l")
	right = model.hand_point(&"hand_r")
	is_left_ahead = left.dot(forward) >= right.dot(forward)
	lead = left if is_left_ahead else right
	gap = absf(left.dot(forward) - right.dot(forward))
	both_share = 1.0 - smoothstep(TOGETHER_GAP, APART_GAP, gap)
	palms = lead.lerp((left + right) / 2.0, both_share)

	return palms + Vector3.UP * PALM_LIFT + forward * (radius + PALM_GAP)


## Rumo do arremesso a partir de from: para o ponto mirado, se houver um longe o bastante; senão
## para a frente do corpo, deitado.
func throw_direction(from: Vector3) -> Vector3:
	var to_aim: Vector3 = aim_target - from

	if not is_aimed or to_aim.length() < MIN_AIM_DISTANCE:
		return _flat_forward()

	return to_aim.normalized()


func _throw(energy: float) -> void:
	var ball: Fireball = _held_ball
	var start: Vector3

	_charge_burn.release()
	_held_ball = null

	if not is_instance_valid(ball):
		return

	start = ball.global_position
	ball.exploded.connect(exploded.emit)
	ball.homing_target = aim_body if is_instance_valid(aim_body) else null
	ball.launch(throw_direction(start), energy, self)
	Destruction.boost(
		Destruction.play_sound_at(
			FireballSounds.throw_for(charge_for(energy)), start, energy, self
		),
		THROW_BOOST_DB
	)
	_roar_along(ball, energy)


## O rugido do voo: filho da bola, anda com ela; começa num ponto qualquer do laço para dois
## arremessos seguidos não soarem iguais, e se cala no estouro.
func _roar_along(ball: Fireball, energy: float) -> void:
	var roar: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
	var loudness: float = Destruction.loudness_of(energy)
	var flight_db: float = lerpf(FLIGHT_QUIET_DB, FLIGHT_LOUD_DB, loudness)
	var start_seconds: float = randf() * FLIGHT_SOUND.get_length()
	var rise: Tween

	roar.stream = FLIGHT_SOUND
	roar.bus = Destruction.SOUND_BUS
	roar.volume_db = SILENT_DB
	roar.pitch_scale = lerpf(Destruction.QUIET_PITCH, Destruction.LOUD_PITCH, loudness)
	roar.unit_size = FLIGHT_UNIT_SIZE
	roar.attenuation_filter_db = 0.0
	ball.add_child(roar)
	roar.play(start_seconds)
	rise = roar.create_tween()
	rise.tween_property(roar, ^"volume_db", flight_db, FLIGHT_RISE_SECONDS)
	# Estouro ainda na rampa: a rampa sai antes do sumiço, nunca os dois no mesmo volume.
	ball.exploded.connect(
		func(_impact: Impact) -> void:
			rise.kill()
			_fade_out(roar, FLIGHT_FADE_SECONDS),
		CONNECT_ONE_SHOT
	)


## A primeira vez que a carga chega ao máximo: toca o sino e a bola dá um clarão.
func _cue_full_charge() -> void:
	if has_cued_full or charge_seconds < FULL_CHARGE_SECONDS:
		return

	has_cued_full = true
	_cue_player.play()
	_held_ball.flare()
	fully_charged.emit()


## Abaixa o som até sumir em seconds e então para (volume em dB: a queda soa por igual).
static func _fade_out(player: AudioStreamPlayer3D, seconds: float) -> Tween:
	var tween: Tween = player.create_tween()

	tween.tween_property(player, ^"volume_db", SILENT_DB, seconds)
	tween.tween_callback(player.stop)

	return tween


## A frente do corpo, deitada.
func _flat_forward() -> Vector3:
	var forward: Vector3 = aim_from.global_basis.z

	return Vector3(forward.x, 0.0, forward.z).normalized()


func _drop_ball() -> void:
	_charge_burn.release()
	_held_ball.queue_free()
	_held_ball = null
