class_name GorgeRocks
extends Node3D
## As rochas dos Arcos Longos: contrafortes encostados nos paredões da garganta e nas paredes do
## corte da serra, e pedras soltas na margem do rio. São as peças do acampamento dos fora da lei.
## Lugares sorteados com semente fixa; nada fica debaixo dos arcos nem da ponte da estrada.

enum Kind { LONG, SHORT, TOWER, SLAB }

## A pedra do acampamento é laranja; aqui ela puxa para a cor da rocha do chão.
const STONE: Material = preload("res://art/materials/gorge_rock.tres")
const DIR: String = "res://art/outlaw_camp/"
const FILES: Dictionary[Kind, String] = {
	Kind.LONG: "rock_wall_long.gltf",
	Kind.SHORT: "rock_wall_short.gltf",
	Kind.TOWER: "rock_tower.gltf",
	Kind.SLAB: "rock_slab.gltf",
}
## Altura de cada peça e meia largura no chão, em escala 1.
const TALL: Dictionary[Kind, float] = {
	Kind.LONG: 11.7, Kind.SHORT: 10.0, Kind.TOWER: 9.4, Kind.SLAB: 1.9
}
const WIDE: Dictionary[Kind, float] = {
	Kind.LONG: 10.4, Kind.SHORT: 7.1, Kind.TOWER: 4.6, Kind.SLAB: 4.4
}
const SEEN: float = 520.0
const SEEN_FADE: float = 40.0
const SEED: int = 9113
## A garganta: de quanto em quanto no x, quanto do paredão fica liso e o recuo do pé.
const GORGE: Vector2 = Vector2(3786.0, 4330.0)
const GORGE_STEP: float = 14.0
const BARE: float = 0.14
const LEAN: Vector2 = Vector2(4.6, 7.4)
const SCALES: Vector2 = Vector2(0.95, 1.75)
const SUNK: float = 0.9
## Folga (além da meia largura da peça) até o eixo dos arcos e até o eixo da ponte.
const PIER_GAP: float = 1.5
const BRIDGE_GAP: float = 7.0
## O corte: de quanto em quanto no z, e só onde a parede passa desta altura.
const CUT_STEP: float = 11.0
const CUT_WALL: float = 3.2
const CUT_SCALES: Vector2 = Vector2(0.4, 1.1)
const CUT_SUNK: float = 1.8
const BOULDER_STEP: float = 17.0
const BOULDER_SCALES: Vector2 = Vector2(0.3, 0.75)


class Rock:
	var kind: Kind
	var where: Transform3D

	func _init(new_kind: Kind, new_where: Transform3D) -> void:
		kind = new_kind
		where = new_where


func _init(ground: Callable) -> void:
	name = "GorgeRocks"
	stand(rocks_on(ground), self)


## Põe estas rochas dentro de parent, com a pedra e a distância de visão delas.
static func stand(rocks: Array[Rock], parent: Node3D) -> void:
	for rock in rocks:
		var piece: Node3D = (load(DIR + FILES[rock.kind]) as PackedScene).instantiate()

		piece.transform = rock.where
		parent.add_child(piece)

		for mesh: GeometryInstance3D in piece.find_children("*", "GeometryInstance3D", true, false):
			mesh.material_override = STONE
			mesh.visibility_range_end = SEEN
			mesh.visibility_range_end_margin = SEEN_FADE
			mesh.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF


## Todas as rochas, sempre as mesmas. ground: a altura do chão em (x, z).
static func rocks_on(ground: Callable) -> Array[Rock]:
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	var rocks: Array[Rock] = []

	random.seed = SEED

	for side: float in [-1.0, 1.0]:
		_line_the_gorge(rocks, side, ground, random)
		_strew_the_bank(rocks, side, ground, random)
		_line_the_cut(rocks, side, ground, random)

	return rocks


static func _line_the_gorge(
	rocks: Array[Rock], side: float, ground: Callable, random: RandomNumberGenerator
) -> void:
	var x: float = GORGE.x

	while x < GORGE.y:
		var way: Vector2 = _flow_at(x)
		var out: Vector2 = Vector2(-way.y, way.x) * side
		var river: Vector3 = ArchesGround.river_at(x, ArchesGround.middle_at(x))
		var foot: float = river.z + ArchesGround.BANK
		var spot: Vector2 = (
			Vector2(x, ArchesGround.middle_at(x))
			+ out * (foot + random.randf_range(LEAN.x, LEAN.y))
		)
		var rim: Vector2 = Vector2(x, ArchesGround.middle_at(x)) + out * (foot + 19.0)
		var kind: Kind = [Kind.LONG, Kind.SHORT, Kind.LONG, Kind.TOWER][random.randi() % 4]
		var low: float = ArchesGround.river_at(x, spot.y).y + ArchesGround.BANK_RISE - SUNK
		var rise: float = ground.call(rim.x, rim.y) - low + random.randf_range(-4.5, 1.2)
		var size: float = clampf(rise / TALL[kind], SCALES.x, SCALES.y)
		var turn: float = -way.angle() + (PI if random.randf() < 0.5 else 0.0)
		var is_bare: bool = random.randf() < BARE

		x += GORGE_STEP * random.randf_range(0.8, 1.25)

		if not is_bare:
			_add(rocks, kind, Vector3(spot.x, low, spot.y), turn + random.randfn(0.0, 0.16), size)


static func _strew_the_bank(
	rocks: Array[Rock], side: float, ground: Callable, random: RandomNumberGenerator
) -> void:
	var x: float = GORGE.x - 60.0

	while x < GORGE.y:
		var way: Vector2 = _flow_at(x)
		var half: float = ArchesGround.river_at(x, ArchesGround.middle_at(x)).z
		var spot: Vector2 = (
			Vector2(x, ArchesGround.middle_at(x))
			+ Vector2(-way.y, way.x) * side * half * random.randf_range(0.75, 1.35)
		)
		var size: float = random.randf_range(BOULDER_SCALES.x, BOULDER_SCALES.y)
		var low: float = ground.call(spot.x, spot.y) - 0.35 * size

		_add(rocks, Kind.SLAB, Vector3(spot.x, low, spot.y), random.randf() * TAU, size)
		x += BOULDER_STEP * random.randf_range(0.5, 1.6)


static func _line_the_cut(
	rocks: Array[Rock], side: float, ground: Callable, random: RandomNumberGenerator
) -> void:
	var z: float = ArchesGround.CUT[0].x + 6.0

	while z < ArchesGround.CUT[-1].x - 6.0:
		var middle: Vector2 = ArchesGround.cut_at(z)
		var turn: float = atan2(-4.0, ArchesGround.cut_at(z + 4.0).x - middle.x)
		var rim: float = middle.x + side * (middle.y + ArchesGround.CUT_WALL + 1.0)
		var rise: float = ground.call(rim, z) - ArchesGround.CUT_FLOOR
		var kind: Kind = Kind.SHORT if random.randf() < 0.7 else Kind.TOWER
		var size: float = clampf(
			(rise + random.randf_range(1.2, 2.8)) / (TALL[kind] - CUT_SUNK),
			CUT_SCALES.x,
			CUT_SCALES.y
		)
		var x: float = middle.x + side * (middle.y + 0.6 + 3.4 * size)

		if rise > CUT_WALL:
			# A base afina: enterrada na encosta, senão a rocha parece pairar.
			var inner: float = x - side * 2.4 * size
			var low: float = minf(ground.call(inner, z), ArchesGround.CUT_FLOOR) - CUT_SUNK * size

			_add(rocks, kind, Vector3(x, low, z), turn + random.randfn(0.0, 0.12), size)

		z += CUT_STEP * random.randf_range(0.7, 1.3)


## Põe a rocha, se ela não tapa os arcos nem a ponte. No corte a linha passa entre as paredes.
static func _add(rocks: Array[Rock], kind: Kind, at: Vector3, turn: float, size: float) -> void:
	var wide: float = WIDE[kind] * size
	var is_by_river: bool = at.y < ArchesGround.CUT_FLOOR - 8.0
	var start: Vector2 = Vector2(ArchesGround.BRIDGE[0].x, ArchesGround.BRIDGE[0].z)
	var end: Vector2 = Vector2(ArchesGround.BRIDGE[1].x, ArchesGround.BRIDGE[1].z)
	var spot: Vector2 = Vector2(at.x, at.z)
	var to_bridge: float = spot.distance_to(
		Geometry2D.get_closest_point_to_segment(spot, start, end)
	)

	if is_by_river and LongArches.is_under(at.x, at.z, wide + PIER_GAP):
		return

	if is_by_river and to_bridge < wide + BRIDGE_GAP:
		return

	rocks.append(
		Rock.new(kind, Transform3D(Basis(Vector3.UP, turn).scaled(Vector3.ONE * size), at))
	)


## Para onde o rio corre ali (no plano).
static func _flow_at(x: float) -> Vector2:
	return (
		Vector2(8.0, ArchesGround.middle_at(x + 4.0) - ArchesGround.middle_at(x - 4.0)).normalized()
	)
