class_name HavenBackFolk
extends HavenCrowd
## A gente das ruas de trás de Glasshaven: quem passa (um em cada três com um caixote de colheita
## nos braços), quem vende nas bancas e nas lojinhas, quem senta no banco da porta, e quem trabalha
## nos quintais (HavenYardWork). As casas tapam a vista: a gente da rua em que se está aparece de
## longe, a das outras e dos quintais só de perto. Quantos e onde: números do Claude.

const STROLL_LANES: Array[float] = [0.7, -0.7]
const SEEN_FROM: float = 58.0
const LOST_FROM: float = 76.0
## Quem as casas tapam conta como estando estes metros mais longe.
const BEHIND_HOUSES: float = 34.0
## Além da beira da rua, ainda se vê o comprimento dela.
const STREET_SIGHT: float = 3.0
const VENDOR_BACK: float = 0.95
const BUYER_AHEAD: float = 1.05
const PORTER_STEP: int = 3
const SITTER_STEP: int = 2
const CARRY: StringName = &"ual2/Walk_Carry"
const CRATES: Array[PackedScene] = [
	preload("res://art/props/FarmCrate_Apple.gltf"),
	preload("res://art/props/FarmCrate_Carrot.gltf")
]
const CRATE_AT: Vector3 = Vector3(0.0, 1.0, 0.42)
const CRATE_SIZE: float = 0.75
const VENDING: Array[StringName] = [WalkingNpc.CHAT_ANIMATION, &"ual2/Idle_FoldArms", &"ual1/Idle"]
const CUT_THROUGH_SPEED: float = 1.1


func _init(place: WildsPlace, who_looks: Node3D) -> void:
	super(place, who_looks)
	name = "BackFolk"

	if _plan != null:
		stretches = cut(_plan.back_streets)

	lanes = STROLL_LANES
	gather_distance = SEEN_FROM
	part_distance = LOST_FROM


## Os trechos de rua e, depois deles, os quintais.
func group_count() -> int:
	return stretches.size() + _plan.yards.size()


func away_from(index: int, here: Vector3) -> float:
	var away: float
	var aside: float

	if index >= stretches.size():
		away = WildsPlace.distance_to_rect(yard_of(index).ground, here.x, here.z)

		return away if away == 0.0 else away + BEHIND_HOUSES

	away = super(index, here)
	aside = absf((Vector2(here.x, here.z) - stretches[index].from).dot(_way_of(index).orthogonal()))

	return away if aside < stretches[index].half + STREET_SIGHT else away + BEHIND_HOUSES


func yard_of(index: int) -> WildsHavenYards.Yard:
	return _plan.yards[index - stretches.size()]


## Os pontos (leste, sul, giro) de uma lista do plano que dão para o trecho.
func along(index: int, spots: PackedVector3Array) -> Array[Vector3]:
	var way: Vector2 = _way_of(index)
	var found: Array[Vector3] = []

	for spot in spots:
		var from: Vector2 = Vector2(spot.x, spot.y) - stretches[index].from
		var is_facing: bool = absf(WildsPlaceSink.facing(spot.z).dot(way)) < 0.5
		var is_beside: bool = absf(from.dot(way.orthogonal())) < WildsHavenPlan.AVENUE_REACH * 0.65

		if is_facing and is_beside and from.dot(way) >= 0.0 and from.dot(way) < _length_of(index):
			found.append(spot)

	return found


func _way_of(index: int) -> Vector2:
	return stretches[index].from.direction_to(stretches[index].to)


func _gather(index: int) -> void:
	_open_crew(index)

	if index >= stretches.size():
		_gather_yard(index)
	else:
		_gather_street(index)


func _gather_street(index: int) -> void:
	var counters: Array[Vector3] = along(index, _plan.corner_counters)
	var seats: Array[Vector3] = along(index, _plan.seats)
	var stalls: Array[Vector3] = along(index, _plan.stalls)

	for lane in lanes.size():
		_recruits.append(_stroll.bind(index, lane))

	for stall in stalls.size():
		_recruits.append(_vend.bind(index, stalls[stall], stall))

		if stall % 2 == index % 2:
			_recruits.append(_buy.bind(index, stalls[stall]))

	for shop in range(index % SHOPPER_STEP, counters.size(), SHOPPER_STEP):
		_recruits.append(_browse.bind(index, counters[shop]))

	for seat in range(index % SITTER_STEP, seats.size(), SITTER_STEP):
		_recruits.append(_sit.bind(index, seats[seat]))


func _gather_yard(index: int) -> void:
	for station in HavenYardWork.stations_of(yard_of(index)):
		_recruits.append(_work.bind(index, station))

	if not yard_of(index).alleys.is_empty():
		_recruits.append(_cut_through.bind(index))


func _vend(index: int, stall: Vector3, number: int) -> void:
	var walker: BeatWalker = _new_walker(index)
	var out: Vector2 = WildsPlaceSink.facing(stall.z)
	var spot: Vector2 = Vector2(stall.x, stall.y)

	walker.idle_animation = VENDING[(index + number) % VENDING.size()]
	_enlist(_crews[index], walker, _place, spot - out * VENDOR_BACK, spot + out)


func _buy(index: int, stall: Vector3) -> void:
	var walker: BeatWalker = _new_walker(index)
	var spot: Vector2 = Vector2(stall.x, stall.y)

	walker.idle_animation = LOOKING[_crews[index].get_child_count() % LOOKING.size()]
	_enlist(
		_crews[index], walker, _place, spot + WildsPlaceSink.facing(stall.z) * BUYER_AHEAD, spot
	)


func _sit(index: int, seat: Vector3) -> void:
	var walker: BeatWalker = _new_walker(index)
	var here: Vector2 = seat_on(seat)

	walker.idle_animation = HavenYardWork.SIT
	_enlist(_crews[index], walker, _place, here, here + WildsPlaceSink.facing(seat.z))


## Onde fica quem senta no banco da porta: o assento está 30 cm à frente da parede.
static func seat_on(seat: Vector3) -> Vector2:
	return (
		Vector2(seat.x, seat.y) + WildsPlaceSink.facing(seat.z) * (0.3 + TavernSeats.SITTER_FORWARD)
	)


func _work(index: int, station: HavenYardWork.Station) -> void:
	var worker: HavenWorker = _new_walker(index, HavenWorker) as HavenWorker

	if station.is_still():
		worker.idle_animation = station.tasks[0]
	else:
		worker.tasks = station.tasks

	_enlist(_crews[index], worker, _place, station.here, station.facing)


## Quem corta caminho pelo quintal, de um beco ao outro.
func _cut_through(index: int) -> void:
	var walker: BeatWalker = _new_walker(index)
	var beat: PackedVector2Array = HavenYardWork.round_of(yard_of(index))

	walker.beat = beat
	walker.stops = [0]
	walker.walk_speed = CUT_THROUGH_SPEED
	_equip(walker, index, index)
	_enlist(_crews[index], walker, _place, beat[0], beat[1])


## Um em cada tantos leva um caixote.
func _equip(walker: BeatWalker, index: int, lane: int) -> void:
	if (index * 2 + lane) % PORTER_STEP != 0:
		return

	walker.walk_animation = CARRY
	# Com os braços cheios não para no fim da rua: dá meia-volta.
	walker.pause_seconds = 0.0
	walker.ready.connect(_load_up.bind(walker, CRATES[index % CRATES.size()]))


static func _load_up(walker: BeatWalker, scene: PackedScene) -> void:
	var crate: Node3D = scene.instantiate()

	crate.name = "Crate"
	crate.position = CRATE_AT
	crate.scale = Vector3.ONE * CRATE_SIZE
	walker.model().add_child(crate)
