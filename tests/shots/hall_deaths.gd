class_name HallDeaths
extends RefCounted
## As mortes das armaduras para olhar de perto (keep_halls_film --takes=cinza): uma de cada classe,
## em fila no salão dos juramentos, por um fio de vida.

## O meio da fila e o passo dela, de onde a câmera olha e onde o herói espera.
const MIDDLE: Vector3 = Vector3(37.0, 0.05, 12.0)
const GAP: Vector3 = Vector3(0.0, 0.0, 1.7)
const SEEN_FROM: Vector3 = Vector3(32.2, 1.75, 12.0)
const HERO: Vector3 = Vector3(28.0, 0.05, 12.0)
## Acordam antes de morrer; e quanto se vê de cada morte.
const ROOM: String = "Hall of oaths"
const WAKE_SECONDS: float = 0.7
const SECONDS: float = 7.5


## Põe em fila uma de cada classe, das que ainda estão de pé. Longe do herói os salões dormem, e
## os guardas deles nem nasceram.
static func line_up(halls: KeepHalls) -> Array[Creature]:
	var doomed: Array[Creature] = []
	var standing: Array[Creature] = []

	for band: HallGuards in halls.guards.values():
		for _unborn in band.left():
			band._process(0.0)

		standing.append_array(band.band())

	for role: String in LivingArmorModel.BODY_BY_ROLE:
		var listed: Array[Creature] = standing.filter(
			func(guard: Creature) -> bool: return guard.tactics.role == role
		)

		doomed.append(listed[0])

	for index in doomed.size():
		var guard: Creature = doomed[index]

		guard.process_mode = Node.PROCESS_MODE_INHERIT
		guard.reparent(halls.guards[ROOM])
		# O cercado do salão de onde ela veio a puxaria de volta no passo seguinte.
		guard.pen = doomed[0].pen
		guard.global_position = halls.to_global(MIDDLE + GAP * (index - 1.5))
		guard.rotation.y = PI * 0.5
		guard.reset_physics_interpolation()
		guard.vitals.take_damage(guard.vitals.value(Vitals.Pool.HEALTH) - 1.0)
		print(
			(
				"FILA %s em %s, à vista %s"
				% [
					guard.tactics.role,
					halls.to_local(guard.global_position),
					guard.is_visible_in_tree()
				]
			)
		)

	return doomed


## Cada uma cai da maneira da classe dela (Death_B), e não na que o dado der: quem morre sorteia
## duas vezes, e a segunda é a da queda (Creature._die).
static func load_dice(doomed: Array[Creature]) -> void:
	var dice: RandomNumberGenerator = RandomNumberGenerator.new()
	var chosen: int = 0

	dice.seed = chosen
	dice.randi()

	while dice.randi() % 2 == 0:
		chosen += 1
		dice.seed = chosen
		dice.randi()

	for guard in doomed:
		guard._random.seed = chosen


## Um golpe de ferro, de author.
static func cut_down(guard: Creature, author: Node3D) -> void:
	guard.take_world_impact(
		Impact.new(guard.global_position + Vector3.UP * 0.9, Vector3.RIGHT, 1.0, 100000.0), author
	)
