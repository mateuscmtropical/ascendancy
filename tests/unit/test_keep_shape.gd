extends GutTest
## O tamanho e a entrada da masmorra fechada (HallsPlan). O dono: "acho alguns espaços muito
## pequenos e apertados, não é prazeroso lugar assim" e "a dungeon deveria ter apenas 1 entrada".
## No castelo aberto metade dos cômodos com armadura tinha oito metros de largura, e os menores,
## quatro.

## Onde se luta: de parede a parede, e do piso à chave da abóbada.
const HALL_WIDE: float = 24.0
const HALL_HIGH: float = 16.0
## Onde só se passa, e as portas.
const PASSAGE_WIDE: float = 8.0
const PASSAGE_HIGH: float = 7.0
const DOOR_WIDE: float = 4.0
## Do meio do vão para fora: além da parede, onde tem de haver outro cômodo.
const THROUGH: float = 2.0
const WAY_IN: Vector2 = Vector2(0.0, 16.0)


func test_every_armour_is_fought_in_a_wide_hall() -> void:
	for guard in HallsDressing.GUARDS:
		var title: String = guard[0]

		assert_gte(_narrowest(title), HALL_WIDE, title)
		assert_gte(HallsPlan.ceiling_of(title), HALL_HIGH, title)

	assert_gte(_narrowest("Throne hall"), HALL_WIDE)


func test_no_passage_is_tight() -> void:
	for title in HallsPlan.ROOMS:
		assert_gte(_narrowest(title), PASSAGE_WIDE, title)
		assert_gte(HallsPlan.ceiling_of(title), PASSAGE_HIGH, title)

	assert_gte(HallsPlan.DOOR_HALF * 2.0, DOOR_WIDE)


## De todas as portas de todos os cômodos, só uma dá para fora.
func test_there_is_only_one_way_in() -> void:
	var ways_in: Array = HallsPlan.ROOMS.keys().reduce(
		func(found: Array, title: String) -> Array: return found + _doors_outside(title), []
	)

	assert_eq(ways_in, [WAY_IN])


static func _narrowest(title: String) -> float:
	var room: Dictionary = HallsPlan.ROOMS[title]
	var size: Vector2 = (room["area"] as Rect2).size

	return size.y if HallsPlan.runs_along_x(room) else size.x


## Os meios dos vãos deste cômodo que não dão para outro.
static func _doors_outside(title: String) -> Array:
	var middle: Vector2 = (HallsPlan.ROOMS[title]["area"] as Rect2).get_center()
	var spots: Array = []

	if not HallsPlan.ROOMS[title].has("walls"):
		spots = HallsPlan.doors_of(title).map(
			func(door: Array) -> Vector2: return (door[0] as Vector2).lerp(door[1], 0.5)
		)

	return spots.filter(
		func(spot: Vector2) -> bool:
			var out: Vector2 = spot + _way_out(spot, middle, title) * THROUGH

			return HallsPlan.room_at(Vector3(out.x, 0.0, out.y)) in ["", title]
	)


## Da porta para fora: o lado da parede em que ela está.
static func _way_out(spot: Vector2, middle: Vector2, title: String) -> Vector2:
	var half: Vector2 = (HallsPlan.ROOMS[title]["area"] as Rect2).size * 0.5
	var away: Vector2 = spot - middle
	var is_on_side: bool = absf(away.x) / half.x > absf(away.y) / half.y

	return Vector2(signf(away.x), 0.0) if is_on_side else Vector2(0.0, signf(away.y))
