extends GutTest
## Faixas cortadas da relva (WildsCutStrips): o zigue-zague inteiro cabe em WildsGrass.MAX_CUTS, com
## a largura que cada lâmina tem em cada ponto.

const BLADES: int = 6
const SEGMENTS: int = 16
const SEGMENT_LENGTH: float = 5.5
const FIRST_DISTANCE: float = 4.0
## A lâmina riscada abre com a distância (CleaveSight.half_width_at) e, inclinada, o meio da parte
## que roça a relva vai saindo para o lado (WildsSpellMarks.grass_reach).
const HALF_WIDTH_PER_METER: float = 0.17
const SIDE_PER_METER: float = 0.06
const SPREAD_DEGREES: float = 25.0

var _strips: WildsCutStrips


func before_each() -> void:
	_strips = WildsCutStrips.new()


## 96 trechos intercalados, três vezes MAX_CUTS: cada lâmina vira uma faixa só, e nenhuma sai da
## relva antes da hora.
func test_a_zigzag_of_widening_blades_keeps_one_strip_per_blade() -> void:
	_send_zigzag()

	assert_eq(_strips.count(), BLADES)
	assert_almost_eq(_half_width_at_start(0), _half_width_of(0), 0.001, "perto: a largura de perto")
	assert_almost_eq(
		_strips.half_widths[0], _half_width_of(SEGMENTS - 1), 0.001, "longe: a largura de longe"
	)


func test_each_strip_follows_its_blade_without_mowing_beside_it() -> void:
	var worst_offset: float = 0.0
	var worst_width: float = 0.0

	_send_zigzag()

	for step in BLADES * SEGMENTS:
		var blade: int = step % BLADES
		var segment: int = floori(float(step) / BLADES)
		var line: Vector4 = _strips.lines[blade]
		var share: float = (segment + 0.5) / SEGMENTS
		var middle: Vector2 = Vector2(line.x, line.y).lerp(Vector2(line.z, line.w), share)
		var ends: Array[Vector3] = _segment_of(blade, segment)
		var center: Vector3 = (ends[0] + ends[1]) / 2.0
		var width: float = lerpf(_half_width_at_start(blade), _strips.half_widths[blade], share)

		worst_offset = maxf(worst_offset, middle.distance_to(Vector2(center.x, center.z)))
		worst_width = maxf(worst_width, absf(width - _half_width_of(segment)))

	assert_lt(worst_offset, SIDE_PER_METER * SEGMENT_LENGTH, "no lugar, a menos de um degrau")
	assert_lt(worst_width, HALF_WIDTH_PER_METER * SEGMENT_LENGTH, "na largura, idem")


func test_a_turn_a_way_back_or_a_narrower_blade_starts_another_strip() -> void:
	_add(Vector3.ZERO, Vector3.RIGHT * 5.0, 1.0)
	_add(Vector3.RIGHT * 5.0, Vector3(9.0, 0.0, 3.0), 1.0)

	assert_eq(_strips.count(), 2, "curva")

	_strips.clear()
	_add(Vector3.ZERO, Vector3.RIGHT * 5.0, 1.0)
	_add(Vector3.RIGHT * 5.0, Vector3.ZERO, 1.0)

	assert_eq(_strips.count(), 2, "de volta")

	_strips.clear()
	_add(Vector3.ZERO, Vector3.RIGHT * 5.0, 3.0)
	_add(Vector3.RIGHT * 5.0, Vector3.RIGHT * 10.0, 1.0)

	assert_eq(_strips.count(), 2, "mais estreita")


func test_a_blade_does_not_lengthen_a_burn_nor_a_burn_a_blade() -> void:
	_add(Vector3.ZERO, Vector3.RIGHT * 5.0, -1.0)
	_add(Vector3.RIGHT * 5.0, Vector3.RIGHT * 10.0, 1.0)
	_add(Vector3.RIGHT * 10.0, Vector3.RIGHT * 15.0, -1.0)

	assert_eq(_strips.count(), 3)
	assert_eq(_strips.widenings, PackedFloat32Array([0.0, 0.0, 0.0]))


func _send_zigzag() -> void:
	for step in BLADES * SEGMENTS:
		var segment: int = floori(float(step) / BLADES)
		var ends: Array[Vector3] = _segment_of(step % BLADES, segment)

		_add(ends[0], ends[1], _half_width_of(segment))


func _add(start: Vector3, end: Vector3, half_width: float) -> void:
	_strips.add(start, end, half_width, WildsGrass.MAX_CUTS, WildsGrass.CUT_REGROW_SECONDS)


func _half_width_at_start(blade: int) -> float:
	return _strips.half_widths[blade] - _strips.widenings[blade]


func _half_width_of(segment: int) -> float:
	return HALF_WIDTH_PER_METER * (FIRST_DISTANCE + SEGMENT_LENGTH * (segment + 0.5))


func _segment_of(blade: int, segment: int) -> Array[Vector3]:
	var forward: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(SPREAD_DEGREES * blade))
	var distance: float = FIRST_DISTANCE + SEGMENT_LENGTH * segment
	var side: Vector3 = (
		forward.cross(Vector3.UP) * SIDE_PER_METER * (distance + SEGMENT_LENGTH / 2.0)
	)
	var start: Vector3 = forward * distance + side

	return [start, start + forward * SEGMENT_LENGTH]
