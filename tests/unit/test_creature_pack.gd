extends GutTest
## Bando de lobos: um de cada vez entra com a cadeia dele; o próximo só sai da roda depois que o
## último acerto do anterior saiu e o bando respirou (docs/combate_andar1.md: "um de cada vez dá o
## bote pelo flanco").

const FLAT_GROUND: float = 0.0
const STEPS_PER_SECOND: int = 60
const PACK_SIZE: int = 4
const WATCH_SECONDS: float = 14.0

var _prey: Node3D


func before_each() -> void:
	_prey = Node3D.new()
	add_child_autofree(_prey)


func test_a_wolf_pack_attacks_one_at_a_time_with_a_breath_between_strings() -> void:
	var pack: Array[Creature] = _spawn_pack()
	var turns: Array[int] = []
	var ended: float = -INF
	var shortest_breath: float = INF
	var last: int = -1

	for tick in ceili(WATCH_SECONDS * STEPS_PER_SECOND):
		var busy: Array = []

		for wolf in pack:
			wolf._physics_process(1.0 / STEPS_PER_SECOND)

		busy = range(PACK_SIZE).filter(func(index: int) -> bool: return pack[index].is_winding_up())
		assert_lte(busy.size(), 1, "two blows on the way at once")

		if busy.is_empty():
			continue

		if busy[0] != last:
			turns.append(busy[0])
			shortest_breath = minf(shortest_breath, tick - ended)
			last = busy[0]

		ended = tick

	assert_gt(turns.size(), 3, "o bando reveza: %s" % [turns])
	assert_gt(shortest_breath / STEPS_PER_SECOND, PackHunt.BREATH.x - 0.05, "%s" % [turns])


## Quatro lobos já colados no jogador, caçando, num bando só.
func _spawn_pack() -> Array[Creature]:
	var pack: Array[Creature] = []

	for index in PACK_SIZE:
		var wolf: Creature = Creature.new()
		var angle: float = TAU * index / PACK_SIZE

		wolf.species = Creature.Species.WOLF
		wolf.prey = _prey
		wolf.ground = func(_x: float, _z: float) -> float: return FLAT_GROUND
		wolf.position = Vector3(sin(angle), 0.0, cos(angle)) * 1.5
		wolf.group = pack
		pack.append(wolf)
		add_child_autofree(wolf)

	for wolf in pack:
		wolf.alert()

	return pack
