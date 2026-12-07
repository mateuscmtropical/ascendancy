extends GutTest
## Bando de lobos: um de cada vez fecha, morde e assenta; o próximo só sai da roda depois da
## abertura do anterior (docs/combate_andar1.md: "um de cada vez dá o bote pelo flanco").

const FLAT_GROUND: float = 0.0
const STEPS_PER_SECOND: int = 60
const PACK_SIZE: int = 4
const WATCH_SECONDS: float = 8.0

var _prey: Node3D


func before_each() -> void:
	_prey = Node3D.new()
	add_child_autofree(_prey)


func test_a_wolf_pack_bites_one_at_a_time_each_bite_with_its_opening() -> void:
	var pack: Array[Creature] = _spawn_pack()
	var bite_seconds: Array[float] = []
	var was_recovering: Array[bool] = []
	var shortest_gap: float = INF
	var opening: float = (
		CreatureStats.RECOVER_BY_SPECIES[Creature.Species.WOLF]
		+ CreatureStats.WINDUP_BY_SPECIES[Creature.Species.WOLF]
	)

	was_recovering.resize(PACK_SIZE)
	was_recovering.fill(false)

	for tick in ceili(WATCH_SECONDS * STEPS_PER_SECOND):
		for index in PACK_SIZE:
			var wolf: Creature = pack[index]

			wolf._physics_process(1.0 / STEPS_PER_SECOND)

			if wolf.is_recovering() and not was_recovering[index]:
				bite_seconds.append(float(tick) / STEPS_PER_SECOND)

			was_recovering[index] = wolf.is_recovering()

	for index in range(1, bite_seconds.size()):
		shortest_gap = minf(shortest_gap, bite_seconds[index] - bite_seconds[index - 1])

	assert_gt(bite_seconds.size(), 2, "o bando morde: %s" % [bite_seconds])
	assert_gt(shortest_gap, opening - 0.05, "mordidas em %s" % [bite_seconds])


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
