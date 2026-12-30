class_name AnchorRocks
extends RefCounted
## As rochas nos paredões da ravina de Anchorfoot: contrafortes em fileiras, uma em cada degrau do
## terreno, e pedras caídas no pé. São as peças da garganta dos Arcos Longos (GorgeRocks), nos eixos
## do lugar (AnchorGround). Lugares sorteados com semente fixa: números do Claude.

const SEED: int = 5209
const FROM: float = 14.0
const TO: float = 212.0
const STEP: float = 9.5
## Um corte do terreno para fora da estrada: do primeiro ao último metro e o passo da busca.
const INNER: float = 10.0
const OUTER: float = 104.0
const PACE: float = 1.5
## O paredão: quantos metros ele sobe em RISE_OVER metros, quantas fileiras e o vão entre elas.
const RISE: float = 4.2
const RISE_OVER: float = 4.0
const ROWS: int = 4
const ROW_GAP: float = 8.0
const BARE: float = 0.2
const CLEAR: float = 4.5
const SUNK: float = 1.6
const SCALES: Vector2 = Vector2(0.75, 1.7)
const FALLEN: float = 0.45
const FALLEN_SCALES: Vector2 = Vector2(0.3, 0.8)
const KINDS: Array[GorgeRocks.Kind] = [
	GorgeRocks.Kind.LONG, GorgeRocks.Kind.SHORT, GorgeRocks.Kind.TOWER, GorgeRocks.Kind.SHORT
]


## ground: a altura do chão em (x, z) do mundo.
static func rocks_on(ground: Callable) -> Array[GorgeRocks.Rock]:
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	var rocks: Array[GorgeRocks.Rock] = []

	random.seed = SEED

	for side: float in [-1.0, 1.0]:
		var front: float = FROM

		while front < TO:
			_line_up(rocks, Vector2(side, front), ground, random)
			front += STEP * random.randf_range(0.75, 1.2)

	return rocks


## Uma coluna de rochas, da estrada para fora. from: o lado (-1 ou 1) e o z.
static func _line_up(
	rocks: Array[GorgeRocks.Rock], from: Vector2, ground: Callable, random: RandomNumberGenerator
) -> void:
	var out: float = INNER
	var rows: int = 0

	while out < OUTER and rows < ROWS:
		var spot: Vector2 = Vector2(AnchorGround.road_at(from.y).x + from.x * out, from.y)
		var low: float = _height(ground, spot)
		var next: float = _height(ground, spot + Vector2(from.x * RISE_OVER, 0.0))

		out += PACE

		if next - low < RISE or not _is_free(spot):
			continue

		if random.randf() > BARE:
			_lean(rocks, spot, low, from.x, ground, random)

		if rows == 0 and random.randf() < FALLEN:
			_drop(rocks, spot - Vector2(from.x * 3.0, 0.0), ground, random)

		rows += 1
		out += ROW_GAP * random.randf_range(0.8, 1.3)


static func _lean(
	rocks: Array[GorgeRocks.Rock],
	spot: Vector2,
	low: float,
	side: float,
	ground: Callable,
	random: RandomNumberGenerator
) -> void:
	var kind: GorgeRocks.Kind = KINDS[random.randi() % KINDS.size()]
	var foot: Vector2 = spot + Vector2(side * random.randf_range(2.2, 3.6), 0.0)
	var crest: float = _height(ground, foot + Vector2(side * 5.0, 0.0))
	var size: float = clampf(
		(crest - low + random.randf_range(-1.0, 3.0)) / GorgeRocks.TALL[kind], SCALES.x, SCALES.y
	)
	var turn: float = -PI * 0.5 + (PI if random.randf() < 0.5 else 0.0) + random.randfn(0.0, 0.2)

	_add(rocks, kind, Vector3(foot.x, low - SUNK, foot.y), turn, size)


static func _drop(
	rocks: Array[GorgeRocks.Rock], spot: Vector2, ground: Callable, random: RandomNumberGenerator
) -> void:
	var size: float = random.randf_range(FALLEN_SCALES.x, FALLEN_SCALES.y)

	if _is_free(spot):
		_add(
			rocks,
			GorgeRocks.Kind.SLAB,
			Vector3(spot.x, _height(ground, spot) - 0.35 * size, spot.y),
			random.randf() * TAU,
			size
		)


## Longe das casas, da praça e da estrada.
static func _is_free(spot: Vector2) -> bool:
	if absf(spot.x - AnchorGround.road_at(spot.y).x) < INNER:
		return false

	return AnchorGround.PADS.all(
		func(pad: Array) -> bool: return WildsPlace.distance_to_rect(pad[0], spot.x, spot.y) > CLEAR
	)


static func _height(ground: Callable, spot: Vector2) -> float:
	var there: Vector2 = AnchorGround.to_world(spot)

	return ground.call(there.x, there.y) - AnchorGround.LEVEL


static func _add(
	rocks: Array[GorgeRocks.Rock], kind: GorgeRocks.Kind, at: Vector3, turn: float, size: float
) -> void:
	rocks.append(
		GorgeRocks.Rock.new(
			kind, Transform3D(Basis(Vector3.UP, turn).scaled(Vector3.ONE * size), at)
		)
	)
