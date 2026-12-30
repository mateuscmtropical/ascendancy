class_name FarmPastures
extends RefCounted
## Os pastos das roças (FarmBelts): a cerca em volta de cada um e onde ficam as vacas. À parte
## porque RoadsidePlan puxa o herói e as magias: em FarmBelts, que o terreno usa, isso fechava uma
## volta em que a cena da explosão do dragão carregava vazia.

const COWS: Array[Vector2] = [Vector2(0.3, 0.35), Vector2(0.62, 0.3), Vector2(0.5, 0.68)]
const FENCE_IN: float = 1.6


## Os lados da cerca de cada pasto, para quem os monta (Roadsides). from: o primeiro número.
static func fences(from: int) -> Array[RoadsidePlan.Run]:
	var found: Array[RoadsidePlan.Run] = []

	for belt in FarmBelts.belts():
		for cell in belt.cells:
			if belt.cells[cell] != FarmBelts.Crop.PASTURE:
				continue

			for side in 4:
				found.append(_fence(belt, cell, side, from + found.size()))

	return found


## Os pastos: [talhão, meio, onde ficam as vacas].
static func pastures() -> Array[Array]:
	var found: Array[Array] = []

	for belt in FarmBelts.belts():
		for cell in belt.cells:
			if belt.cells[cell] == FarmBelts.Crop.PASTURE:
				found.append(
					[
						belt,
						belt.in_cell(cell, Vector2.ONE * 0.5),
						COWS.map(func(share: Vector2) -> Vector2: return belt.in_cell(cell, share)),
					]
				)

	return found


static func _fence(
	belt: FarmBelts.Belt, cell: Vector2i, side: int, number: int
) -> RoadsidePlan.Run:
	var run: RoadsidePlan.Run = RoadsidePlan.Run.new()
	var low: Vector2 = Vector2(cell) * belt.plot + Vector2.ONE * FENCE_IN
	var high: Vector2 = Vector2(cell + Vector2i.ONE) * belt.plot - Vector2.ONE * FENCE_IN
	var corners: Array[Vector2] = [low, Vector2(high.x, low.y), high, Vector2(low.x, high.y), low]
	var spans: int = roundi(corners[side].distance_to(corners[side + 1]) / RoadsidePlan.SPAN)

	run.kind = belt.fence
	run.number = number

	for index in spans + 1:
		run.feet.append(belt.from_grid(corners[side].lerp(corners[side + 1], float(index) / spans)))

	@warning_ignore("integer_division")
	run.middle = run.feet[spans / 2]
	run.reach = maxf(run.middle.distance_to(run.feet[0]), run.middle.distance_to(run.feet[-1]))

	return run
