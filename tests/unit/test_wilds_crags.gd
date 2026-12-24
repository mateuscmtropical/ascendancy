extends GutTest
## As falésias das montanhas (WildsCrags): parede e patamar na serra, nada no campo, e o caminho até
## os lugares do andar como era.

const SEED: int = 4242
const MOUNTAIN: float = 1.0
## Ladeira de prova: sobe um metro a cada metro andado em x.
const SLOPE: float = 1.0
const LENGTH: int = 400

var _crags: WildsCrags


func before_all() -> void:
	_crags = WildsCrags.new(SEED)


func test_the_plain_keeps_its_ground() -> void:
	for x in range(0, LENGTH, 7):
		assert_eq(_crags.shaped(x, 30.0, 12.5, 0.0), 12.5)


func test_a_mountain_slope_breaks_into_walls_and_ledges() -> void:
	var rises: Array = _rises_along(_crags)
	var walls: int = rises.filter(func(rise: float) -> bool: return absf(rise) > 2.0).size()
	var ledges: int = rises.filter(func(rise: float) -> bool: return absf(rise) < 0.45).size()

	assert_gt(walls, LENGTH / 20.0, "paredes mais a pique que 63 graus")
	assert_gt(ledges, LENGTH / 8.0, "patamares em que se anda")


func test_the_mountain_never_moves_more_than_a_step() -> void:
	for x in LENGTH:
		var ground: float = x * SLOPE

		assert_almost_eq(_crags.shaped(x, 0.0, ground, MOUNTAIN), ground, WildsCrags.STEP * 0.7)


func test_steps_have_no_gap_between_them() -> void:
	for wideness: float in [-1.0, 0.0, 1.0]:
		for number in range(-3, 4):
			var edge: float = number * WildsCrags.STEP

			assert_almost_eq(
				WildsCrags.stepped(edge - 0.0001, wideness),
				WildsCrags.stepped(edge, wideness),
				0.01
			)


func test_there_are_no_cliffs_around_a_place() -> void:
	var place: WildsPlace = WildsPlace.new()
	var spared: WildsCrags = WildsCrags.new(SEED)

	place.center = Vector2(200.0, 0.0)
	place.clear_half = 20.0
	spared.spare([place] as Array[WildsPlace])

	for x in range(100, 301):
		assert_eq(spared.shaped(x, 0.0, x * SLOPE, MOUNTAIN), x * SLOPE)


func test_the_edge_of_a_road_keeps_the_slope_it_had() -> void:
	var trails: WildsTrails = WildsTrails.of_floor(1, Wilds.DEFAULT_SEED)
	var way: PackedVector2Array = trails.roads[0]["points"]

	for spot in way:
		assert_eq(_crags.shaped(spot.x, spot.y, spot.x * SLOPE, MOUNTAIN, trails), spot.x * SLOPE)


func test_the_same_seed_makes_the_same_cliffs() -> void:
	assert_eq(_rises_along(WildsCrags.new(SEED)), _rises_along(_crags))


func _rises_along(crags: WildsCrags) -> Array:
	return range(LENGTH).map(
		func(x: int) -> float:
			return (
				crags.shaped(x + 1.0, 0.0, (x + 1.0) * SLOPE, MOUNTAIN)
				- crags.shaped(x, 0.0, x * SLOPE, MOUNTAIN)
			)
	)
