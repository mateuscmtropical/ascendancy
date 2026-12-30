class_name RoadToll
extends RoadMeeting
## O pedágio dos bandidos: cancela na pista, a mesa com o cofre e três deles de braços cruzados.
## Pagar levanta a cancela e ninguém briga; bater, ou passar pela linha sem pagar, é briga, e quem
## vence leva o cofre. Dá também para dar a volta por longe. Números do Claude, dono não escolheu.

const PRICE: int = 15
const STRONGBOX_COINS: int = 60
const PROMPT: String = "Pay %d coins"
const POOR: String = "You need %d coins"
const REACH: float = 2.6
const BANDITS: Array[Vector2] = [Vector2(5.2, 1.0), Vector2(-4.9, 0.6), Vector2(5.6, -2.4)]
const DESK_AT: Vector2 = Vector2(4.9, 2.6)
const PIVOT: Vector3 = Vector3(-3.6, 1.02, 0.0)
const ARM_LENGTH: float = 7.2
const POST_BOX: Vector3 = Vector3(0.5, 2.0, 0.5)
const DESK_BOX: Vector3 = Vector3(1.8, 1.0, 0.9)
const TRODDEN: float = 4.6
const RISE_ANGLE: float = 1.25
const RISE_SECONDS: float = 1.8
## Quem passa a linha a menos disto do meio da pista sem pagar arruma briga.
const LINE_REACH: float = 13.0

var desk: DungeonSwitch
var is_open: bool = false

var _arm: Node3D
var _side: float = 0.0
var _strongbox: DungeonSwitch


func _build(outcome: StringName) -> void:
	var gate: Node3D = Node3D.new()
	var table: Node3D

	gate.position = ground.at(met.spot)
	gate.rotation.y = atan2(_heading().x, _heading().y)
	add_child(gate)
	gate.add_child(RoadGoods.piece("toll_posts"))
	_arm = RoadGoods.piece("toll_arm", Transform3D(Basis.IDENTITY, PIVOT))
	_arm.add_child(
		RoadGoods.solid(Vector3(ARM_LENGTH, 0.5, 0.2), Vector3(ARM_LENGTH * 0.5, 0.0, 0.0))
	)
	gate.add_child(_arm)

	for side: float in [-1.0, 1.0]:
		gate.add_child(RoadGoods.solid(POST_BOX, Vector3(PIVOT.x * side, 1.0, 0.0)))

	table = _set_down("toll_desk", _around(DESK_AT), _heading().orthogonal())
	table.add_child(RoadGoods.solid(DESK_BOX, Vector3(0.0, 0.5, 0.0)))
	add_child(TroddenGround.new(ground.at(_around(DESK_AT + Vector2(0.8, -1.6))), TRODDEN))
	is_open = outcome != &""

	if is_open:
		_arm.rotation.z = RISE_ANGLE

	if outcome == RoadCalendar.BEATEN:
		return

	for spot in BANDITS:
		_add_foe(Creature.Species.BANDIT, _around(spot), _heading())

	if is_open:
		return

	desk = DungeonSwitch.make(PROMPT % PRICE, REACH, 1.5)
	desk.position = table.position
	desk.used.connect(_pay)
	add_child(desk)


## x para a direita de quem segue a estrada, y para a frente.
func _around(at: Vector2) -> Vector2:
	return met.spot - _heading().orthogonal() * at.x + _heading() * at.y


func _physics_process(_delta: float) -> void:
	var away: Vector2 = Vector2(listener.global_position.x, listener.global_position.z) - met.spot
	var side: float = signf(away.dot(_heading()))
	var is_crossing: bool = _side != 0.0 and side != 0.0 and side != _side
	var is_struck: bool = _foes.any(
		func(foe: Creature) -> bool: return foe.vitals.share(Vitals.Pool.HEALTH) < 1.0
	)

	_side = side

	if is_struck or (not is_open and is_crossing and away.length() < LINE_REACH):
		start_fight()


func start_fight() -> void:
	if desk != null:
		desk.queue_free()
		desk = null

	_set_on_hero()


func _pay() -> void:
	var bag: Inventory = listener.get_node_or_null(^"Inventory") as Inventory

	if bag == null or bag.coins < PRICE:
		desk.reset()
		desk.say(POOR % PRICE)

		return

	bag.add_coins(-PRICE)
	_raise_bar()
	_decide(RoadCalendar.PAID)


func _raise_bar() -> void:
	is_open = true
	create_tween().tween_property(_arm, "rotation:z", RISE_ANGLE, RISE_SECONDS).set_trans(
		Tween.TRANS_BACK
	)


## Vencidos: a cancela sobe e o cofre da mesa é de quem ficou de pé.
func _on_all_down() -> void:
	_raise_bar()
	_decide(RoadCalendar.BEATEN)
	_strongbox = DungeonSwitch.make("Take the strongbox", REACH, 1.5)
	_strongbox.position = ground.at(_around(DESK_AT))
	_strongbox.used.connect(
		func() -> void:
			var bag: Inventory = listener.get_node_or_null(^"Inventory") as Inventory

			if bag != null:
				bag.add_coins(STRONGBOX_COINS)
	)
	add_child(_strongbox)
