class_name StuckCarter
extends Node3D
## O carreteiro parado fora da porta de Eastwater, com a carroça carregada e sem dinheiro para os
## pedágios: pede a missão QuestCatalog.Quest.TOLL. Lugares em metros para fora da porta e de lado:
## números do Claude, o dono não escolheu.

const WAGON_AT: Vector2 = Vector2(74.0, 7.0)
const STANDS_AT: Vector2 = Vector2(75.5, 4.3)
## O que ele descarregou para esperar sentado: peça de art/road, para fora, de lado, giro.
const GOODS: Array[Array] = [
	["log_seat", 77.6, 5.6, 0.4],
	["bundle", 71.4, 5.0, 1.2],
	["backpack", 78.3, 7.4, -0.6],
]
const TURNIPS: String = "res://art/props/Crate_Wooden.gltf"
const CRATES: Array[Vector3] = [Vector3(70.6, 6.4, 0.3), Vector3(70.4, 7.6, -0.2)]
const WAGON_BOX: Vector3 = Vector3(2.0, 1.7, 3.6)
const BODY: PackedScene = preload("res://art/characters/villager_male.gltf")

var person: BeatWalker

var _layout: WildsPlaceLayout
var _ground: Callable


func _init(place: WildsPlace, ground: Callable, listener: Node3D) -> void:
	var out: Vector2

	name = "StuckCarter"
	_layout = WildsVillagePlan.of(place)
	_ground = ground
	out = _layout.way(1.0, 0.0)

	# Virada para a estrada: era para já ter saído.
	var wagon: Node3D = RoadGoods.piece("wagon", _at(WAGON_AT, atan2(out.x, out.y)))

	wagon.add_child(RoadGoods.solid(WAGON_BOX, Vector3.UP * WAGON_BOX.y * 0.5))
	add_child(wagon)

	for goods in GOODS:
		add_child(RoadGoods.piece(goods[0], _at(Vector2(goods[1], goods[2]), goods[3])))

	for place_of in CRATES:
		var crate: Node3D = (load(TURNIPS) as PackedScene).instantiate()

		crate.transform = _at(Vector2(place_of.x, place_of.y), place_of.z)
		add_child(crate)

	person = WestfoldFolk.new_farmer(BODY, 4)
	person.name = "Carter"
	person.manner = &"carter"
	person.idle_animation = &"ual2/Idle_FoldArms"
	person.gives_way_to = listener
	person.transform = _at(STANDS_AT, atan2(out.x, out.y) - 0.5)
	add_child(person)


## Onde (metros para fora do meio da vila pela porta, e de lado), no chão do mundo.
func _at(place: Vector2, turn: float) -> Transform3D:
	var flat: Vector2 = _layout.at(place.x, place.y)

	return Transform3D(
		Basis(Vector3.UP, turn), Vector3(flat.x, float(_ground.call(flat.x, flat.y)), flat.y)
	)
