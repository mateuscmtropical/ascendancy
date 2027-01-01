extends GutTest
## Como cada armadura viva anda e ataca (ArmorStalk, ArmorPress, ArmorSkirmish, ArmorDrive), pelo
## que o dono viu ao jogar (31/12): "a movimentação de todas está bem travada, principalmente a do
## assassino, ele agacha mas não ataca muitas vezes". A versão dele, medida por esta mesma conta:
## 6,2 s entre os ataques da assassina com o herói de frente; um golpe por minuto em quem corre;
## arqueira e maga paradas 59% do tempo; arranques de parada à corrida num quadro só.

const ARMOR: Creature.Species = Creature.Species.LIVING_ARMOR
const STEP: float = 1.0 / 60.0
## A corrida do herói (PlayerController.SPEED_BY_STANCE).
const HERO_RUN: float = 5.2
## O que o herói precisa (s) para chegar e dar dois golpes.
const TWO_CUTS: float = 0.95

var _prey: Node3D
var _seconds: float


func before_each() -> void:
	_prey = Node3D.new()
	_seconds = 0.0
	add_child_autofree(_prey)


## O herói nunca tira os olhos dela: nem assim ela fica agachada à espera.
func test_the_assassin_keeps_attacking_a_hero_who_never_shows_his_back() -> void:
	var assassin: Creature = _spawn(ArmorTactics.ASSASSIN, Vector3(0.5, 0.0, 6.0))
	var waits: Array[float] = await _waits_between_chains(assassin, 30.0, _face_it)

	assert_gt(waits.size(), 6, "chains in half a minute: " + str(waits))
	assert_lt(waits.max(), 2.6, "it never circles for long: " + str(waits))


## Acabada a cadeia ela não recua nem para: anda em volta dele, de olhos nele e sem atacar, e o aço
## dela já não desvia golpe nenhum (itens 38 e 44 do dono, 01/01: a abertura é "ele sem atacar,
## andando, analisando o oponente", nunca cansaço).
func test_after_each_chain_the_blades_walk_round_him_open_and_watching() -> void:
	for role: String in [ArmorTactics.WARRIOR, ArmorTactics.ASSASSIN]:
		var armor: Creature = _spawn(role, Vector3(0.5, 0.0, 6.0))
		var studies: Array[float] = []
		var walked: float = 0.0
		var was_studying: bool = false

		_seconds = 0.0
		await wait_physics_frames(2)
		armor.alert()

		while _seconds < 30.0:
			var stood: Vector3 = armor.global_position
			var is_studying: bool = armor.tactics.is_studying(armor)

			_tick(armor, _face_it)

			if is_studying and not was_studying:
				studies.append(0.0)

			was_studying = is_studying

			if not is_studying or armor._artist.is_busy():
				continue

			studies[-1] += STEP
			walked += armor.global_position.distance_to(stood)
			assert_lt(armor.global_position.length(), 3.2, role + " stays by him")
			assert_gt(-armor.global_basis.z.dot(armor.global_position.normalized()), 0.7, role)

		assert_gt(studies.size(), 4, role + " ends every chain so")
		# O último pode estar no meio.
		assert_gt(studies.slice(0, -1).min(), TWO_CUTS, role + ": " + str(studies))
		assert_gt(walked / studies.reduce(_sum, 0.0), 0.8, role + " never stands still")
		armor.free()


## Ele olha para o outro lado: ela corre para as costas dele antes de golpear.
func test_the_assassin_takes_the_back_of_a_hero_who_looks_away() -> void:
	var assassin: Creature = _spawn(ArmorTactics.ASSASSIN, Vector3(3.5, 0.0, 0.0))

	await wait_physics_frames(2)
	assassin.alert()

	while not assassin.is_winding_up() and _seconds < 4.0:
		_tick(assassin, _stand)

	assert_lt(_seconds, 4.0, "it does strike")
	assert_lt(assassin.global_position.z, 0.0, "from behind")


func test_the_blades_reach_a_hero_who_runs() -> void:
	for role: String in [ArmorTactics.WARRIOR, ArmorTactics.ASSASSIN]:
		var chaser: Creature = _spawn(role, Vector3(0.0, 0.0, 7.0))
		var waits: Array[float] = await _waits_between_chains(chaser, 30.0, _run_round)

		assert_gt(waits.size(), 3, role + " attacks who runs from it: " + str(waits))
		chaser.free()


## Quem persegue não abre sempre com o golpe de maior alcance.
func test_a_chase_does_not_always_end_in_the_same_blow() -> void:
	for role: String in [ArmorTactics.WARRIOR, ArmorTactics.ASSASSIN]:
		var openers: Dictionary[StringName, bool] = {}

		for turn in 12:
			var chaser: Creature = _spawn(role, Vector3(0.0, 0.0, 14.0), turn)

			await wait_physics_frames(1)
			chaser.alert()

			while not chaser._artist.is_busy() and _seconds < 8.0 * (turn + 1):
				_tick(chaser, _face_it)

			openers[chaser._artist.current()] = true
			chaser.free()

		assert_gt(openers.size(), 1, role + ": " + str(openers.keys()))


func test_who_shoots_never_stands_still_between_shots() -> void:
	for role: String in [ArmorTactics.ARCHER, ArmorTactics.MAGE]:
		var shooter: Creature = _spawn(role, Vector3(0.0, 0.0, 11.0))
		var still: float = 0.0
		var free: float = 0.0
		var stood: Vector3

		await wait_physics_frames(2)
		shooter.alert()

		while _seconds < 20.0:
			stood = shooter.global_position
			_tick(shooter, _face_it)

			if not shooter._artist.is_busy():
				free += STEP
				still += STEP if shooter.global_position.distance_to(stood) < 0.3 * STEP else 0.0

		assert_gt(free, 5.0, role + " is not shooting all the time")
		assert_lt(still, free * 0.12, role + " walks while it does not shoot")
		assert_between(shooter.global_position.length(), 5.0, 17.0, role + " keeps its distance")
		shooter.free()
		_seconds = 0.0


func test_the_archer_turns_and_runs_from_who_comes_close() -> void:
	var archer: Creature = _spawn(ArmorTactics.ARCHER, Vector3(0.0, 0.0, 3.0))
	var fastest: float = 0.0
	var stood: Vector3

	await wait_physics_frames(2)
	archer.alert()
	archer._cooldown = 5.0

	while _seconds < 1.0:
		stood = archer.global_position
		_tick(archer, _stand)
		fastest = maxf(fastest, archer.global_position.distance_to(stood) / STEP)

	assert_gt(archer.global_position.length(), 5.5, "it is away")
	assert_gt(fastest, 4.0, "running")
	assert_gt(archer.global_basis.z.z, 0.5, "with its back to him")


## A parede atrás dela: foge pelo lado que tem chão.
func test_a_cornered_archer_runs_along_the_wall() -> void:
	var archer: Creature = _spawn(ArmorTactics.ARCHER, Vector3(0.0, 0.0, 3.0))
	var wall: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()

	box.size = Vector3(30.0, 3.0, 0.5)
	shape.shape = box
	wall.collision_layer = Destruction.WORLD_LAYER
	wall.add_child(shape)
	wall.position = Vector3(0.0, 1.5, 4.5)
	add_child_autofree(wall)
	await wait_physics_frames(2)
	archer.alert()
	archer._cooldown = 5.0

	while _seconds < 1.0:
		_tick(archer, _stand)

	assert_gt(absf(archer.global_position.x), 2.5, "sideways")
	assert_lt(archer.global_position.z, 4.3, "and not through the wall")


## O peso: entre golpes, nenhuma muda de velocidade mais depressa do que as pernas dela dão.
func test_no_armor_starts_or_stops_dead() -> void:
	for role: String in ArmorDrive.RATES:
		var armor: Creature = _spawn(role, Vector3(0.0, 0.0, 8.0))
		var most: float = maxf(ArmorDrive.RATES[role].x, ArmorDrive.RATES[role].y)
		var before: Vector3 = Vector3.ZERO
		var worst: float = 0.0
		var was_free: bool = false
		var stood: Vector3
		var speed: Vector3

		await wait_physics_frames(2)
		armor.alert()

		while _seconds < 12.0:
			stood = armor.global_position
			_tick(armor, _run_round)
			speed = (armor.global_position - stood) / STEP

			if was_free and not armor._artist.is_busy():
				worst = maxf(worst, (speed - before).length() / STEP)

			was_free = not armor._artist.is_busy()
			before = speed

		assert_lt(worst, most * ArmorDrive.STRIKE_BRAKE * 1.1, role)
		armor.free()
		_seconds = 0.0


## As outras espécies continuam a arrancar e parar como sempre.
func test_only_the_armors_have_weight() -> void:
	var wolf: Creature = Creature.new()

	wolf.species = Creature.Species.WOLF
	wolf.prey = _prey
	add_child_autofree(wolf)
	assert_null(wolf.drive)
	assert_not_null(_spawn(ArmorTactics.WARRIOR, Vector3.BACK * 4.0).drive)


## As esperas (s) entre o fim de uma cadeia e o começo da outra; hero(armor) move o herói.
func _waits_between_chains(armor: Creature, seconds: float, hero: Callable) -> Array[float]:
	var waits: Array[float] = []
	var wait: float = 0.0
	var was_busy: bool = false
	var until: float = _seconds + seconds

	await wait_physics_frames(2)
	armor.alert()

	while _seconds < until:
		_tick(armor, hero)

		if armor._artist.is_busy():
			if not was_busy:
				waits.append(wait)

			wait = 0.0
		else:
			wait += STEP

		was_busy = armor._artist.is_busy()

	return waits


func _tick(armor: Creature, hero: Callable) -> void:
	_seconds += STEP
	hero.call(armor)
	armor._physics_process(STEP)


func _sum(one: float, other: float) -> float:
	return one + other


func _stand(_armor: Creature) -> void:
	pass


func _face_it(armor: Creature) -> void:
	_prey.look_at(armor.global_position + Vector3.FORWARD * 0.001, Vector3.UP, true)


## Em volta de um círculo de 12 m, de frente para onde vai.
func _run_round(_armor: Creature) -> void:
	var angle: float = _seconds * HERO_RUN / 12.0
	var there: Vector3 = Vector3(sin(angle), 0.0, cos(angle) - 1.0) * 12.0

	if there.distance_to(_prey.global_position) > 0.001:
		_prey.look_at(there, Vector3.UP, true)

	_prey.global_position = there


func _spawn(role: String, spot: Vector3, dice: int = 3) -> Creature:
	var creature: Creature = Creature.new()

	creature.species = ARMOR
	creature.tactics = ArmorTactics.of_role(role)
	creature.is_archer = role == ArmorTactics.ARCHER
	creature.prey = _prey
	creature.ground = func(_x: float, _z: float) -> float: return 0.0
	creature.position = spot
	creature.group = [creature]
	creature.seed_random(dice)
	add_child_autofree(creature)
	creature.set_physics_process(false)

	return creature
