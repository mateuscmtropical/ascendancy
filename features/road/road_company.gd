class_name RoadCompany
extends Node3D
## Um grupo de viajantes (RoadParty diz quem são e o que levam). De dia seguem a estrada
## (RoadWalk) pela direita; ao escurecer saem para um pedaço plano ao lado, armam o abrigo e sentam
## em troncos à volta do fogo, os bichos presos ali perto e a carroça na beira da pista. A patrulha
## e o mensageiro seguem a noite toda. Quando a Old Barrow passa, param e acenam. Quem os para,
## para conversar (RoadTalk) ou comprar do mascate, atrasa a viagem deles: o grupo tem relógio
## próprio enquanto está à vista. Números do Claude, dono não escolheu nenhum.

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
const RIDE: StringName = &"combat/Ride_Gallop"
## A bolsa das cartas, menor que a trouxa.
const COURIER_BAG: float = 0.55
## A lanterna de quem anda de noite.
const LAMP_AT: Vector3 = Vector3(0.0, 0.7, -0.3)
const LAMP_REACH: float = 9.0
const LAMP_ENERGY: float = 2.2
const LAMP_LIGHT: Color = Color(1.0, 0.72, 0.4)
## O herói a esta distância do mascate com a loja aberta segura o grupo.
const SHOPPING: float = 8.0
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
var wagon: RoadWagon
var talk: RoadTalk

var _people: Array[RoadWalker] = []
var _packs: Array[Node3D] = []
var _beasts: Array[RoadBeast] = []
var _lamp: OmniLight3D
var _screen: ShopScreen
## Segundos que o grupo perdeu com quem ficou na frente dele ou o parou para falar.
var _late: float = 0.0
## O meio do acampamento (leste, sul, metros da estrada); INF antes de escolher.
var _camp_at: Vector3 = Vector3.INF


func _init(group_walk: RoadWalk) -> void:
	walk = group_walk
	name = "Company%d" % walk.number


func kind() -> RoadParty.Kind:
	return walk.kind


func settle(clock: float) -> void:
	while not settle_one(clock):
		pass


## Põe no lugar mais um do grupo (um corpo inteiro custa quase um quadro); verdade quando já estão
## todos e o grupo pode seguir.
func settle_one(clock: float) -> bool:
	if _people.size() < RoadParty.RANKS[kind()].size():
		_people.append(_new_person(_people.size(), clock))

		return false

	_settle_goods(clock)

	return true


## Bichos, carroça e carga, com toda a gente já ali.
func _settle_goods(clock: float) -> void:
	for beast in RoadParty.beasts_of(kind()):
		_add_beast(beast, clock)

	if kind() == RoadParty.Kind.CARTERS:
		wagon = RoadWagon.new(walk.number)
		wagon.ground = ground
		wagon.put(
			_rank_spot(Vector2.ZERO, clock),
			walk.line.heading_at(walk.travelled_at(clock, day_seconds)) * _way(clock)
		)
		add_child(wagon)

	_load_up.call_deferred()
	_open_up.call_deferred()

	# Quem é encontrado de noite já está sentado.
	if not walk.is_out(clock, day_seconds):
		_pitch_camp(clock)

		for index in _people.size():
			_people[index].position = ground.at(seat_of(index)[0])

	follow(clock, 0.0)


## Põe todos no caminho do lugar que o relógio diz, menos o que eles perderam parados.
func follow(clock: float, delta: float) -> void:
	var own_clock: float

	if is_held():
		_late += delta
	elif wagon != null:
		_late -= delta * (wagon.haste() - 1.0)

	own_clock = clock - _late

	if walk.is_out(own_clock, day_seconds):
		_strike_camp()
		_walk_on(own_clock, delta)
	else:
		_rest(own_clock, delta)

	if _lamp != null:
		_lamp.visible = not RoadWalk.is_walking(clock, day_seconds)


## Parado por alguém: conversa, compra, ou o herói no meio do caminho da carroça e dos bichos.
func is_held() -> bool:
	if talk != null and talk.is_talking():
		return true

	if _screen != null and _screen.visible and _is_hero_within(_people[0], SHOPPING):
		return true

	if wagon != null and wagon.is_held(listener):
		return true

	return _beasts.any(func(beast: RoadBeast) -> bool: return beast.is_held(listener))


func beasts() -> Array[RoadBeast]:
	return _beasts


func people() -> Array[RoadWalker]:
	return _people


func where(clock: float) -> Vector2:
	return walk.line.point_at(walk.travelled_at(clock, day_seconds))


func _walk_on(clock: float, delta: float) -> void:
	var barrow: Vector2 = barrow_at.call() if barrow_at.is_valid() else Vector2.INF
	var is_marvelling: bool = barrow.distance_to(where(clock)) < MARVEL

	if not is_marvelling:
		_lead_beasts(clock, delta)

	for index in _people.size():
		var person: RoadWalker = _people[index]
		var here: Vector2 = Vector2(person.global_position.x, person.global_position.z)

		if index == 0 and wagon != null:
			person.ride(wagon.driver_seat(), SEAT)
		elif kind() == RoadParty.Kind.COURIER:
			person.ride(_beasts[0].saddle(), RIDE)
		elif is_marvelling:
			person.go(here, barrow, WAVE if index == 0 else person.idle_animation, 1.0, delta)
		elif talk != null and talk.is_talking():
			person.go(here, _hero_at(), talk.pose_of(person), walk.speed, delta)
		else:
			person.go(
				_rank_spot(RoadParty.RANKS[kind()][index], clock),
				here,
				person.idle_animation,
				walk.speed,
				delta
			)


func _lead_beasts(clock: float, delta: float) -> void:
	var ranks: Array = RoadParty.BEAST_RANKS.get(kind(), [])

	if wagon != null:
		wagon.go(_rank_spot(Vector2.ZERO, clock), walk.speed, delta)

	for index in _beasts.size():
		_beasts[index].go(_rank_spot(ranks[index], clock), where(clock), walk.speed, delta)


func _rank_spot(rank: Vector2, clock: float) -> Vector2:
	var way: float = _way(clock)
	var lane: float = walk.line.half * LANE_SHARE

	if walk.line.half >= WildsTrails.BARROW_HALF:
		lane = BARROW_ASIDE
	elif kind() == RoadParty.Kind.COURIER:
		# No meio da pista: passa por todos.
		lane = 0.0

	return walk.line.beside(
		walk.travelled_at(clock, day_seconds) - way * rank.y, way * (lane + rank.x)
	)


func _way(clock: float) -> float:
	return walk.way_at(clock, day_seconds)


func _hero_at() -> Vector2:
	return Vector2(listener.global_position.x, listener.global_position.z)


func _is_hero_within(person: Node3D, reach: float) -> bool:
	return person.global_position.distance_to(listener.global_position) < reach


func _rest(clock: float, delta: float) -> void:
	if camp == null:
		_pitch_camp(clock)

	for index in _people.size():
		var seat: Array = seat_of(index)

		_people[index].go(seat[0], seat[1], seat[2], walk.speed, delta)

	for index in _beasts.size():
		_beasts[index].go(
			_from_camp(2.5 + index * 1.5, 3.2), _from_camp(0.0, 0.0), walk.speed, delta
		)

	if wagon != null:
		wagon.go(_rank_spot(Vector2.ZERO, clock), walk.speed, delta)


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
	_set_down(
		"backpack" if kind() == RoadParty.Kind.PEDDLERS else "bundle", _from_camp(1.75, 2.5), PI
	)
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
	var person: RoadWalker = RoadParty.new_person(walk, index)

	person.ground = ground.height
	person.gives_way_to = listener
	person.position = ground.at(_rank_spot(RoadParty.RANKS[kind()][index], clock))
	add_child(person)

	return person


func _add_beast(beast: RoadBeast, clock: float) -> void:
	var rank: Vector2 = RoadParty.BEAST_RANKS[kind()][_beasts.size()]
	var heading: Vector2 = walk.line.heading_at(walk.travelled_at(clock, day_seconds)) * _way(clock)

	beast.ground = ground.height
	beast.position = ground.at(_rank_spot(rank, clock))
	beast.rotation.y = atan2(heading.x, heading.y)
	add_child(beast)
	_beasts.append(beast)


## Mochila, trouxa, cajado, lanterna: depois do primeiro quadro, com o corpo já de pé.
func _load_up() -> void:
	var leader: RoadWalker = _people[0]

	match kind():
		RoadParty.Kind.PEDDLERS:
			_put_on_back(leader, "backpack")
		RoadParty.Kind.PILGRIMS:
			for person in _people:
				_put_on_back(person, "bundle")
				_packs.append(_staff_of(person))
		RoadParty.Kind.PAIR:
			for person in _people:
				_put_on_back(person, "bundle")
		RoadParty.Kind.CARTERS:
			_put_on_back(_people[1], "bundle")
		RoadParty.Kind.DROVERS:
			for person in _people:
				_packs.append(_staff_of(person))
		RoadParty.Kind.PATROL:
			_light(leader.carry("lantern_pole", RoadWalker.HAND_BONE, Vector3.BACK * 0.03, PI))
		RoadParty.Kind.COURIER:
			_put_on_back(leader, "bundle", COURIER_BAG)
			_light(leader)

	_show_packs(camp == null)


func _put_on_back(person: RoadWalker, piece: String, size: float = 1.0) -> void:
	_packs.append(person.carry(piece, RoadWalker.BACK_BONE, RoadWalker.PACK_AT, PI, size))


func _staff_of(person: RoadWalker) -> Node3D:
	return person.carry("staff", RoadWalker.HAND_BONE, Vector3(0.0, -0.06, 0.03), 0.0)


func _light(holder: Node3D) -> void:
	_lamp = OmniLight3D.new()
	_lamp.light_color = LAMP_LIGHT
	_lamp.light_energy = LAMP_ENERGY
	_lamp.omni_range = LAMP_REACH
	_lamp.position = LAMP_AT
	holder.add_child(_lamp)


## O mascate vende; os outros têm o que contar; o mensageiro não para para ninguém.
func _open_up() -> void:
	_screen = get_tree().get_first_node_in_group(ShopScreen.GROUP) as ShopScreen

	if kind() == RoadParty.Kind.COURIER:
		return

	if kind() == RoadParty.Kind.PEDDLERS:
		if _screen != null:
			_people[0].add_child(ShopCounter.new(ShopCatalog.Shop.PEDDLER, _screen))

		return

	talk = RoadTalk.new(kind(), walk.number)
	talk.barrow_at = barrow_at
	# O carreteiro que vai a pé é quem conversa.
	_people[1 if wagon != null else 0].add_child(talk)
