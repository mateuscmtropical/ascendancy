class_name KeepRoofs
extends RefCounted
## O telhado de duas águas das casas da masmorra (KeepRooms): um por retângulo da casa em que
## ninguém pisa em cima, com a cumeeira ao longo do lado maior: meia água por quadrado de
## comprimento, esticada até a meia largura. Devolve só as peças ([nome, Transform3D]).

const TILE: float = KeepPlan.TILE
const LEVEL: float = KeepPlan.LEVEL


static func over(plan: KeepPlan, room: Dictionary) -> Array:
	var bare: Array = room["at"].filter(_is_open_above.bind(plan, room["level"] + 1))

	return bare.map(_roof_rect.bind(room["level"])).reduce(
		func(all: Array, one: Array) -> Array: return all + one, []
	)


static func _is_open_above(rect: Rect2i, plan: KeepPlan, level: int) -> bool:
	return KeepPlan.squares_of(rect).all(
		func(at: Vector2i) -> bool:
			return plan.room_at(Vector3i(at.x, level, at.y)) == KeepPlan.NOBODY
	)


static func _roof_rect(rect: Rect2i, level: int) -> Array:
	var is_long: bool = rect.size.y >= rect.size.x
	var wide: float = minf(rect.size.x, rect.size.y) * 0.5
	var length: int = maxi(rect.size.x, rect.size.y)
	var middle: Vector2 = (Vector2(rect.position) + Vector2(rect.size) * 0.5) * TILE
	var ridge: Transform3D = Transform3D(
		Basis(Vector3.UP, 0.0 if is_long else PI * 0.5),
		Vector3(middle.x, (level + 1) * LEVEL, middle.y)
	)
	var pieces: Array = []
	var slope: Basis = Basis.from_scale(Vector3(wide, wide, 1.0))

	for index in length * 2:
		@warning_ignore("integer_division")
		var along: float = (index / 2 - (length - 1) * 0.5) * TILE
		var side: Basis = Basis(Vector3.UP, PI * (index % 2))

		pieces.append(
			[
				"keep_gable",
				ridge * Transform3D(side * slope, Vector3(0, 0, along) + side.x * wide * TILE * 0.5)
			]
		)

	for index in 4:
		@warning_ignore("integer_division")
		var end: Vector3 = Vector3(0, 0, (index / 2 - 0.5) * length * TILE)
		var side: Basis = Basis(Vector3.UP, PI * (index % 2))

		pieces.append(
			["keep_gable_end", ridge * Transform3D(side * slope, end + side.x * wide * TILE * 0.5)]
		)

	return pieces
