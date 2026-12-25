extends GutTest
## Os degraus baixos de pedra do campo (WildsLedges): parede curta com volta por fora, e nada perto
## dos lugares, das estradas nem na serra.

const SEED: int = 4242
const SIDE: int = 400
## Ladeira de prova: um metro a cada doze andados em x.
const SLOPE: float = 1.0 / 12.0
## Subida por metro que já é rocha no chão (rock_slope_full).
const ROCK_RISE: float = 1.1

var _ledges: WildsLedges


func before_all() -> void:
	_ledges = WildsLedges.new(SEED)


func test_the_open_field_has_short_walls_of_rock() -> void:
	var walls: int = 0
	var lifts: PackedFloat32Array = _field(1.0, 0.0)

	for index in lifts.size() - 1:
		if (index + 1) % SIDE != 0 and absf(lifts[index + 1] - lifts[index]) > ROCK_RISE:
			walls += 1

	assert_between(walls, 100, 8000, "pontos de parede em 16 hectares")
	assert_between(Array(lifts).max(), WildsLedges.HEIGHT.x, WildsLedges.HEIGHT.y)
	assert_eq(Array(lifts).min(), 0.0, "o degrau nunca cava a terra")


func test_places_and_mountains_keep_their_ground() -> void:
	assert_eq(Array(_field(WildsLedges.OPEN_RANGE.x, 0.0)).max(), 0.0)
	assert_eq(Array(_field(1.0, WildsLedges.MOUNTAIN_RANGE.x)).max(), 0.0)


func test_the_edge_of_a_road_keeps_its_ground() -> void:
	var trails: WildsTrails = WildsTrails.of_floor(1, Wilds.DEFAULT_SEED)
	var way: PackedVector2Array = trails.roads[0]["points"]

	for spot in way:
		assert_eq(_ledges.lift(spot.x, spot.y, spot.x * SLOPE, 1.0, 0.0, trails), 0.0)


func test_the_ground_falls_back_before_the_next_step() -> void:
	assert_almost_eq(WildsLedges.risen(WildsLedges.SPACING - 0.001), 0.0, 0.01)
	assert_almost_eq(WildsLedges.risen(WildsLedges.SPACING), 0.0, 0.01)


func test_the_same_seed_makes_the_same_steps() -> void:
	var again: WildsLedges = WildsLedges.new(SEED)

	for x in range(0, SIDE, 9):
		assert_eq(again.lift(x, 40.0, 5.0, 1.0, 0.0), _ledges.lift(x, 40.0, 5.0, 1.0, 0.0))


func _field(open_share: float, mountain: float) -> PackedFloat32Array:
	var lifts: PackedFloat32Array = PackedFloat32Array()

	for z in SIDE:
		for x in SIDE:
			lifts.append(_ledges.lift(x, z, x * SLOPE, open_share, mountain))

	return lifts
