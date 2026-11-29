class_name FireballSpell
extends Node3D
## Magia da bola de fogo do jogador. Escolhida na roda (SpellWheel), segurar o clique carrega: uma
## bola de fogo (Fireball) nasce entre as mãos erguidas e cresce enquanto o mana junta, com um
## crepitar grave em laço; cheia, fica esperando. Soltar arremessa: as mãos descem e empurram
## (THROW_SECONDS), a bola sai com um sopro e voa reta para o ponto mirado (aim_at, posto por quem
## controla o jogador; a magia não lê a câmera) ou, sem mira, para a frente do corpo. No que bater
## explode com a energia da carga (Fireball).

signal charge_started
signal released(energy: float)
signal fizzled
signal exploded(impact: Impact)

const MIN_ENERGY: float = 200.0
const MAX_ENERGY: float = 1600.0
const FULL_CHARGE_SECONDS: float = 1.6
## Soltar antes disso apaga a bola sem arremessar.
const MIN_CHARGE_SECONDS: float = 0.2
## Entre soltar e a bola sair: as mãos erguidas descem e empurram para a frente (o empurrão de
## combat/Cast_Explosion_Release chega em 0,28 s).
const THROW_SECONDS: float = 0.26
## Sem modelo com mãos (testes), a bola fica aqui, no espaço de quem dá o "para frente".
const HAND_FALLBACK: Vector3 = Vector3(0.0, 1.9, 0.35)
## Mira mais perto que isso da bola não dá rumo: vale a frente do corpo.
const MIN_AIM_DISTANCE: float = 1.5
const CHARGE_QUIET_DB: float = -18.0
const CHARGE_LOUD_DB: float = -4.0
const CHARGE_SOUND: AudioStream = preload("res://art/audio/fireball_charge.wav")
const THROW_SOUND: AudioStream = preload("res://art/audio/fireball_throw.tres")
const BALL_SCENE: PackedScene = preload("res://features/combat/fireball.tscn")

## De onde sai o "para frente" sem mira (o modelo do personagem).
@export var aim_from: Node3D
## Mãos de quem lança: a bola fica entre elas. Sem modelo, num ponto fixo acima da cabeça.
@export var model: CharacterModel

var is_charging: bool = false
var charge_seconds: float = 0.0
var aim_target: Vector3 = Vector3.ZERO
var is_aimed: bool = false

## A bola entre as mãos, da carga até sair voando.
var _held_ball: Fireball
var _charge_player: AudioStreamPlayer3D = AudioStreamPlayer3D.new()


func _ready() -> void:
	_charge_player.stream = CHARGE_SOUND
	_charge_player.bus = &"Effects"
	_charge_player.unit_size = 6.0
	add_child(_charge_player)
	EffectPrewarm.warm(BALL_SCENE, self)


func _physics_process(delta: float) -> void:
	if _held_ball == null:
		return

	if is_charging:
		charge_seconds += delta
		_charge_player.volume_db = lerpf(CHARGE_QUIET_DB, CHARGE_LOUD_DB, charge_ratio())

	_held_ball.global_position = hand_point()
	_held_ball.set_charge(charge_ratio())


## Energia da bola depois de carregar seconds (cresce até a carga cheia).
static func energy_for(seconds: float) -> float:
	var ratio: float = clampf(seconds / FULL_CHARGE_SECONDS, 0.0, 1.0)

	return lerpf(MIN_ENERGY, MAX_ENERGY, ratio * ratio)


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
	_held_ball = BALL_SCENE.instantiate()
	get_tree().root.add_child(_held_ball)
	_held_ball.global_position = hand_point()
	_charge_player.volume_db = CHARGE_QUIET_DB
	_charge_player.play()
	charge_started.emit()


## Desiste da carga (botão direito): a bola apaga, nada sai.
func cancel() -> void:
	if not is_charging:
		return

	is_charging = false
	_charge_player.stop()
	_drop_ball()
	fizzled.emit()


## Solta a carga: curta demais apaga; senão as mãos empurram e a bola sai voando.
func release() -> void:
	var energy: float = energy_for(charge_seconds)

	if not is_charging:
		return

	is_charging = false
	_charge_player.stop()

	if charge_seconds < MIN_CHARGE_SECONDS:
		_drop_ball()
		fizzled.emit()

		return

	released.emit(energy)
	await get_tree().create_timer(THROW_SECONDS, false, true).timeout
	_throw(energy)


## Onde a bola fica nas mãos.
func hand_point() -> Vector3:
	if model == null:
		return aim_from.global_transform * HAND_FALLBACK

	return model.point_between_hands()


## Rumo do arremesso a partir de from: para o ponto mirado, se houver um longe o bastante; senão
## para a frente do corpo, deitado.
func throw_direction(from: Vector3) -> Vector3:
	var forward: Vector3 = aim_from.global_basis.z
	var to_aim: Vector3 = aim_target - from

	if not is_aimed or to_aim.length() < MIN_AIM_DISTANCE:
		return Vector3(forward.x, 0.0, forward.z).normalized()

	return to_aim.normalized()


func _throw(energy: float) -> void:
	var ball: Fireball = _held_ball
	var start: Vector3

	_held_ball = null

	if not is_instance_valid(ball):
		return

	start = ball.global_position
	ball.exploded.connect(exploded.emit)
	ball.launch(throw_direction(start), energy, self)
	Destruction.play_sound_at(THROW_SOUND, start, energy, self)


func _drop_ball() -> void:
	_held_ball.queue_free()
	_held_ball = null
