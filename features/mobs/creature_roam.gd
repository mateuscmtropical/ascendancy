class_name CreatureRoam
extends RefCounted
## O bicho de luta (Creature) fora da caça: passeia perto de casa até ver o jogador, foge ferido e
## volta para casa quando desiste (e sara lá). Separado do Creature para o arquivo dele caber no
## limite de linhas.

## Ferido, foge mancando: mais devagar que o trote do jogador, que o alcança. Acabada a fuga, volta
## a investir sem ter sarado (só sara em casa, quando desiste da caça).
const FLEE_SPEED_SHARE: float = 0.6
const HOME_REACHED: float = 2.0
const WANDER_RADIUS: float = 8.0
const WANDER_PAUSE: Vector2 = Vector2(2.0, 6.0)


static func wander(delta: float, creature: Creature) -> void:
	var aggro: float = CreatureStats.AGGRO_BY_SPECIES[creature.species]
	var flat_to_target: Vector3 = creature._flat(creature._wander_target - creature.global_position)
	var is_prey_fallen: bool = PlayerCombat.is_fallen(creature.prey)

	if aggro > 0.0 and not is_prey_fallen and creature._distance_to_prey() <= aggro:
		notice(creature)

		return

	if flat_to_target.length() > 0.3:
		creature._move_along(
			flat_to_target, CreatureStats.SPEED_BY_SPECIES[creature.species].x, delta
		)

		return

	creature._wander_pause -= delta

	if creature._wander_pause <= 0.0:
		creature._wander_pause = creature._random.randf_range(WANDER_PAUSE.x, WANDER_PAUSE.y)
		creature._wander_target = (
			creature.home
			+ (
				Vector3(
					creature._random.randf_range(-1.0, 1.0),
					0.0,
					creature._random.randf_range(-1.0, 1.0)
				)
				* WANDER_RADIUS
			)
		)


## O susto de quem percebeu o jogador (viu, ou ouviu um estrondo): o "!" e o tempo de encarar.
static func notice(creature: Creature) -> void:
	creature._mood = Creature.Mood.NOTICE
	creature._notice_seconds = Creature.NOTICE_SECONDS if creature.is_varied else 0.0
	creature._body.notice(Creature.NOTICE_SECONDS)


static func flee(delta: float, creature: Creature) -> void:
	var away: Vector3 = (
		creature._flat(creature.global_position - creature.prey.global_position)
		if creature.prey != null
		else Vector3.FORWARD
	)

	creature._flee_seconds -= delta
	creature._move_along(
		away, CreatureStats.SPEED_BY_SPECIES[creature.species].y * FLEE_SPEED_SHARE, delta
	)

	# Quem fugiu de um susto sem ter apanhado de ninguém não volta para brigar.
	if creature._flee_seconds <= 0.0:
		creature._mood = (
			Creature.Mood.HUNT if creature._last_striker != null else Creature.Mood.GO_HOME
		)


static func go_home(delta: float, creature: Creature) -> void:
	var to_home: Vector3 = creature._flat(creature.home - creature.global_position)

	if to_home.length() <= HOME_REACHED:
		creature._mood = Creature.Mood.WANDER
		creature._wander_target = creature.home
		creature.vitals.refill()

		return

	creature._move_along(to_home, CreatureStats.SPEED_BY_SPECIES[creature.species].y, delta)
