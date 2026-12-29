class_name BossStrike
extends RefCounted
## O acerto de um golpe de chefe (Boss) no mundo: quem ele pega e a poeira onde a arma bate; e a
## faísca do golpe do herói que não entra (ward_off).

const STRIKE_HEIGHT: float = 1.0
## Com folga, para a energia chegar inteira ao peito do herói.
const HIT_RADIUS: float = 0.6
const SLAM_DUST_HEIGHT: float = 2.2
## Até onde o baque da arma no chão sacode o que está em volta (FallingLoad).
const SLAM_REACH: float = 2.4


## Pega o herói se ele está no alcance e dentro do arco de strike (BossCatalog); is_slam levanta
## poeira. has_dust: false for a body that raises dust of its own (KnightWake).
static func land(
	boss: Node3D, prey: Node3D, strike: Vector4, is_slam: bool, has_dust: bool = true
) -> void:
	var offset: Vector3 = prey.global_position - boss.global_position
	var to_prey: Vector3 = Vector3(offset.x, 0.0, offset.z)
	var forward: Vector3 = boss.global_basis.z
	var is_ring: bool = strike.w >= 360.0
	var is_in_arc: bool = is_ring or forward.angle_to(to_prey) <= deg_to_rad(strike.w * 0.5)
	var direction: Vector3 = to_prey.normalized() if not to_prey.is_zero_approx() else forward
	var chest: Vector3 = prey.global_position + Vector3.UP * STRIKE_HEIGHT
	var ahead: Vector3 = Vector3.ZERO if is_ring else forward * strike.z * 0.7

	if is_slam and has_dust:
		FallDust.burst(boss.get_parent(), boss.global_position + ahead, SLAM_DUST_HEIGHT)

	if is_slam:
		boss.get_tree().call_group(
			FallingLoad.GROUP, &"feel_slam", boss.global_position + ahead, SLAM_REACH
		)

	if to_prey.length() > strike.z or not is_in_arc or PlayerCombat.is_fallen(prey):
		return

	# Lá no alto (pulo de montaria, voo do modo GM) o golpe passa por baixo.
	if absf(offset.y) > strike.z:
		return

	Destruction.strike(Impact.new(chest, direction, HIT_RADIUS, strike.y), boss)


## Até onde chega o acerto strike do golpe move, contando o que o chefe ainda vai avançar até ele.
static func reach_of(strike: Vector4, move: Dictionary, clock: float) -> float:
	var reach: float = strike.z

	for step: Vector3 in move.get("steps", []):
		if step.y > clock and step.y <= strike.x:
			reach += step.z

	return reach


## A lâmina corta perto de cada acerto: de span.x segundos antes até span.y depois.
static func is_cutting(strikes: Array, clock: float, span: Vector2) -> bool:
	return strikes.any(
		func(strike: Vector4) -> bool:
			return clock >= strike.x - span.x and clock <= strike.x + span.y
	)


## O acerto com a força do berserk (rage no BossCatalog), sem passar do teto dele.
static func angered(strike: Vector4, rage: Dictionary) -> Vector4:
	if not rage.is_empty():
		strike.y = minf(strike.y * rage["damage"], rage["most"])

	return strike


## O golpe do herói bate no chefe que está trocando de fase e não entra: só a faísca do broquel.
static func ward_off(boss: Creature, impact: Impact) -> void:
	if CreatureShape.is_within_impact_reach(boss, impact):
		var point: Vector3 = CreatureShape.point_toward(boss, impact)

		HitSparks.burst(boss.get_parent(), point, impact.direction, true)
