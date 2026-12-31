class_name SpireFolk
extends HavenBackFolk
## A gente de Spirewick: quem passeia pelas alamedas e pelas ruas em roda, quem vende vela e flor na
## feira e quem compra, quem senta nos bancos, quem cuida das colmeias, das hortas e do varal, e os
## fundidores do sino novo. A cidade vai em grupos: os trechos das alamedas, os arcos das ruas em
## roda e as casas de uma grade, cada um só de pé perto do jogador. Quantos e onde: números do
## Claude.

const CELL: float = 42.0
const ARC: float = 60.0
const ARC_LANES: Array[float] = [1.3, -1.2]
const ARC_POINTS: int = 7
## De cada tantas peças de quintal, e de cada tantos bancos, um tem gente.
const YARD_STEP: int = 3
const BENCH_STEP: int = 3
const MOST_IN_CELL: int = 7
const NEAR: float = 52.0
const AWAY: float = 68.0

var arcs: Array[PackedVector2Array] = []
## Casa da grade -> quem faz o quê ali: [função, dado].
var jobs: Array[Array] = []
var job_spots: PackedVector2Array = PackedVector2Array()

var _layout: WildsSpireLayout


func _init(place: WildsPlace, who_looks: Node3D) -> void:
	super(place, who_looks)
	local_manner = &"spire"
	name = "SpireFolk"
	_layout = place.layout as WildsSpireLayout
	lanes = LANES
	gather_distance = NEAR
	part_distance = AWAY
	stretches = cut(_avenues())
	_cut_arcs(WildsSpirePlan.ROUND.x)
	_cut_arcs(WildsSpirePlan.WICK_STREET.x)
	_cut_arcs(WildsSpirePlan.GARDEN_LANE.x)
	_give_jobs()


func group_count() -> int:
	return stretches.size() + arcs.size() + jobs.size()


func away_from(index: int, here: Vector3) -> float:
	var spot: Vector2 = Vector2(here.x, here.z)
	var nearest: float = INF

	if index < stretches.size():
		return WildsPlace.distance_to_rect(stretches[index].rect(), here.x, here.z)

	if index >= stretches.size() + arcs.size():
		return maxf(
			job_spots[index - stretches.size() - arcs.size()].distance_to(spot) - CELL * 0.6, 0.0
		)

	for point in arcs[index - stretches.size()]:
		nearest = minf(nearest, point.distance_to(spot))

	return nearest


func _avenues() -> Array[WildsHavenStreets.Street]:
	var found: Array[WildsHavenStreets.Street] = []

	for quarter in 4:
		var way: Vector2 = Vector2.from_angle(PI * 0.5 * quarter)

		found.append(
			WildsHavenStreets.Street.new(
				_place.center + way * WildsSpirePlan.ROUND.x,
				_place.center + way * WildsSpirePlan.WALL,
				WildsSpirePlan.AVENUE_HALF,
				true
			)
		)

	return found


func _cut_arcs(radius: float) -> void:
	var count: int = roundi(TAU * radius / ARC)

	for index in count:
		var points: PackedVector2Array = PackedVector2Array()

		for step in ARC_POINTS:
			var turn: float = TAU * (index + float(step) / (ARC_POINTS - 1)) / count

			points.append(_place.center + Vector2.from_angle(turn) * radius)

		arcs.append(points)


## Separa por casa da grade os lugares de trabalho, os bancos e as bancas da planta.
func _give_jobs() -> void:
	var by_cell: Dictionary[Vector2i, Array] = {}
	var number: int = 0
	var foundry: Vector2 = _place.center + WildsSpirePlan.square_at(WildsSpirePlan.FOUNDRY)

	for stall in _layout.stalls:
		var kept: Array = by_cell.get_or_add(_cell_of(Vector2(stall.x, stall.y)), [])

		kept.append([_vend.bind(stall, number)])
		kept.append([_buy.bind(stall)])
		number += 1

	for piece in _layout.pieces:
		var is_bench: bool = piece[0] == WildsPlaceParts.Part.BENCH
		var is_founder: bool = foundry.distance_to(piece[1]) < WildsSpirePlan.SQUARE.y

		if not HavenYardWork.STATIONS.has(piece[0]):
			continue

		number += 1

		if not is_founder and number % (BENCH_STEP if is_bench else YARD_STEP) != 0:
			continue

		for place: Array in HavenYardWork.STATIONS[piece[0]]:
			var station: HavenYardWork.Station = HavenYardWork.station_at(piece, place)
			var kept: Array = by_cell.get_or_add(_cell_of(piece[1]), [])

			if kept.size() < MOST_IN_CELL or is_founder:
				kept.append([_work.bind(station)])

	for cell in by_cell:
		jobs.append(by_cell[cell])
		job_spots.append((Vector2(cell) + Vector2.ONE * 0.5) * CELL)


static func _cell_of(spot: Vector2) -> Vector2i:
	return Vector2i((spot / CELL).floor())


func _gather(index: int) -> void:
	_open_crew(index)

	if index < stretches.size():
		for lane in lanes.size():
			_recruits.append(_stroll.bind(index, lane))

		return

	if index < stretches.size() + arcs.size():
		for lane in ARC_LANES.size():
			_recruits.append(_stroll_round.bind(index, lane))

		return

	for job: Array in jobs[index - stretches.size() - arcs.size()]:
		_recruits.append(_take_job.bind(index, job[0]))


func _take_job(index: int, job: Callable) -> void:
	job.call(index)


## Vai e volta pelo arco da rua, numa faixa só dele.
func _stroll_round(index: int, lane: int) -> void:
	var walker: BeatWalker = _new_walker(index)
	var way: PackedVector2Array = PackedVector2Array()
	var back: PackedVector2Array

	for point in arcs[index - stretches.size()]:
		way.append(point + _place.center.direction_to(point) * ARC_LANES[lane])

	if lane == 1:
		way.reverse()

	back = way.duplicate()
	back.reverse()
	walker.beat = way + back.slice(1, -1)
	walker.stops = [0, way.size() - 1]
	walker.walk_speed = PACES[(lane + index) % PACES.size()]
	_equip(walker, index, lane)
	_enlist(_crews[index], walker, _place, way[0], way[1])
