extends GutTest
## O jogo (som e física da água) e a thread que monta pedaços pedem os mesmos rios ao mesmo tempo.
## Sem a trava de WildsRivers as duas escreviam nas mesmas listas e o jogo caía com "double free or
## corruption" ao correr para longe.

const SEED: int = 7
const ROUNDS: int = 3
const REGIONS: int = 12


func test_two_threads_trace_the_same_rivers_as_one() -> void:
	var alone: WildsTerrain = WildsTerrain.new(SEED, 0)
	var expected: Array = _walk(alone, 0)
	var expected_strips: Array = _strips_of(alone)

	assert_gt(expected_strips.size(), 0, "o caminho passa por rios")

	for round_index in ROUNDS:
		var shared: WildsTerrain = WildsTerrain.new(SEED, 0)
		var thread: Thread = Thread.new()
		var here: Array
		var there: Array

		thread.start(_walk.bind(shared, 0))
		here = _walk(shared, 1)
		there = thread.wait_to_finish()

		assert_eq(there, expected, "a thread lê o mesmo terreno que leria sozinha")
		assert_eq(here, _walk(alone, 1), "o jogo lê o mesmo terreno que leria sozinho")
		assert_eq(_strips_of(shared), expected_strips, "nenhum trecho a mais, a menos ou trocado")


## Corre pelas regiões e guarda alturas, água e correnteza. shift separa os pontos das threads.
func _walk(terrain: WildsTerrain, shift: int) -> Array:
	var readings: Array = []

	for region in REGIONS:
		for step in 30:
			var point: Vector2 = Vector2(region * 512.0 + step * 16.0 + shift, step * 9.0)

			readings.append(terrain.height_at(point.x, point.y))
			readings.append(terrain.rivers.water_level(point))
			readings.append(terrain.rivers.flow_at(point))

	return readings


## Todos os trechos do caminho em ordem fixa: a ordem de traçado muda com quem chegou primeiro.
func _strips_of(terrain: WildsTerrain) -> Array:
	var area: Rect2 = Rect2(0.0, -512.0, REGIONS * 512.0, 1024.0)
	var strips: PackedFloat32Array = terrain.rivers.water_strips_in(area)
	var rows: Array = []

	@warning_ignore("integer_division")
	for strip in strips.size() / WildsRivers.STRIP_FLOATS:
		var start: int = strip * WildsRivers.STRIP_FLOATS

		rows.append(Array(strips.slice(start, start + WildsRivers.STRIP_FLOATS)))

	rows.sort()

	return rows
