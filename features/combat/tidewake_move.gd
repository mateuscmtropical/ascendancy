class_name TidewakeMove
extends RefCounted
## Maré de ferro. A vara de sondagem se abre em leque durante a carga.
## O combo fica no chão. A estocada de cima pede o salto do jogador.

# gdlint: disable=constant-name
const Move = FighterMoves.Move
# gdlint: enable=constant-name
const HEAVY: Array[Move] = [Move.THRUST_HEAVY, Move.GREAT_THRUST_HEAVY]
const RETURN: Array[Move] = [Move.STAB_QUICK, Move.GREAT_STAB]
const FINISH: Array[Move] = [Move.THRUST_LONG, Move.GREAT_THRUST_LONG]
const FAN_HALF_WIDTH: float = 0.74
const PLUNGE_RADIUS: float = 1.48


static func applies(fighter: UnarmedFighter) -> bool:
	return (
		fighter.is_attacking()
		and fighter.weapon.is_tidewake
		and fighter.current_attack() == UnarmedFighter.Attack.SLASH
	)


static func raises_iron(move: Move) -> bool:
	return HEAVY.has(move) or move == Move.SLASH_PLUNGE


## A arma já voltou a apontar para a frente no contato. O giro se encerra antes da
## primeira janela de esquiva. Um giro de resposta que já existia não se soma a este.
static func spin(phase: float) -> float:
	if phase >= 0.96:
		return 0.0

	return TAU * smoothstep(0.21, 0.96, phase)


## Giro em torno de X, Y e inclinação lateral na convenção de StrikeShape.
static func coil(move: Move, phase: float) -> Vector3:
	var recoil: float = 1.0 - smoothstep(1.04, 1.42, phase)
	var set_back: float = smoothstep(0.0, 0.55, phase)
	var release: float = smoothstep(0.61, 1.0, phase)
	var wind: float = set_back * (1.0 - release)
	var hit: float = release * recoil

	if HEAVY.has(move):
		return Vector3(-0.31, -0.52, 0.27) * wind + Vector3(0.25, 0.1, -0.13) * hit

	if RETURN.has(move):
		return Vector3(0.12, 0.32, -0.22) * wind + Vector3(-0.09, 0.0, 0.14) * hit

	if FINISH.has(move):
		return Vector3(-0.18, -0.54, 0.28) * wind + Vector3(0.19, 0.0, -0.09) * hit

	return Vector3(0.08, -0.33, -0.06) * wind + Vector3(0.02, 0.0, 0.08) * hit
