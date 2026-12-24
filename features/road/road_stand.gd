class_name RoadStand
extends Node3D
## A loja do carroceiro salvo: por alguns turnos depois de salvo ele arma a carroça e a banca na
## parada da Old Barrow mais perto de onde foi atacado, e vende como o mascate (ShopCounter).
## Números do Claude, dono não escolheu.

const WAKE: float = 150.0
const SLEEP: float = 185.0
const LOOK_SECONDS: float = 0.7
## Metros da parada, ao longo da pista, e o chão plano que ele procura ali.
const ALONG: float = 34.0
const ROOM: float = 4.5
const COUNTER_AHEAD: float = 3.1
const KEEPER_BACK: float = 0.95
const TRODDEN: float = 5.2

var life: RoadLife

var _stands: Dictionary[int, Node3D] = {}
var _look_left: float = 0.0


func _init(road_life: RoadLife) -> void:
	name = "Stands"
	life = road_life


func _process(delta: float) -> void:
	_look_left -= delta

	if _look_left <= 0.0:
		_look_left = LOOK_SECONDS
		look_around(life.barrow.clock.call())


func look_around(clock: float) -> void:
	var open: Dictionary[int, int] = halts_open(clock)
	var here: Vector2 = Vector2(life.listener.global_position.x, life.listener.global_position.z)

	for halt: int in _stands.keys():
		if spot_of(halt).distance_to(here) > SLEEP:
			_stands[halt].queue_free()
			_stands.erase(halt)

	for halt in open:
		if not _stands.has(halt) and spot_of(halt).distance_to(here) < WAKE:
			_set_up(halt, open[halt])


## Parada -> trecho do carroceiro que está nela agora.
func halts_open(clock: float) -> Dictionary[int, int]:
	var open: Dictionary[int, int] = {}

	for id: String in life.calendar.outcomes:
		var stretch: int = int(id.get_slice(":", 0))
		var shift: int = int(id.get_slice(":", 1))
		var since: int = life.calendar.shift_of(stretch, clock) - shift

		if (
			life.calendar.outcomes[id] == RoadCalendar.SAVED
			and not life.is_awake(id)
			and since >= 0
			and since <= RoadCalendar.SHIFTS_KEPT
		):
			open[_nearest_halt(life.calendar.meeting(stretch, shift).spot)] = stretch

	return open


## Onde a banca fica (leste, sul) numa parada.
func spot_of(halt: int) -> Vector2:
	var road: BarrowRoad = life.barrow.road
	var travelled: float = road.halts[halt]["travelled"] + ALONG
	var out: Vector2 = road.heading_at(travelled).orthogonal()
	var best: Vector2 = road.point_at(travelled) + out * 14.0

	for away: float in [13.0, 16.0, 19.0]:
		for side: float in [1.0, -1.0]:
			var spot: Vector2 = road.point_at(travelled) + out * away * side

			if life.ground.is_good(spot, ROOM):
				return spot

	return best


## Fecha todas (o mundo restaurado esquece quem foi salvo).
func close_all() -> void:
	for halt: int in _stands:
		_stands[halt].queue_free()

	_stands.clear()


func stands() -> Array[Node3D]:
	return _stands.values()


func _nearest_halt(spot: Vector2) -> int:
	var road: BarrowRoad = life.barrow.road
	var nearest: int = 0
	var away: float = INF

	for halt in road.halts.size():
		var distance: float = road.point_at(road.halts[halt]["travelled"]).distance_to(spot)

		if distance < away:
			nearest = halt
			away = distance

	return nearest


func _set_up(halt: int, body: int) -> void:
	var road: BarrowRoad = life.barrow.road
	var spot: Vector2 = spot_of(halt)
	var travelled: float = road.halts[halt]["travelled"] + ALONG
	var front: Vector2 = spot.direction_to(road.point_at(travelled))
	var turn: Basis = Basis(Vector3.UP, atan2(front.x, front.y))
	var stand: Node3D = Node3D.new()
	var cart: Node3D = RoadAmbush.wagon(RoadAmbush.WHEELS.size())
	var counter: Node3D = RoadGoods.piece("wagon_shop")
	var keeper: RoadWalker = BeatWalker.new_walker(RoadWalker) as RoadWalker
	var screen: ShopScreen = get_tree().get_first_node_in_group(ShopScreen.GROUP) as ShopScreen
	var behind: Vector2 = spot + front * (COUNTER_AHEAD - KEEPER_BACK)

	stand.name = "Stand%d" % halt
	add_child(stand)
	stand.add_child(TroddenGround.new(life.ground.at(spot + front * 1.8), TRODDEN))
	# A carroça de lado para a pista, a banca na frente dela.
	cart.transform = Transform3D(turn * Basis(Vector3.UP, PI * 0.5), life.ground.at(spot))
	stand.add_child(cart)
	counter.transform = Transform3D(turn, life.ground.at(spot + front * COUNTER_AHEAD))
	counter.add_child(RoadGoods.solid(Vector3(2.4, 1.0, 0.8), Vector3(0.0, 0.5, 0.0)))
	stand.add_child(counter)
	keeper.body_scene = VillageFolk.BODIES[body % VillageFolk.BODIES.size()]
	keeper.hair_color = PlaceCrew.HAIR_COLORS[body % PlaceCrew.HAIR_COLORS.size()]
	keeper.ground = life.ground.height
	keeper.idle_animation = WalkingNpc.CHAT_ANIMATION
	keeper.position = life.ground.at(behind)
	keeper.rotation.y = atan2(front.x, front.y)
	stand.add_child(keeper)
	_stands[halt] = stand

	if screen != null:
		keeper.add_child(ShopCounter.new(ShopCatalog.Shop.PEDDLER, screen))
