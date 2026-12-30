class_name FortPostern
extends Node3D
## A entrada dos fundos do forte dos bandidos (docs/review/andar1_completo.md, §6.8): um pedaço seco
## dos Arcos Longos (LongArches, linha "fort") nasce na encosta ao sul, atravessa a vala por cima e
## rasga em cima da paliçada. Quem sobe por ele cai no passadiço sem passar pelo portão. Alguém já
## usa o caminho: um lampião e uma cama enrolada na boca, e o que ele guardou na ponta. A água que
## o canal levava está presa no tanque da boca (FortWater). Lugares do Claude.

const CHEST_KIT: String = "res://art/dungeons/castle_kit.glb"
const LOOT: Dictionary[StringName, int] = {&"chain_iron": 2, &"health_potion": 2}
const COINS: int = 160
## Metros do primeiro pilar: para o lado e para trás, na encosta.
const LANTERN_AT: Vector2 = Vector2(3.0, 2.4)
const BED_AT: Vector2 = Vector2(-4.7, 3.0)
const PACK_AT: Vector2 = Vector2(-5.4, 1.6)
const LAMP_LIFT: float = 2.1
const LAMP_COLOR: Color = Color(1.0, 0.72, 0.4)
const LAMP_ENERGY: float = 2.4
const LAMP_RANGE: float = 11.0
## Na ponta rasgada, encostado na mureta: antes dela o canal é estreito demais para os dois.
const CHEST_BAY: float = 9.42
const CHEST_ASIDE: float = 0.66

var line: LongArches.Line = LongArches.line_of("fort")
var chest: DungeonChest
var water: FortWater

var _ground: Callable


func _init(ground: Callable, day_night: DayNightCycle) -> void:
	var lamp: OmniLight3D

	name = "FortPostern"
	_ground = ground
	_set_down("lantern_pole", LANTERN_AT, 0.4)
	_set_down("bedroll", BED_AT, 1.2)
	_set_down("backpack", PACK_AT, -0.5)
	lamp = BuiltPiece.lamp(
		_spot(LANTERN_AT) + Vector3.UP * LAMP_LIFT, LAMP_COLOR, LAMP_ENERGY, LAMP_RANGE
	)

	var lamps: Array[OmniLight3D] = [lamp]

	add_child(LampRow.new(lamps, day_night))
	chest = DungeonChest.make(DungeonKit.of(CHEST_KIT))
	chest.loot = LOOT
	chest.coins = COINS
	chest.position = line.piers[0] + Vector3(CHEST_ASIDE, 0.0, -LongArches.BAY * CHEST_BAY)
	chest.rotation.y = -PI * 0.5
	add_child(chest)
	water = FortWater.new(line, ground)
	add_child(water)


func _spot(at: Vector2) -> Vector3:
	var flat: Vector2 = Vector2(line.piers[0].x + at.x, line.piers[0].z + at.y)

	return Vector3(flat.x, float(_ground.call(flat.x, flat.y)), flat.y)


func _set_down(goods: String, at: Vector2, turn: float) -> void:
	add_child(RoadGoods.piece(goods, Transform3D(Basis(Vector3.UP, turn), _spot(at))))
