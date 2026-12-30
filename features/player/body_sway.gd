class_name BodySway
extends RefCounted
## Peso do corpo por cima das animações: inclina para onde acelera (arranca para a frente, freia
## para trás, deita na curva) e amassa no pouso, estica no pulo. A inclinação é uma mola
## criticamente amortecida: deita e volta de pé sem passar do ponto (passar fazia o corpo balançar
## para a frente e para trás ao arrancar e frear). A altura tem pouca folga, para o pouso assentar
## em vez de parar seco. No pouso os joelhos também dobram (dip) e na curva a cabeça vira antes
## do corpo (head_turn), os dois postos no BodyAccents. Só enfeite: não mexe na física.

## Inclinação (rad) com o corpo na aceleração cheia do chão.
const MAX_LEAN: float = 0.17
## Freando o corpo deita menos para trás do que deita para a frente arrancando.
const BRAKE_LEAN_SHARE: float = 0.5
const LEAN_STIFFNESS: float = 320.0
## 2 * raiz da rigidez: amortecimento crítico.
const LEAN_DAMPING: float = 35.8
const STRETCH_STIFFNESS: float = 900.0
const STRETCH_DAMPING: float = 26.0
## Empurrão na mola da altura (por segundo): pulo estica firme na decolagem, pouso cheio amassa ~7%.
const JUMP_STRETCH_KICK: float = 3.6
const LAND_SQUASH_KICK: float = 5.6
## Queda mais lenta que a primeira (degrau, meio-fio) não amassa; da segunda em diante amassa tudo.
const SOFT_LANDING_SPEED: float = 2.5
const HARD_LANDING_SPEED: float = 8.0
## Joelho no pouso (BodyAccents.knee_dip): mola criticamente amortecida empurrada para baixo,
## chega ao fundo em dip_seconds e volta de pé em ~4,5 vezes isso; pulo cheio dobra ~1. O empurrão
## (por dip_seconds) que leva ao fundo 1 é o número de Euler.
const LAND_DIP_KICK: float = 2.7
## Cabeça na frente da curva: giro (rad) por rad/s de giro do corpo, teto e quão rápido segue.
const HEAD_LEAD_SECONDS: float = 0.07
const MAX_HEAD_LEAD: float = 0.5
const HEAD_LEAD_FOLLOW: float = 18.0
## Aceleração (fração da cheia) abaixo da qual o corpo conta como parado: os ociosos podem tocar.
const SETTLED_ACCELERATION: float = 0.02
## Quadro mais longo que isto (engasgo) avança as molas só este tanto, senão elas estouram.
const MAX_STEP_SECONDS: float = 1.0 / 30.0
## Aceleração que deita o corpo na inclinação cheia (MAX_LEAN).
const FULL_LEAN_ACCELERATION: float = 22.0

## O corpo vai para a frente num golpe em movimento a esta parte da corrida: o tronco deita para
## onde vai e o quadril não fica atrás dos pés (os clipes dos golpes são de quem está parado).
const DRIVE_LEAN: float = 0.2

var drive: float = 0.0
## x = para a frente, y = para a esquerda do corpo, em rad.
var lean: Vector2 = Vector2.ZERO
## Quanto a altura do corpo passa de 1 (negativo = amassado).
var stretch: float = 0.0
## Quanto os joelhos dobram no pouso (0 de pé).
var dip: float = 0.0
## Giro da cabeça à frente do corpo na curva (rad, positivo = mesmo sentido do giro em Y).
var head_turn: float = 0.0
## Parte da inclinação que gira o corpo inteiro sobre os pés, como uma tábua; o resto é do tronco
## (RunLean).
var body_share: float = 1.0
## Do pouso ao fundo dos joelhos, e quanto eles afundam (MotionTuning).
var dip_seconds: float = 0.1
var dip_depth: float = 1.0

var _lean_velocity: Vector2 = Vector2.ZERO
var _stretch_velocity: float = 0.0
var _dip_velocity: float = 0.0
var _acceleration_share: float = 0.0
var _last_yaw: float = NAN


## local_acceleration: aceleração horizontal no espaço do corpo (x = esquerda, y = frente), como
## fração da aceleração cheia do chão. yaw: para onde o corpo olha (rad), para a cabeça
## adiantar a curva.
func advance(local_acceleration: Vector2, delta: float, yaw: float = 0.0) -> void:
	var step: float = minf(delta, MAX_STEP_SECONDS)
	var turned: float = 0.0 if is_nan(_last_yaw) else angle_difference(_last_yaw, yaw)
	var yaw_rate: float = turned / maxf(delta, 0.0001)
	var head_target: float = clampf(yaw_rate * HEAD_LEAD_SECONDS, -MAX_HEAD_LEAD, MAX_HEAD_LEAD)
	var dip_pull: float = -(dip / dip_seconds + _dip_velocity * 2.0) / dip_seconds
	var lean_target: Vector2 = (
		Vector2(local_acceleration.y, local_acceleration.x).limit_length(1.0) * MAX_LEAN
	)

	if lean_target.x < 0.0:
		lean_target.x *= BRAKE_LEAN_SHARE

	lean_target.x = maxf(lean_target.x, 0.0 if drive > 0.0 else -INF) + drive * DRIVE_LEAN

	var lean_pull: Vector2 = (lean_target - lean) * LEAN_STIFFNESS - _lean_velocity * LEAN_DAMPING
	var stretch_pull: float = -stretch * STRETCH_STIFFNESS - _stretch_velocity * STRETCH_DAMPING

	_lean_velocity += lean_pull * step
	lean += _lean_velocity * step
	_stretch_velocity += stretch_pull * step
	stretch += _stretch_velocity * step
	_dip_velocity += dip_pull * step
	dip += _dip_velocity * step
	head_turn = lerpf(head_turn, head_target, 1.0 - exp(-HEAD_LEAD_FOLLOW * step))
	_last_yaw = yaw
	_acceleration_share = local_acceleration.length()


## Sem aceleração no último passo: o corpo está parado ou em velocidade constante.
## Inclina o corpo de model para onde ele acelerou neste passo (gained, a velocidade ganha) e amassa
## no pouso (fall_speed, a vertical de antes do passo).
func follow(
	gained: Vector3,
	fall_speed: float,
	was_grounded: bool,
	is_grounded: bool,
	model: CharacterModel,
	delta: float
) -> void:
	var push: Vector3 = gained / (FULL_LEAN_ACCELERATION * delta)
	var local_push: Vector3 = model.global_basis.inverse() * Vector3(push.x, 0.0, push.z)

	if is_grounded and not was_grounded:
		land(-fall_speed)

	advance(Vector2(local_push.x, local_push.z), delta, model.global_rotation.y)
	model.set_sway(self)


func is_settled() -> bool:
	return _acceleration_share < SETTLED_ACCELERATION


func push_off() -> void:
	_stretch_velocity += JUMP_STRETCH_KICK


func land(fall_speed: float) -> void:
	var impact: float = inverse_lerp(SOFT_LANDING_SPEED, HARD_LANDING_SPEED, fall_speed)

	_stretch_velocity -= LAND_SQUASH_KICK * clampf(impact, 0.0, 1.0)
	_dip_velocity += LAND_DIP_KICK * dip_depth / dip_seconds * clampf(impact, 0.0, 1.0)


## Os joelhos seguram a parada de uma corrida: afundam share de um pouso cheio.
func brake(share: float) -> void:
	_dip_velocity += LAND_DIP_KICK / dip_seconds * share


func reset() -> void:
	lean = Vector2.ZERO
	stretch = 0.0
	_lean_velocity = Vector2.ZERO
	_stretch_velocity = 0.0
	dip = 0.0
	head_turn = 0.0
	drive = 0.0
	_dip_velocity = 0.0
	_acceleration_share = 0.0
	_last_yaw = NAN
