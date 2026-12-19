extends GutTest
## Faixas cortadas da relva (WildsCutStrips): o zigue-zague inteiro cabe em WildsGrass.MAX_CUTS, com
## a largura e o lugar que cada lâmina tem em cada ponto, no plano, na subida e na descida.

const BLADES: int = 6
const SEGMENTS: int = 16
const SEGMENT_LENGTH: float = 5.5
const EYE_HEIGHT: float = 1.7
const FIRST_DISTANCE: float = 2.0
## A lâmina riscada abre com a distância (CleaveSight.half_width_at) até a largura máxima.
const HALF_WIDTH_PER_METER: float = 0.25
const SPREAD_DEGREES: float = 12.0
## Quanto a lâmina sobe ou desce em relação ao chão, por metro: mirando para baixo, reto, reto numa
## descida de 5% e 5 graus para cima.
const CLIMBS: Array[float] = [-0.17, 0.0, 0.05, 0.09]

var _strips: WildsCutStrips
var _wholes: Array[Impact] = []


func before_each() -> void:
	_restart()


## 96 trechos intercalados, três vezes MAX_CUTS: a relva de perto voltava com a lâmina ainda voando.
func test_a_zigzag_fits_whole_on_any_ground() -> void:
	for climb in CLIMBS:
		_restart()
		_send_zigzag(climb)

		assert_lte(_strips.count(), WildsGrass.MAX_CUTS / 2, "subindo %.2f por metro" % climb)


func test_each_strip_stays_where_its_blade_cut() -> void:
	for climb in CLIMBS:
		_restart()
		_send_zigzag(climb)

		assert_lt(_worst_miss(climb), 1.5, "subindo %.2f por metro" % climb)


## Os ladrilhos se acham pela largura maior da faixa, esteja ela no começo ou no fim.
func test_a_narrowing_strip_keeps_its_widest_width_for_the_tile_masks() -> void:
	var blade: Impact = _wholes[0]

	_add(Vector3.ZERO, Vector3.RIGHT * 5.0, 3.0, blade)
	_add(Vector3.RIGHT * 5.0, Vector3.RIGHT * 10.0, 2.0, blade)

	assert_eq(_strips.count(), 1)
	assert_almost_eq(_strips.half_widths[0], 2.0, 0.001)
	assert_almost_eq(_strips.widest()[0], 3.0, 0.001)


func test_a_turn_a_way_back_a_gap_or_another_blade_starts_another_strip() -> void:
	var cases: Dictionary[String, Vector4] = {
		"curva": Vector4(5.0, 0.0, 9.0, 3.0),
		"de volta": Vector4(5.0, 0.0, 0.0, 0.0),
		"pulou chão": Vector4(12.0, 0.0, 17.0, 0.0),
	}

	for title in cases:
		var line: Vector4 = cases[title]

		_restart()
		_add(Vector3.ZERO, Vector3.RIGHT * 5.0, 1.0, _wholes[0])
		_add(Vector3(line.x, 0.0, line.y), Vector3(line.z, 0.0, line.w), 1.0, _wholes[0])

		assert_eq(_strips.count(), 2, title)

	_restart()
	_add(Vector3.ZERO, Vector3.RIGHT * 5.0, 1.0, _wholes[0])
	_add(Vector3.RIGHT * 5.0, Vector3.RIGHT * 10.0, 1.0, _wholes[1])
	_add(Vector3.RIGHT * 10.0, Vector3.RIGHT * 15.0, -1.0, null)

	assert_eq(_strips.count(), 3, "outra lâmina, e um queimado")


func _restart() -> void:
	_strips = WildsCutStrips.new()
	_wholes.clear()

	for blade in BLADES:
		_wholes.append(Impact.new(Vector3.ZERO, Vector3.FORWARD, 1.0, 1000.0))


func _send_zigzag(climb: float) -> void:
	for step in BLADES * SEGMENTS:
		var blade: int = step % BLADES
		var cut: Dictionary = _cut_of(blade, floori(float(step) / BLADES), climb)

		if cut["half_width"] > 0.0:
			_add(cut["start"], cut["end"], cut["half_width"], _wholes[blade])


## A maior distância (m) entre a faixa e o meio ou a largura de algum trecho, medida no meio dele.
func _worst_miss(climb: float) -> float:
	var worst: float = 0.0

	for step in BLADES * SEGMENTS:
		var blade: int = step % BLADES
		var cut: Dictionary = _cut_of(blade, floori(float(step) / BLADES), climb)

		if cut["half_width"] > 0.0:
			worst = maxf(worst, _miss_of(cut, _wholes[blade]))

	return worst


func _miss_of(cut: Dictionary, whole: Impact) -> float:
	var middle: Vector3 = (cut["start"] + cut["end"]) / 2.0
	var best: float = INF

	for index in _strips.count():
		var line: Vector4 = _strips.lines[index]
		var start: Vector2 = Vector2(line.x, line.y)
		var axis: Vector2 = Vector2(line.z, line.w) - start
		var share: float = clampf(
			(Vector2(middle.x, middle.z) - start).dot(axis) / axis.length_squared(), 0.0, 1.0
		)
		var width: float = _strips.half_widths[index] - _strips.widenings[index] * (1.0 - share)
		var offset: float = (start + axis * share).distance_to(Vector2(middle.x, middle.z))

		if _strips._blades[index] == whole:
			best = minf(best, maxf(offset, absf(width - cut["half_width"])))

	return best


func _add(start: Vector3, end: Vector3, half_width: float, blade: Impact) -> void:
	_strips.add(start, end, half_width, WildsGrass.MAX_CUTS, WildsGrass.CUT_REGROW_SECONDS, blade)


## O trecho de uma lâmina inclinada a 45 graus, como WildsSpellMarks._cut_grass o manda à relva.
func _cut_of(blade: int, segment: int, climb: float) -> Dictionary:
	var forward: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(SPREAD_DEGREES * blade))
	var distance: float = FIRST_DISTANCE + SEGMENT_LENGTH * segment
	var impact: Impact = Impact.new(forward * distance, forward, 0.3, 1000.0, SEGMENT_LENGTH)
	var reach: Vector2
	var start: Vector3

	impact.roll = PI / 4.0 if blade % 2 == 0 else -PI / 4.0
	impact.half_width = minf(
		HALF_WIDTH_PER_METER * (distance + SEGMENT_LENGTH / 2.0), CleaveSight.MAX_HALF_WIDTH
	)
	reach = WildsSpellMarks.grass_reach(impact, EYE_HEIGHT + climb * distance)
	start = impact.origin + forward.cross(Vector3.UP) * (reach.x + reach.y) / 2.0

	return {
		"start": start,
		"end": start + forward * SEGMENT_LENGTH,
		"half_width": (reach.y - reach.x) / 2.0,
	}
