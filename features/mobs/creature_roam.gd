class_name CreatureRoam
extends RefCounted
## O bicho de luta (Creature) fora da caça: passeia perto de casa até ver o jogador, foge ferido e
## volta para casa quando desiste (e sara lá). Separado do Creature para o arquivo dele caber no
## limite de linhas.

## Ferido, foge mancando: mais devagar que o trote do jogador, que o alcança. Acabada a fuga, volta
## a investir sem ter sarado (só sara em casa, quando desiste da caça).
const FLEE_SPEED_SHARE: float = 0.6
const HOME_REACHED: float = 2.0
## A estátua volta ao ponto exato e só congela virada como nasceu (radianos de folga).
const STATUE_REACHED: float = 0.1
const STATUE_TURNED: float = 0.02
## A armadura chega ao posto freando: a velocidade (m/s) no lugar, e quanta a mais por metro que
## falta.
const ARRIVING: Vector2 = Vector2(0.5, 2.5)
const WANDER_RADIUS: float = 8.0
const WANDER_PAUSE: Vector2 = Vector2(2.0, 6.0)


static func wander(delta: float, creature: Creature) -> void:
	if CreatureHerd.has(creature.species):
		CreatureHerd.graze(delta, creature)

		return

	var aggro: float = _sight_of(creature)
	var flat_to_target: Vector3 = creature._flat(creature._wander_target - creature.global_position)
	var is_prey_fallen: bool = PlayerCombat.is_fallen(creature.prey)

	if aggro > 0.0 and not is_prey_fallen and _notices(creature, aggro):
		notice(creature)

		return

	if creature._feud.seeks(delta):
		return

	# A estátua (a armadura viva) nem anda nem se vira até ver alguém.
	if creature.species in CreatureStats.STATUES:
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


static func _sight_of(creature: Creature) -> float:
	if creature.tactics != null:
		return creature.tactics.sight(creature.species)

	return CreatureStats.AGGRO_BY_SPECIES[creature.species]


## A armadura viva só acorda com o herói à vista na frente dela ou perto, de qualquer lado
## (ArmorTactics.in_sight); os outros bichos com tática (Westfold, etc.) continuam precisando só de
## visão livre de paredes.
static func _notices(creature: Creature, aggro: float) -> bool:
	if creature._distance_to_prey() > aggro:
		return false

	if creature.species == Creature.Species.LIVING_ARMOR:
		return ArmorTactics.in_sight(creature)

	return creature.tactics == null or ArmorTactics.sees(creature)


## O susto de quem percebeu o jogador (viu, ou ouviu um estrondo): o "!" e o tempo de encarar.
static func notice(creature: Creature) -> void:
	if creature.tactics != null and creature.tactics.is_silent:
		creature._mood = Creature.Mood.HUNT

		return

	creature._mood = Creature.Mood.NOTICE
	creature._notice_seconds = Creature.NOTICE_SECONDS if creature.is_varied else 0.0
	creature._body.notice(Creature.NOTICE_SECONDS)


## Hora de largar a caça: sem presa, longe demais de casa, a presa dentro dos muros da vila ou
## caída; e a armadura da masmorra, quando perde o herói de vista.
static func gives_up(delta: float, creature: Creature) -> bool:
	var prey: Node3D = creature.prey

	if prey == null or PlayerCombat.is_at_peace(prey) or PlayerCombat.is_fallen(prey):
		return true

	if creature._flat(creature.global_position - creature.home).length() > Creature.LEASH_DISTANCE:
		return true

	return creature.tactics != null and creature.tactics.has_lost(delta, creature)


## Quem do bando sai atrás do herói com o golpe em struck, ou quando é ela que o vê: todos; na
## masmorra o bando é da sala inteira, e só os de perto (ArmorTactics.ALARM_RANGE). A armadura que
## dorme nem assim acorda sem ela mesma perceber o herói (dono, 31/12). member pode já ter saído do
## jogo.
static func hears(member: Variant, struck: Creature) -> bool:
	if not is_instance_valid(member) or member.vitals.is_dead():
		return false

	if _is_statue(member) and not ArmorTactics.in_sight(member):
		return false

	return (
		struck.tactics == null
		or (member.global_position.distance_to(struck.global_position) <= ArmorTactics.ALARM_RANGE)
	)


## A armadura viva no posto dela, antes de acordar.
static func _is_statue(creature: Creature) -> bool:
	return (
		creature.species == Creature.Species.LIVING_ARMOR
		and creature.mood() == Creature.Mood.WANDER
	)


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

	# Quem fugiu de um susto sem ter apanhado de ninguém não volta para brigar; o rebanho, nunca.
	if creature._flee_seconds <= 0.0:
		var is_angry: bool = (
			creature._last_striker != null and not CreatureHerd.has(creature.species)
		)

		creature._mood = Creature.Mood.HUNT if is_angry else Creature.Mood.GO_HOME


static func go_home(delta: float, creature: Creature) -> void:
	var to_home: Vector3 = creature._flat(creature.home - creature.global_position)
	var post: ArmorPost = ArmorPost.held_by(creature)
	var speeds: Vector2 = CreatureStats.SPEED_BY_SPECIES[creature.species]
	var is_statue: bool = creature.species in CreatureStats.STATUES

	if to_home.length() <= (STATUE_REACHED if is_statue else HOME_REACHED):
		if is_statue and not _is_back_in_place(delta, creature):
			return

		creature._mood = Creature.Mood.WANDER
		creature._wander_target = creature.home
		creature.vitals.refill()

		if post != null:
			post.take_up(creature)

		return

	speeds.y *= _homing_share(creature)

	# Quem tem peso chega freando.
	if creature.drive != null:
		speeds.y = minf(speeds.y, ARRIVING.x + to_home.length() * ARRIVING.y)

	creature._move_along(ArmorPost.way_to(creature, creature.home), speeds.y, delta)

	# Água ou parede no caminho: a casa passa a ser ali, senão parava de frente para ela para sempre
	# (e, com a casa longe, desistia de toda briga e sarava a cada golpe).
	if is_zero_approx(creature._ground_speed):
		creature.home = creature.global_position


## Põe a estátua no ponto dela e a vira para onde olhava ao nascer; true quando está como nasceu.
static func _is_back_in_place(delta: float, creature: Creature) -> bool:
	var yaw: float = creature.home_yaw

	creature.global_position.x = creature.home.x
	creature.global_position.z = creature.home.z

	if creature.drive != null:
		creature.drive.velocity = Vector3.ZERO

	creature._face(Vector3(sin(yaw), 0.0, cos(yaw)), delta)

	if absf(angle_difference(creature.rotation.y, yaw)) > STATUE_TURNED:
		return false

	creature.rotation.y = yaw

	return true


## Quem desistiu da caça volta correndo; o rebanho, no mesmo trote da fuga.
static func _homing_share(creature: Creature) -> float:
	return FLEE_SPEED_SHARE if CreatureHerd.has(creature.species) else 1.0


## O estrondo de fogo que não feriu: quem passeava encara o jogador e sai atrás dele; quem não
## briga sem apanhar (o javali) ou nunca briga (o rebanho) foge e depois volta para casa.
static func scare(creature: Creature, impact: Impact, context: Node3D) -> void:
	var flat: Vector3 = creature._flat(impact.origin - creature.global_position)
	var is_blast: bool

	if creature.mood() != Creature.Mood.WANDER:
		return

	# A armadura dormindo só desperta quando ela mesma percebe o herói (ou ele a acerta).
	if creature.species == Creature.Species.LIVING_ARMOR and not ArmorTactics.in_sight(creature):
		return

	if flat.length_squared() > Creature.BLAST_SCARE_RANGE * Creature.BLAST_SCARE_RANGE:
		return

	is_blast = context is Fireball or GroundBlast.radius_of(impact, context) > 0.0

	if not is_blast:
		return

	if CreatureStats.AGGRO_BY_SPECIES[creature.species] > 0.0:
		notice(creature)

		return

	creature._mood = Creature.Mood.FLEE
	creature._flee_seconds = Creature.FLEE_SECONDS


## O susto de quem viu o jogador: encara e, passado NOTICE_SECONDS, sai com o bando atrás dele.
static func face_prey(delta: float, creature: Creature) -> void:
	creature._notice_seconds -= delta

	if creature.prey != null:
		creature._face(
			creature._flat(creature.prey.global_position - creature.global_position), delta
		)

	if creature._notice_seconds <= 0.0:
		creature._alert_group()
