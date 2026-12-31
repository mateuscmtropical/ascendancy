class_name HavenCrowd
extends PlaceCrew
## Quem anda pelas duas avenidas de Glasshaven e quem para nas lojas delas. A cidade tem 700 m: só
## há gente nos trechos de avenida perto do jogador, e cada trecho tem a sua. Quantos, onde e em
## que passo: números do Claude.

const STRETCH: float = 56.0
## Pedaço de avenida menor que isto (entre a rua feita à mão e o portão) fica sem gente.
const LEAST_STRETCH: float = 25.0
const GATHER_DISTANCE: float = 75.0
const PART_DISTANCE: float = 95.0
## Metros para o lado do meio da rua: uma faixa por pessoa, por dentro dos postes e sem se cruzar.
const LANES: Array[float] = [2.9, -2.9, 1.5, -1.4]
const PACES: Array[float] = [1.2, 1.05, 1.35, 0.95]
## Uma loja em cada tantas tem freguês; uma em cada tantas dessas, dois conversando.
const SHOPPER_STEP: int = 2
const CHAT_STEP: int = 3
## Do balcão ao freguês, e metade da distância entre os dois que conversam.
const SHOPPER_AHEAD: float = 0.95
const CHAT_HALF: float = 0.6
const LOOKING: Array[StringName] = [&"ual2/Idle_FoldArms", &"ual1/Idle"]

var stretches: Array[WildsHavenStreets.Street] = []
var lanes: Array[float] = LANES
var gather_distance: float = GATHER_DISTANCE
var local_manner: StringName = &"market"
var part_distance: float = PART_DISTANCE

var _place: WildsPlace
var _plan: WildsHavenPlan


func _init(place: WildsPlace, who_looks: Node3D) -> void:
	name = "Crowd"
	# Os lugares dela são do mundo, não da rua feita à mão.
	top_level = true
	listener = who_looks
	ground = _floor_under
	_place = place

	# Spirewick tem a gente dela (SpireFolk), com outra planta.
	if not place.layout is WildsSpireLayout:
		_plan = WildsHavenPlan.of(place)
		stretches = cut(_plan.avenues)


func _ready() -> void:
	super()
	look_around()


## As ruas em trechos de uns STRETCH metros.
static func cut(streets: Array[WildsHavenStreets.Street]) -> Array[WildsHavenStreets.Street]:
	var pieces: Array[WildsHavenStreets.Street] = []

	for street in streets:
		var length: float = street.from.distance_to(street.to)
		var count: int = ceili(length / STRETCH) if length > LEAST_STRETCH else 0

		for index in count:
			pieces.append(
				WildsHavenStreets.Street.new(
					street.from.lerp(street.to, float(index) / count),
					street.from.lerp(street.to, (index + 1.0) / count),
					street.half,
					true
				)
			)

	return pieces


## Quantos grupos há: um por trecho.
func group_count() -> int:
	return stretches.size()


## Metros de quem olha ao grupo.
func away_from(index: int, here: Vector3) -> float:
	return WildsPlace.distance_to_rect(stretches[index].rect(), here.x, here.z)


## Vários trechos ficam acordados juntos: quem ainda não entrou só sai da fila com o trecho dele.
func look_around() -> void:
	var here: Vector3 = listener.global_position

	for index in group_count():
		var away: float = away_from(index, here)

		if _crews.has(index) and away > part_distance:
			_crews[index].queue_free()
			_crews.erase(index)
			_recruits = _recruits.filter(
				func(recruit: Callable) -> bool: return recruit.get_bound_arguments()[0] != index
			)
		elif not _crews.has(index) and away < gather_distance:
			_gather(index)

	set_process(not _recruits.is_empty())


## Os balcões das lojas de um trecho.
func counters_of(index: int) -> Array[Vector3]:
	var area: Rect2 = stretches[index].rect().grow(WildsHavenPlan.AVENUE_REACH * 0.5)
	var way: Vector2 = stretches[index].from.direction_to(stretches[index].to)
	var found: Array[Vector3] = []

	for counter in _plan.counters:
		var along: float = (Vector2(counter.x, counter.y) - stretches[index].from).dot(way)
		var is_within: bool = along >= 0.0 and along < _length_of(index)

		if is_within and area.has_point(Vector2(counter.x, counter.y)):
			found.append(counter)

	return found


## O chão da cidade: a ladeira dela mais o nivelado em volta de cada casa (WildsPads).
func _floor_under(x: float, z: float) -> float:
	return _place.floor_at(x, z) + _place.layout.relief(Vector2(x, z))


func _length_of(index: int) -> float:
	return stretches[index].from.distance_to(stretches[index].to)


func _gather(index: int) -> void:
	var counters: Array[Vector3] = counters_of(index)

	_open_crew(index)

	for lane in lanes.size():
		_recruits.append(_stroll.bind(index, lane))

	for shop in range(0, counters.size(), SHOPPER_STEP):
		if (shop / SHOPPER_STEP + index) % CHAT_STEP == 0:
			_recruits.append(_chat.bind(index, counters[shop], 1.0))
			_recruits.append(_chat.bind(index, counters[shop], -1.0))
		else:
			_recruits.append(_browse.bind(index, counters[shop]))


func _open_crew(index: int) -> void:
	var crew: Node3D = Node3D.new()

	crew.name = "Stretch%d" % index
	add_child(crew)
	_crews[index] = crew


## Vai e volta pela faixa dele, saindo de um ponto diferente em cada trecho.
func _stroll(index: int, lane: int) -> void:
	var way: Vector2 = stretches[index].from.direction_to(stretches[index].to)
	var side: Vector2 = way.orthogonal() * lanes[lane]
	var ends: Array[Vector2] = [
		stretches[index].from + way + side, stretches[index].to - way + side
	]
	var walker: BeatWalker = _new_walker(index)
	var start: Vector2 = ends[0].lerp(ends[1], fposmod(index * 0.37 + lane * 0.29, 1.0))

	if lane % 2 == 1:
		ends.reverse()

	walker.beat = PackedVector2Array([ends[1], ends[0]])
	walker.walk_speed = PACES[(lane + index) % PACES.size()]
	_equip(walker, index, lane)
	_enlist(_crews[index], walker, _place, start, ends[1])


## O que quem anda leva; na avenida, nada.
func _equip(_walker: BeatWalker, _index: int, _lane: int) -> void:
	pass


func _browse(index: int, counter: Vector3) -> void:
	var walker: BeatWalker = _new_walker(index)

	walker.idle_animation = LOOKING[_crews[index].get_child_count() % LOOKING.size()]
	_enlist(_crews[index], walker, _place, before(counter, 0.0), Vector2(counter.x, counter.y))


func _chat(index: int, counter: Vector3, side: float) -> void:
	var walker: BeatWalker = _new_walker(index)

	walker.idle_animation = WalkingNpc.CHAT_ANIMATION
	walker.talk_turn_seconds = GlasshavenFolk.TALK_TURN_SECONDS
	walker.talks_first = side > 0.0
	_enlist(
		_crews[index],
		walker,
		_place,
		before(counter, CHAT_HALF * side),
		before(counter, -CHAT_HALF * side)
	)


## O ponto da calçada na frente do balcão, `across` metros para o lado.
static func before(counter: Vector3, across: float) -> Vector2:
	var out: Vector2 = Vector2(sin(counter.z), cos(counter.z))

	return Vector2(counter.x, counter.y) + out * SHOPPER_AHEAD + out.orthogonal() * across


func _new_walker(index: int, script: GDScript = BeatWalker) -> BeatWalker:
	var walker: BeatWalker = BeatWalker.new_walker(script)
	var number: int = index * 3 + _crews[index].get_child_count()
	var dyes: Array[Color] = VillageFolk.DYES

	walker.body_scene = VillageFolk.BODIES[number % VillageFolk.BODIES.size()]
	walker.manner = local_manner
	walker.ready.connect(VillageFolk._dress.bind(walker, dyes[number % dyes.size()]))

	return walker
