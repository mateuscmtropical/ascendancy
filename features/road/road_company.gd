class_name RoadCompany
extends Node3D
## Um grupo de viajantes de pé: mascates com a mula, romeiros de cajado ou um par com trouxas. De
## dia seguem a estrada (RoadWalk) pela direita; ao escurecer saem para um pedaço plano ao lado,
## armam o abrigo e sentam em troncos à volta do fogo, a mula fica presa. Quando a
## Old Barrow passa, param e acenam. Números do Claude, dono não escolheu nenhum.

enum Kind { PEDDLERS, PILGRIMS, PAIR }

const PEOPLE: Dictionary[Kind, int] = {Kind.PEDDLERS: 2, Kind.PILGRIMS: 3, Kind.PAIR: 2}
## Lugar de cada um na estrada: metros para o lado e para trás de quem vai à frente.
const RANKS: Array[Vector2] = [Vector2(0.0, 0.0), Vector2(1.1, 1.0), Vector2(-0.2, 2.4)]
const MULE_RANK: Vector2 = Vector2(0.3, 3.4)
const MULE_PEDDLER_RANK: Vector2 = Vector2(-0.8, 1.6)
## Na pista da Old Barrow andam por fora das patas dela.
const BARROW_ASIDE: float = 8.4
const LANE_SHARE: float = 0.45
const CAMP_RADIUS: float = 3.4
const TRODDEN: float = 4.4
const FIRE_OUT: float = 1.75
const LOG_COUNT: int = 3
## Do chão à altura dos ombros de quem usa a mochila (a origem da peça).
const PACK_HIGH: float = 0.62
const SEAT: StringName = &"ual1/Sitting_Idle"
const SEAT_AND_TALK: StringName = &"ual1/Sitting_Talking"
const WAVE: StringName = &"ual2/Idle_Rail_Call"
## A Old Barrow a esta distância faz o grupo parar para ver.
const MARVEL: float = 60.0
const GOODS_PATH: String = "res://art/road/%s.gltf"
const SOLIDS: Dictionary[String, Vector3] = {
	"log_seat": Vector3(1.7, 0.45, 0.42),
	"lean_to": Vector3(2.0, 1.2, 0.8),
}

var walk: RoadWalk
var ground: RoadGround
var day_seconds: float
var listener: Node3D
## Onde a Old Barrow está agora, ou nulo.
var barrow_at: Callable = Callable()

var camp: Node3D

var _people: Array[RoadWalker] = []
var _packs: Array[Node3D] = []
var _mule: RoadMule
## O meio do acampamento (leste, sul, metros da estrada); INF antes de escolher.
var _camp_at: Vector3 = Vector3.INF


func _init(group_walk: RoadWalk) -> void:
	walk = group_walk
	name = "Company%d" % walk.number


func kind() -> Kind:
	return walk.number % Kind.size() as Kind


func settle(clock: float) -> void:
	for index in PEOPLE[kind()]:
		_people.append(_new_person(index, clock))

	if kind() == Kind.PEDDLERS:
		_mule = RoadMule.new()
		_mule.ground = ground.height
		_mule.position = ground.at(_rank_spot(MULE_RANK, clock))
		add_child(_mule)

	_load_up.call_deferred()

	# Quem é encontrado de noite já está sentado.
	if not RoadWalk.is_walking(clock, day_seconds):
		_pitch_camp(clock)

		for index in _people.size():
			_people[index].position = ground.at(seat_of(index)[0])

	follow(clock, 0.0)


## Põe todos no caminho do lugar que o relógio diz.
func follow(clock: float, delta: float) -> void:
	if RoadWalk.is_walking(clock, day_seconds):
		_strike_camp()
		_walk_on(clock, delta)
	else:
		_rest(clock, delta)


func people() -> Array[RoadWalker]:
	return _people


func where(clock: float) -> Vector2:
	return walk.line.point_at(walk.travelled_at(clock, day_seconds))


func _walk_on(clock: float, delta: float) -> void:
	var barrow: Vector2 = barrow_at.call() if barrow_at.is_valid() else Vector2.INF
	var is_marvelling: bool = barrow.distance_to(where(clock)) < MARVEL

	for index in _people.size():
		var person: RoadWalker = _people[index]
		var here: Vector2 = Vector2(person.global_position.x, person.global_position.z)

		if is_marvelling:
			person.go(here, barrow, WAVE if index == 0 else person.idle_animation, 1.0, delta)
		else:
			person.go(
				_rank_spot(_rank_of(index), clock), here, person.idle_animation, walk.speed, delta
			)

	if _mule != null and not is_marvelling:
		_mule.go(_rank_spot(MULE_RANK, clock), where(clock), walk.speed, delta)


func _rank_of(index: int) -> Vector2:
	return MULE_PEDDLER_RANK if kind() == Kind.PEDDLERS and index == 1 else RANKS[index]


func _rank_spot(rank: Vector2, clock: float) -> Vector2:
	var way: float = walk.way_at(clock, day_seconds)
	var is_barrow: bool = walk.line.half >= WildsTrails.BARROW_HALF
	var lane: float = BARROW_ASIDE if is_barrow else walk.line.half * LANE_SHARE

	return walk.line.beside(
		walk.travelled_at(clock, day_seconds) - way * rank.y, way * (lane + rank.x)
	)


func _rest(clock: float, delta: float) -> void:
	if camp == null:
		_pitch_camp(clock)

	for index in _people.size():
		var seat: Array = seat_of(index)

		_people[index].go(seat[0], seat[1], seat[2], walk.speed, delta)

	if _mule != null:
		_mule.go(_from_camp(2.5, 3.2), _from_camp(0.0, 0.0), walk.speed, delta)


## O lugar de cada um no acampamento: [ponto, para onde olha, pose].
func seat_of(index: int) -> Array:
	var fire: Vector2 = Vector2(_camp_at.x, _camp_at.y)
	var out: Vector2 = Vector2.from_angle(_log_angle(index))
	var pose: StringName = SEAT_AND_TALK if index == 0 else SEAT

	# O tronco fica fora; quem senta tem o corpo à frente do assento.
	return [fire + out * (FIRE_OUT - TavernSeats.SITTER_FORWARD), fire, pose]


func _log_angle(index: int) -> float:
	return _camp_turn() + PI * 0.5 + (index - 1) * TAU / (LOG_COUNT + 1.0)


## O abrigo fica do lado de fora, com a boca virada para o fogo e para a estrada.
func _camp_turn() -> float:
	return (walk.line.point_at(_camp_at.z) - Vector2(_camp_at.x, _camp_at.y)).angle() - PI * 0.5


func _from_camp(aside: float, out: float) -> Vector2:
	var away: Vector2 = -Vector2.from_angle(_camp_turn() + PI * 0.5)

	return Vector2(_camp_at.x, _camp_at.y) + away * out + away.orthogonal() * aside


func _pitch_camp(clock: float) -> void:
	var travelled: float = walk.travelled_at(clock, day_seconds)

	_camp_at = ground.beside_road(walk.line, travelled, CAMP_RADIUS)

	if _camp_at == Vector3.INF:
		var edge: Vector2 = walk.line.beside(travelled, walk.line.half + CAMP_RADIUS)

		_camp_at = Vector3(edge.x, edge.y, travelled)

	_camp_at = _off_the_trees(_camp_at)
	camp = Node3D.new()
	camp.name = "Camp"
	add_child(camp)
	camp.add_child(TroddenGround.new(ground.at(_from_camp(0.0, 0.7)), TRODDEN))
	_set_down("cook_fire", _from_camp(0.0, 0.0), 0.0)

	for index in LOG_COUNT:
		var out: Vector2 = Vector2.from_angle(_log_angle(index))

		_set_down("log_seat", _from_camp(0.0, 0.0) + out * FIRE_OUT, atan2(-out.x, -out.y))

	_set_down("lean_to", _from_camp(0.0, 3.3), _facing(_from_camp(0.0, 3.3)))
	_set_down("backpack" if kind() == Kind.PEDDLERS else "bundle", _from_camp(1.75, 2.5), PI)
	camp.get_child(-1).position.y += PACK_HIGH
	_show_packs(false)
	_set_down("bedroll", _from_camp(-2.3, 2.2), _facing(_from_camp(-2.3, 2.2)) + 0.5)

	var fire: WildsCampFire = WildsCampFire.new()

	fire.position = ground.at(_from_camp(0.0, 0.0))
	camp.add_child(fire)


func _off_the_trees(at: Vector3) -> Vector3:
	var spot: Vector2 = ground.clear_spot(Vector2(at.x, at.y), CAMP_RADIUS)

	return Vector3(spot.x, spot.y, at.z)


func _facing(spot: Vector2) -> float:
	return atan2(_camp_at.x - spot.x, _camp_at.y - spot.y)


func _set_down(piece: String, spot: Vector2, yaw: float) -> void:
	var goods: Node3D = (load(GOODS_PATH % piece) as PackedScene).instantiate()

	goods.position = ground.at(spot)
	goods.rotation.y = yaw
	camp.add_child(goods)

	if SOLIDS.has(piece):
		goods.add_child(RoadGoods.solid(SOLIDS[piece], Vector3.UP * SOLIDS[piece].y * 0.5))


func _strike_camp() -> void:
	if camp != null:
		camp.queue_free()
		camp = null
		_camp_at = Vector3.INF
		_show_packs(true)


## De noite a carga sai das costas e fica no chão, ao lado do abrigo.
func _show_packs(are_on: bool) -> void:
	for pack in _packs:
		pack.visible = are_on


func _new_person(index: int, clock: float) -> RoadWalker:
	var person: RoadWalker = BeatWalker.new_walker(RoadWalker) as RoadWalker
	var number: int = walk.number * 2 + index
	var bodies: Array[PackedScene] = VillageFolk.BODIES
	var spot: Vector2 = _rank_spot(_rank_of(index), clock)

	person.name = "Traveller%d" % index
	person.body_scene = bodies[number % bodies.size()]
	person.hair_color = PlaceCrew.HAIR_COLORS[number % PlaceCrew.HAIR_COLORS.size()]
	person.animation_offset_seconds = number * 0.7
	person.ground = ground.height
	person.gives_way_to = listener
	person.position = ground.at(spot)
	person.ready.connect(
		VillageFolk._dress.bind(person, VillageFolk.DYES[number % VillageFolk.DYES.size()])
	)
	add_child(person)

	return person


## Mochila, trouxa, cajado: depois do primeiro quadro, com o corpo já de pé.
func _load_up() -> void:
	for index in _people.size():
		var person: RoadWalker = _people[index]

		if kind() == Kind.PEDDLERS:
			if index == 0:
				_packs.append(
					person.carry("backpack", RoadWalker.BACK_BONE, RoadWalker.PACK_AT, PI)
				)
		else:
			_packs.append(person.carry("bundle", RoadWalker.BACK_BONE, RoadWalker.PACK_AT, PI))

		if kind() == Kind.PILGRIMS:
			_packs.append(
				person.carry("staff", RoadWalker.HAND_BONE, Vector3(0.0, -0.06, 0.03), 0.0)
			)

	_show_packs(camp == null)
