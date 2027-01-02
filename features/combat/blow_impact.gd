class_name BlowImpact
extends RefCounted
## Where a blow of the hand lands and how wide it catches (UnarmedFighter.impact_of).

## O circular no chão leva o quadril além do apoio. O centro vai com o pé.
## Dar comprimento ao impacto faria o chute cortar objetos como uma espada.
const ROUNDHOUSE_REACH: float = 0.18
const PLUNGE_STRIKE_HEIGHT: float = 0.1
const PLUNGE_STRIKE_RADIUS: float = 1.2
## Onde o golpe chega, à frente do corpo: altura do punho ou do pé e raio do alcance.
const STRIKE_HEIGHT_BY_ATTACK: Dictionary[UnarmedFighter.Attack, float] = {
	UnarmedFighter.Attack.PUNCH: 1.35,
	UnarmedFighter.Attack.KICK: 0.95,
	# Baixo o bastante para o arco da lâmina pegar um javali no chão (a 1,2 m passava por cima).
	UnarmedFighter.Attack.SLASH: 1.0,
	UnarmedFighter.Attack.BASH: 1.35,
	UnarmedFighter.Attack.OFF_SLASH: 1.0,
	UnarmedFighter.Attack.TWIN: 1.0,
}
const STRIKE_RADIUS_BY_ATTACK: Dictionary[UnarmedFighter.Attack, float] = {
	UnarmedFighter.Attack.PUNCH: 0.45,
	UnarmedFighter.Attack.KICK: 0.55,
	# A lâmina alcança mais que o punho: o raio cobre o arco do corte, quase do chão à cabeça.
	UnarmedFighter.Attack.SLASH: 0.85,
	UnarmedFighter.Attack.BASH: 0.45,
	UnarmedFighter.Attack.OFF_SLASH: 0.85,
	UnarmedFighter.Attack.TWIN: 0.85,
}
## Até onde o centro do golpe vai: mais que o raio, para nada às costas do corpo ser atingido.
const STRIKE_REACH_BY_ATTACK: Dictionary[UnarmedFighter.Attack, float] = {
	UnarmedFighter.Attack.PUNCH: 0.75,
	UnarmedFighter.Attack.KICK: 0.75,
	UnarmedFighter.Attack.SLASH: 1.0,
	UnarmedFighter.Attack.BASH: 0.75,
	UnarmedFighter.Attack.OFF_SLASH: 1.0,
	UnarmedFighter.Attack.TWIN: 1.0,
}
## Com a mira travada (aim_point) o golpe vai na direção do alvo, para baixo ou para cima, e o
## centro dele avança até este tanto a mais (o corpo se estica no corte), se o alvo estiver à
## frente do corpo (cosseno do ângulo).
const AIM_EXTRA_REACH: float = 0.5
const AIM_MIN_COSINE: float = 0.2


## O golpe chegando no cenário, para um corpo em body_position virado para forward.
static func of(
	fighter: UnarmedFighter, move: FighterMoves.Move, body_position: Vector3, forward: Vector3
) -> Impact:
	var attack: UnarmedFighter.Attack = fighter.current_attack()
	var flat_forward: Vector3 = Vector3(forward.x, 0.0, forward.z).normalized()
	var strike: Impact
	var is_plunge: bool = move == FighterMoves.Move.SLASH_PLUNGE
	var height: float = PLUNGE_STRIKE_HEIGHT if is_plunge else STRIKE_HEIGHT_BY_ATTACK[attack]
	var is_slash: bool = UnarmedFighter.BLADES_BY_ATTACK.has(attack)
	var blade: WieldedWeapon = fighter.weapon_by_attack.get(attack, fighter.weapon)
	var radius: float = PLUNGE_STRIKE_RADIUS if is_plunge else STRIKE_RADIUS_BY_ATTACK[attack]
	var reach: float = STRIKE_REACH_BY_ATTACK[attack] + (blade.reach if is_slash else 0.0)
	if move == FighterMoves.Move.ROUNDHOUSE_KICK:
		reach += ROUNDHOUSE_REACH
	var origin: Vector3 = body_position + Vector3.UP * height
	var direction: Vector3 = Vector3.DOWN if is_plunge else flat_forward
	var toward_aim: Vector3 = (
		fighter.aim_point - origin if fighter.aim_point.is_finite() else Vector3.ZERO
	)
	var is_aimed: bool = (
		not is_plunge
		and not toward_aim.is_zero_approx()
		and toward_aim.length() <= reach + AIM_EXTRA_REACH + radius
		and toward_aim.normalized().dot(flat_forward) >= AIM_MIN_COSINE
	)

	if is_slash and not is_plunge:
		radius += minf(blade.reach, 0.0)

	if is_aimed:
		direction = toward_aim.normalized()
		reach = clampf(toward_aim.length(), reach, reach + AIM_EXTRA_REACH)

	strike = (
		Impact
		. new(
			origin + (flat_forward if is_plunge else direction) * reach,
			direction,
			radius,
			(
				fighter.energy_of(move)
				* fighter.linked_force
				* (blade.power * fighter.grip_power if is_slash else 1.0)
			),
			# A thrust is a line from where a cut lands to as far as the body stretches: it still
			# hits what stands close.
			FighterMoves.EXTRA_REACH_BY_MOVE.get(move, 0.0)
		)
	)
	# Só a lâmina derruba árvore aos poucos (WildsChopping); a marca tinha se perdido numa junção.
	strike.is_edged = is_slash
	strike.damage_room = blade.damage_room if is_slash else 1.0

	# Mesmo golpe, mesmo custo e uma só aplicação por alvo, inclusive no centro do leque.
	if TidewakeMove.applies(fighter):
		if is_plunge:
			strike.radius = TidewakeMove.PLUNGE_RADIUS
		elif TidewakeMove.HEAVY.has(move):
			strike.half_width = TidewakeMove.FAN_HALF_WIDTH

	return strike
