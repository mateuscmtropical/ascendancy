class_name CleaveSpell
extends Node3D
## Magia de corte em linha do jogador. Escolhida na roda (SpellWheel), segurar o clique carrega: o
## zunido afina e sobe. Soltar corta: o braço varre (SWEEP_SECONDS) e uma lâmina de ar sai do corpo
## e corre reta, deitada, na altura do peito, partindo o que cruzar (paredes, encostas fatiadas).
## Vai para o ponto mirado (aim_at, posto por quem controla o jogador; a magia não lê a câmera) ou,
## sem mira, para onde o corpo olha. O golpe chega em trechos, junto com a lâmina. Energia,
## alcance, volume e grave crescem com a carga. Enquanto carrega, o jogador risca o corte na tela
## (draw_stroke): o ângulo do risco inclina a lâmina e o comprimento dele a alarga.

signal cut(impact: Impact)
## A lâmina saiu (uma vez por corte, antes dos trechos).
signal slashed(impact: Impact)
## A carga começou, foi solta com força para cortar, ou foi solta cedo demais e apagou: quem
## anima o corpo (SpellCaster) ouve os três.
signal charge_started
signal released(energy: float)
signal fizzled

const MIN_ENERGY: float = 300.0
const MAX_ENERGY: float = 3000.0
const FULL_CHARGE_SECONDS: float = 1.5
## Soltar antes disso apaga a magia sem cortar.
const MIN_CHARGE_SECONDS: float = 0.2
## Altura do corte acima dos pés.
const CUT_HEIGHT: float = 1.4
## A lâmina é fina na vertical (só o que ela cruza na altura do peito recebe o golpe) e larga
## deitada: corta a faixa da meia-lua do CleaveEffect, de 4 a 8 m conforme a energia.
const CUT_RADIUS: float = 0.7
const BASE_LENGTH: float = 12.0
const LENGTH_PER_ROOT_ENERGY: float = 0.25
## A lâmina sai um pouco à frente do corpo, para não cortar o próprio jogador.
const START_AHEAD: float = 0.8
## Mira mais perto que isso (no chão junto aos pés) não dá rumo: vale o do corpo.
const MIN_AIM_DISTANCE: float = 1.5
## Em quantos trechos o golpe chega, cada um quando a lâmina (CleaveEffect.SLASH_SPEED) passa.
const SEGMENTS: int = 5
## Quantas vezes mais larga a lâmina sai com um risco de ponta a ponta da tela.
const WIDEST_STROKE: float = 2.0
## Um corte riscado com esta energia (uns 0,75 s de carga) para o mundo quando sai.
const DECISIVE_ENERGY: float = 900.0
## Entre soltar e a lâmina sair: o tempo de o braço armado varrer até a frente do corpo.
const SWEEP_SECONDS: float = 0.12
const CHARGE_QUIET_DB: float = -16.0
const CHARGE_LOUD_DB: float = -2.0
const SLASH_SOUND: AudioStream = preload("res://art/audio/cleave_slash.tres")
const CHARGE_SOUND: AudioStream = preload("res://art/audio/cleave_charge.wav")
const EFFECT_SCENE: PackedScene = preload("res://features/destruction/cleave_effect.tscn")

## De onde sai o "para frente" do corte (o modelo do personagem).
@export var aim_from: Node3D

var is_charging: bool = false
var charge_seconds: float = 0.0
var aim_target: Vector3 = Vector3.ZERO
var is_aimed: bool = false
var stroke: CleaveStroke = CleaveStroke.new()

var _charge_player: AudioStreamPlayer3D = AudioStreamPlayer3D.new()


func _ready() -> void:
	_charge_player.stream = CHARGE_SOUND
	_charge_player.bus = &"Effects"
	_charge_player.unit_size = 8.0
	add_child(_charge_player)
	EffectPrewarm.warm(EFFECT_SCENE, self)


func _physics_process(delta: float) -> void:
	if is_charging:
		charge_seconds += delta
		_charge_player.volume_db = lerpf(CHARGE_QUIET_DB, CHARGE_LOUD_DB, charge_ratio())


## Energia do corte depois de carregar seconds (cresce até a carga cheia).
static func energy_for(seconds: float) -> float:
	var ratio: float = clampf(seconds / FULL_CHARGE_SECONDS, 0.0, 1.0)

	return lerpf(MIN_ENERGY, MAX_ENERGY, ratio * ratio)


## Alcance do corte: mais energia, mais longe a lâmina vai.
static func length_for(energy: float) -> float:
	return BASE_LENGTH + sqrt(energy) * LENGTH_PER_ROOT_ENERGY


## Corte que o jogador riscou e carregou: ganha o quadro de impacto e a parada do tempo.
func is_decisive(energy: float) -> bool:
	return stroke.is_drawn() and energy >= DECISIVE_ENERGY


func charge_ratio() -> float:
	return clampf(charge_seconds / FULL_CHARGE_SECONDS, 0.0, 1.0)


func begin_charge() -> void:
	if is_charging:
		return

	is_charging = true
	charge_seconds = 0.0
	stroke.clear()
	_charge_player.volume_db = CHARGE_QUIET_DB
	_charge_player.play()
	charge_started.emit()


## O mouse andou relative pixels com a carga na mão: o risco cresce.
func draw_stroke(relative: Vector2) -> void:
	if is_charging:
		stroke.extend(relative, get_viewport().get_visible_rect().size.y)


## Desiste da carga (botão direito): nada corta.
func cancel() -> void:
	if not is_charging:
		return

	is_charging = false
	_charge_player.stop()
	fizzled.emit()


## Solta a carga: curta demais apaga; senão o braço varre, a lâmina sai e o golpe acompanha.
func release() -> void:
	var energy: float = energy_for(charge_seconds)

	if not is_charging:
		return

	is_charging = false
	_charge_player.stop()

	if charge_seconds < MIN_CHARGE_SECONDS:
		fizzled.emit()

		return

	released.emit(energy)
	await get_tree().create_timer(SWEEP_SECONDS, false, true).timeout
	_slash(energy)


## Ponto para onde o corte vai (o meio da tela do jogador); vale até a próxima mira.
func aim_at(point: Vector3) -> void:
	aim_target = point
	is_aimed = true


## Começo da linha do corte e direção dela (reta, deitada, para a mira).
func cut_line() -> Array[Vector3]:
	var flat: Vector3 = cut_direction()
	var start: Vector3 = global_position + Vector3.UP * CUT_HEIGHT + flat * START_AHEAD

	return [start, flat]


## Rumo deitado do corte: para o ponto mirado, se houver um longe o bastante; senão para onde o
## corpo olha.
func cut_direction() -> Vector3:
	var forward: Vector3 = aim_from.global_basis.z
	var to_aim: Vector3 = aim_target - global_position
	var flat_aim: Vector3 = Vector3(to_aim.x, 0.0, to_aim.z)

	if not is_aimed or flat_aim.length() < MIN_AIM_DISTANCE:
		return Vector3(forward.x, 0.0, forward.z).normalized()

	return flat_aim.normalized()


func _slash(energy: float) -> void:
	var direction: Vector3 = cut_direction()
	var length: float = length_for(energy)
	var whole: Impact = _blade(0.0, length, direction, energy)
	var step: float = length / SEGMENTS
	var effect: CleaveEffect = EFFECT_SCENE.instantiate()
	var segments: Array[Impact] = []

	for segment in SEGMENTS:
		segments.append(_blade(step * segment, step, direction, energy))

	get_tree().root.add_child(effect)
	effect.play(whole)
	Destruction.play_sound_at(SLASH_SOUND, global_position, energy, self)
	slashed.emit(whole)

	for impact in segments:
		await get_tree().create_timer(step / CleaveEffect.SLASH_SPEED, false, true).timeout
		Destruction.strike(impact, self)
		cut.emit(impact)


## O trecho da lâmina que começa a along metros da saída e tem length metros, com a inclinação e a
## largura que o risco pediu.
func _blade(along: float, length: float, direction: Vector3, energy: float) -> Impact:
	var start: Vector3 = cut_line()[0] + direction * along
	var impact: Impact = Impact.new(start, direction, CUT_RADIUS, energy, length)
	var widening: float = lerpf(1.0, WIDEST_STROKE, stroke.width_share())

	impact.half_width = CleaveEffect.width_of(energy) * widening / 2.0
	impact.roll = stroke.roll()

	return impact
