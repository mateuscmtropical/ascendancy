class_name RoadGetaway
extends RoadMeeting
## A carroça roubada nas estradas do leste: o goblin carroceiro puxa, três goblins andam em volta.
## Visto o herói, o bando vem para cima e a carroça dispara; caída metade do bando, ela corre de
## verdade. Quebrar uma roda (WagonWheel) a para e derruba o carroceiro; quem luta primeiro com o
## bando tem de correr atrás dela, e se ela some de vista a carga está perdida. Vencidos todos, a
## carga é de quem a tomou de volta. Números do Claude, dono não escolheu.

enum State { ROLL, BOLT, STOPPED, GONE }

const ESCORT: Array[Creature.Species] = [
	Creature.Species.GOBLIN_RAGGED, Creature.Species.GOBLIN_RAGGED, Creature.Species.GOBLIN
]
## Onde cada um anda (direita e frente da carroça).
const ESCORT_SPOTS: Array[Vector2] = [Vector2(-2.4, 2.6), Vector2(2.4, 0.4), Vector2(-1.9, -2.6)]
const SEEN_AT: float = 22.0
const ROLL_PACE: float = 1.2
## O herói corre a 5,2 e dispara a 8,2: a primeira corrida qualquer um alcança, a segunda não.
const BOLT_PACE: float = 3.6
const DESPERATE_PACE: float = 5.9
const GAIN: float = 2.2
## Do eixo de trás ao carroceiro no varal, e ao eixo da frente.
const SHAFTS: float = 4.5
const FRONT_AXLE: float = 1.9
const KNOCK_EVERY: float = 1.95
const KNOCK_ENERGY: float = 9.0
const TILT: float = 0.17
const DROP: float = 0.14
const LOST_AFTER: float = 150.0
const LOST_AWAY: float = 55.0
const LOOK_AHEAD: float = 9.0
## A bandeira do Rei Goblin em cima da carroça: de longe se vê que não é de gente.
const BANNER_KIT: String = "res://art/dungeons/citadel_kit.glb"
const BANNER_AT: Vector3 = Vector3(-0.78, 0.9, 2.55)
const BANNER_SIZE: float = 0.5
const BUNDLES: Array[Vector3] = [Vector3(0.42, 1.3, 2.3), Vector3(-0.2, 1.3, 2.35)]
const LOAD_COINS: int = 70
const LOAD_ITEM: StringName = &"health_potion"
const LOAD_COUNT: int = 2
const PROMPT: String = "Take back the load"
const REACH: float = 3.0

var state: State = State.ROLL
var carter: CarterGoblin
var cart: Node3D
var wheels: Array[WagonWheel] = []
var load_switch: DungeonSwitch
## Para que lado da estrada ela vai: o que tem mais chão.
var way: float = 1.0

var _pace: float = 0.0
var _bolted_for: float = 0.0
var _until_knock: float = KNOCK_EVERY


func _build(outcome: StringName) -> void:
	way = 1.0 if met.travelled < met.line.length * 0.5 else -1.0

	if outcome == RoadCalendar.LOST:
		state = State.GONE

		return

	_build_cart()
	_place_cart()

	if outcome != &"":
		state = State.STOPPED
		_lean(wheels[0], 0.0)
		wheels[0].fly_off(self, ground)

		if outcome == RoadCalendar.BEATEN:
			_offer_load()

		return

	for index in ESCORT.size():
		_add_foe(ESCORT[index], _beside(ESCORT_SPOTS[index]), _forward())

	carter = CarterGoblin.new()
	_enlist(carter, _beside(Vector2(0.0, SHAFTS)), _forward())


func _physics_process(delta: float) -> void:
	if state == State.ROLL and _is_noticed():
		bolt()

	if state in [State.ROLL, State.BOLT]:
		_drive(delta)

	if state == State.ROLL:
		_keep_escort()

	if state == State.BOLT:
		_bolted_for += _pace * delta

		if _bolted_for > LOST_AFTER and _hero_away() > LOST_AWAY:
			_get_away()


## O bando vem para cima e a carroça dispara.
func bolt() -> void:
	if state != State.ROLL:
		return

	state = State.BOLT
	_set_on_hero()


func pace() -> float:
	return _pace


func _is_noticed() -> bool:
	return (
		(_hero_away() < SEEN_AT and not PlayerCombat.is_fallen(listener))
		or _foes.any(func(foe: Creature) -> bool: return foe.vitals.share(Vitals.Pool.HEALTH) < 1.0)
	)


func _build_cart() -> void:
	cart = RoadGoods.piece("wagon")
	cart.add_child(RoadGoods.solid(RoadAmbush.BOX, Vector3(0.0, 1.1, 0.95)))
	add_child(cart)
	_load_cart()

	for at in RoadAmbush.WHEELS:
		var wheel: WagonWheel = WagonWheel.new()

		wheel.position = at
		wheel.struck.connect(bolt)
		wheel.broke.connect(_on_wheel_broke)
		wheels.append(wheel)
		cart.add_child(wheel)


func _load_cart() -> void:
	var banner: MeshInstance3D = MeshInstance3D.new()

	banner.mesh = DungeonKit.of(BANNER_KIT).mesh_of("war_banner")
	banner.position = BANNER_AT
	banner.rotation.y = PI * 0.5
	banner.scale = Vector3.ONE * BANNER_SIZE
	cart.add_child(banner)

	for at in BUNDLES:
		cart.add_child(RoadGoods.piece("bundle", Transform3D(Basis(Vector3.UP, at.x * 4.0), at)))


## A pressa: devagar até ver o herói, depois conforme o bando aguenta.
func _wanted_pace() -> float:
	if state == State.ROLL:
		return ROLL_PACE

	return BOLT_PACE if _foes.size() > 2 else DESPERATE_PACE


func _drive(delta: float) -> void:
	var step: float

	if _is_road_over():
		_pace = 0.0
		carter.pace = 0.0

		if state == State.BOLT:
			_stop()

		return

	_pace = move_toward(_pace, _wanted_pace(), GAIN * delta)
	step = _pace * delta
	met.travelled += step * way
	met.spot = met.line.point_at(met.travelled)
	_place_cart()

	for wheel in wheels:
		wheel.roll(step)

	carter.pace = _pace
	carter.global_position = ground.at(_beside(Vector2(0.0, SHAFTS)))
	carter.rotation.y = atan2(_forward().x, _forward().y)
	_until_knock -= step

	if _until_knock <= 0.0:
		_until_knock = KNOCK_EVERY
		Destruction.play_knock(
			Destruction.Substance.WOOD, cart.global_position, KNOCK_ENERGY * (1.0 + _pace), self
		)


## A estrada acaba, entra na água ou chega à casa de alguém: goblin não passa dali.
func _is_road_over() -> bool:
	var ahead: float = met.travelled + LOOK_AHEAD * way
	var spot: Vector2 = met.line.point_at(ahead)

	return (
		ahead <= 0.0
		or ahead >= met.line.length
		or ground.is_water.call(spot.x, spot.y)
		or ground.is_near_place(spot)
	)


func _place_cart() -> void:
	var back: Vector3 = ground.at(met.line.point_at(met.travelled))
	var front: Vector3 = ground.at(met.line.point_at(met.travelled + FRONT_AXLE * way))

	cart.position = back
	cart.basis = Basis.looking_at(front - back, Vector3.UP, true)


## Quem anda em volta segue o passo dela, e a casa de cada um vai junto.
func _keep_escort() -> void:
	for index in _foes.size():
		if _foes[index] != carter:
			_foes[index].home = ground.at(_beside(ESCORT_SPOTS[index]))
			_foes[index]._wander_target = _foes[index].home


func _on_wheel_broke(wheel: WagonWheel) -> void:
	_lean(wheel, 0.3)
	wheel.fly_off(self, ground)
	FallDust.burst(self, cart.global_position, 2.0)

	if state in [State.ROLL, State.BOLT]:
		_stop()


## A carroça senta no eixo que ficou sem roda.
func _lean(wheel: WagonWheel, seconds: float) -> void:
	var turned: Basis = cart.basis * Basis(Vector3.BACK, -TILT * signf(wheel.position.x))
	var fallen: Tween

	if seconds <= 0.0:
		cart.basis = turned
		cart.position.y -= DROP

		return

	fallen = create_tween().set_parallel().set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	fallen.tween_property(cart, "basis", turned, seconds)
	fallen.tween_property(cart, "position:y", cart.position.y - DROP, seconds)


func _stop() -> void:
	state = State.STOPPED
	_pace = 0.0
	_set_on_hero()

	if carter != null and not carter.vitals.is_dead():
		carter.let_go(listener)


func _get_away() -> void:
	state = State.GONE
	_foes.erase(carter)
	carter.queue_free()
	cart.queue_free()
	_decide(RoadCalendar.LOST)


func _on_foe_died(foe: Creature) -> void:
	if foe == carter and state in [State.ROLL, State.BOLT]:
		_stop()

	super(foe)


func _on_all_down() -> void:
	if state != State.STOPPED:
		return

	_decide(RoadCalendar.BEATEN)
	_offer_load()


func _offer_load() -> void:
	load_switch = DungeonSwitch.make(PROMPT, REACH, 1.6)
	load_switch.position = ground.at(_beside(Vector2(0.0, 0.9)))
	load_switch.used.connect(_take_load)
	add_child(load_switch)


func _take_load() -> void:
	var bag: Inventory = listener.get_node_or_null(^"Inventory") as Inventory

	if bag != null:
		bag.add_coins(LOAD_COINS)
		bag.pick_up(LOAD_ITEM, LOAD_COUNT)

	_decide(RoadCalendar.TAKEN)


func _forward() -> Vector2:
	return _heading() * way


## x para a direita da carroça, y para a frente do eixo de trás.
func _beside(at: Vector2) -> Vector2:
	return met.spot - _forward().orthogonal() * at.x + _forward() * at.y
