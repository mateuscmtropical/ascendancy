class_name RoadAmbush
extends RoadMeeting
## A carroça emboscada: tombada de lado, uma roda fora, a carga pelo chão, goblins revirando tudo e
## o carroceiro escondido atrás. Quem derruba os goblins é agradecido e acha a loja dele na próxima
## parada (RoadStand). Ignorada, no turno seguinte só resta a carroça queimada (RoadLife).
## Números do Claude, dono não escolheu.

const RAIDERS: Array[Creature.Species] = [
	Creature.Species.GOBLIN_RAGGED, Creature.Species.GOBLIN_RAGGED, Creature.Species.GOBLIN
]
## Metros do meio da carroça a cada goblin (leste e sul da carroça).
const RAID_SPOTS: Array[Vector2] = [Vector2(-2.6, 0.6), Vector2(2.4, 2.4), Vector2(0.6, -3.6)]
## Perto assim eles largam a carga e vêm.
const SEEN_AT: float = 17.0
const THANKS_COINS: int = 25
const THANKS: StringName = &"health_potion"
const HIDE_AT: Vector2 = Vector2(2.1, -1.6)
const TILT: float = 0.2
const HIDE: StringName = &"ual1/Crouch_Idle"
const RELIEVED: StringName = &"ual1/Idle_Talking"
## A carroça: roda a roda, no eixo (road_goods.py); a primeira caiu.
const WHEELS: Array[Vector3] = [
	Vector3(0.95, 0.62, 0.0),
	Vector3(-0.95, 0.62, 0.0),
	Vector3(0.95, 0.62, 1.9),
	Vector3(-0.95, 0.62, 1.9)
]
const FALLEN_WHEEL: Vector2 = Vector2(2.3, 0.3)
const TRODDEN: float = 5.4
const BOX: Vector3 = Vector3(1.8, 2.2, 3.6)

var carter: RoadWalker

var _is_safe: bool = false


## A carroça com as rodas, virada para +z; with_wheels: quantas no lugar, da última para a primeira.
static func wagon(with_wheels: int) -> Node3D:
	var cart: Node3D = RoadGoods.piece("wagon")

	for index in range(WHEELS.size() - with_wheels, WHEELS.size()):
		cart.add_child(RoadGoods.piece("wheel", Transform3D(Basis.IDENTITY, WHEELS[index])))

	cart.add_child(RoadGoods.solid(BOX, Vector3(0.0, 1.1, 0.95)))

	return cart


func _build(outcome: StringName) -> void:
	var toward: Vector2 = _heading()
	var cart: Node3D = wagon(WHEELS.size() - 1)
	var fallen: Node3D = RoadGoods.piece("wheel")

	_is_safe = outcome == RoadCalendar.SAVED
	cart.position = ground.at(met.spot) - Vector3.UP * 0.12
	cart.rotation = Vector3(0.0, atan2(toward.x, toward.y), -TILT)
	add_child(cart)
	add_child(TroddenGround.new(ground.at(met.spot), TRODDEN))
	fallen.position = ground.at(_around(FALLEN_WHEEL)) + Vector3.UP * 0.09
	fallen.rotation = Vector3(0.0, 0.7, PI * 0.5 - 0.08)
	add_child(fallen)
	_set_down("wagon_spill", _around(Vector2(-1.9, -1.3)), toward.orthogonal())

	if _is_safe:
		return

	for index in RAIDERS.size():
		_add_foe(RAIDERS[index], _around(RAID_SPOTS[index]), met.spot - _around(RAID_SPOTS[index]))

	carter = _new_person(met.stretch, _around(HIDE_AT), toward, HIDE)


func _physics_process(_delta: float) -> void:
	if not _is_safe and _hero_away() < SEEN_AT and not PlayerCombat.is_fallen(listener):
		_set_on_hero()


## Um ponto à volta da carroça: x para o lado dela, y para a frente.
func _around(at: Vector2) -> Vector2:
	return met.spot + _heading().orthogonal() * -at.x + _heading() * at.y


func _on_all_down() -> void:
	var bag: Inventory = listener.get_node_or_null(^"Inventory") as Inventory

	_is_safe = true
	carter.idle_animation = RELIEVED
	carter.model().play_animation(RELIEVED)

	if bag != null:
		bag.add_coins(THANKS_COINS)
		bag.pick_up(THANKS, 1)

	_decide(RoadCalendar.SAVED)


func _process(delta: float) -> void:
	# O carroceiro salvo sai de trás da carroça e fala com quem o salvou.
	if _is_safe and carter != null:
		var hero: Vector2 = Vector2(listener.global_position.x, listener.global_position.z)

		carter.go(_around(Vector2(2.9, 1.6)), hero, RELIEVED, 1.4, delta)
