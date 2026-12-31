class_name ArmorDrive
extends RefCounted
## O peso da armadura viva no passo (Creature.drive): ela arranca, freia e muda de rumo aos poucos,
## em vez de saltar de parada para a velocidade cheia, e o embalo que sobra entra no golpe. O dono
## achou o andar delas travado (31/12); medido, eram até 275 arranques e paradas secas por minuto.
## Números do Claude, o dono não escolheu.

## Quanto cada classe ganha de velocidade ao arrancar e perde ao frear (m/s²): o guerreiro é ferro,
## a assassina quase não pesa.
const RATES: Dictionary[String, Vector2] = {
	ArmorTactics.WARRIOR: Vector2(13.0, 15.0),
	ArmorTactics.ASSASSIN: Vector2(24.0, 22.0),
	ArmorTactics.ARCHER: Vector2(17.0, 17.0),
	ArmorTactics.MAGE: Vector2(11.0, 13.0),
}
## No golpe e atordoada ela freia tantas vezes mais depressa: dali em diante quem anda é o golpe.
const STRIKE_BRAKE: float = 2.0
## Sobrou menos que esta parte do passo contra a parede ou a beira do posto: está barrada.
const BLOCKED: float = 0.5

## Barrada no último passo (quem rodeia vira para o outro lado).
var is_blocked: bool = false
## A velocidade de agora, no chão.
var velocity: Vector3 = Vector3.ZERO

var _rates: Vector2
var _is_driven: bool = false


static func of_role(role: String) -> ArmorDrive:
	var drive: ArmorDrive = ArmorDrive.new()

	drive._rates = RATES.get(role, RATES[ArmorTactics.WARRIOR])

	return drive


## O passo deste instante de quem quer andar a wanted (m/s).
func toward(wanted: Vector3, delta: float) -> Vector3:
	var rate: float = _rates.x if wanted.length() >= velocity.length() else _rates.y

	velocity = velocity.move_toward(wanted, rate * delta)
	_is_driven = true

	return velocity * delta


## O que a parede deixou do passo pedido: contra ela não se guarda embalo.
func took(step: Vector3, asked: Vector3, delta: float) -> void:
	is_blocked = step.length() < asked.length() * BLOCKED

	if step != asked:
		velocity = step / delta


## Neste passo ela não quis andar: o que restava do embalo ainda a leva, cada vez menos.
func coast(creature: Creature, delta: float) -> void:
	var is_striking: bool = creature._artist.is_busy() or creature.is_stunned()
	var step: Vector3

	if _is_driven or velocity.is_zero_approx():
		_is_driven = false

		return

	velocity = velocity.move_toward(
		Vector3.ZERO, _rates.y * (STRIKE_BRAKE if is_striking else 1.0) * delta
	)
	step = CreatureShape.slide_past_walls(creature, velocity * delta)
	creature.global_position += step
	creature._ground_speed = step.length() / delta
