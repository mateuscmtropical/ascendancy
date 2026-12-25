class_name WildsHavenMass
extends RefCounted
## A massa de longe das casas dos quarteirões de Glasshaven, que também faz a sombra delas: térreo
## de pedra, andares que avançam, vigas, janelas, telhado e chaminé em pouco mais de cem triângulos,
## tirados da planta da casa (WildsHavenParts.HOMES, WildsSpireParts.HOMES). A frente fica em
## z = 0, virada para +Z.

const STONE: Color = Color("bfae90")
const TIMBER: Color = Color("8a6c53")
const GLASS: Color = Color("4b5f76")
const BAND: float = 0.24
const WINDOW: Vector2 = Vector2(0.95, 1.15)
const WINDOW_SILL: float = 0.88
const WINDOW_STEP: float = 1.9
## Quanto a janela e a viga saem da parede.
const PROUD: float = 0.05
const JUTTING: float = 0.06
const EAVE: float = 0.5
const GABLE_EDGE: float = 0.45
const STACK: Vector2 = Vector2(0.85, 0.7)
const HIP_REACH: float = 0.9
## A torrinha do canto (WildsSpireParts): metade do lado e a ponta dela acima do beiral.
const TURRET: float = 1.4
const TURRET_CAP: float = 5.0

var _points: PackedVector3Array = PackedVector3Array()
var _normals: PackedVector3Array = PackedVector3Array()
var _colors: PackedColorArray = PackedColorArray()


static func mesh_of(part: int) -> ArrayMesh:
	var mass: WildsHavenMass = WildsHavenMass.new()
	var painted: WildsPaintedMesh = WildsPaintedMesh.new()
	var arrays: Array = []

	mass._build(_plan_of(part))
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = mass._points
	arrays[Mesh.ARRAY_NORMAL] = mass._normals
	arrays[Mesh.ARRAY_COLOR] = mass._colors
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array(range(mass._points.size()))
	painted.add_surface(arrays, Transform3D.IDENTITY, Color.WHITE)

	return painted.commit(true)


## A planta com as cores já escolhidas: as de Glasshaven vêm das paletas dela.
static func _plan_of(part: int) -> Dictionary:
	if WildsSpireParts.HOMES.has(part):
		return WildsSpireParts.mass_of(part)

	var home: Dictionary = WildsHavenParts.HOMES[part].duplicate()

	home["color"] = WildsHavenParts.PLASTER[home["plaster"]]
	home["tile_color"] = WildsHavenParts.TILES[home["tiles"]]
	home["stone_color"] = STONE
	home["band_color"] = TIMBER

	return home


func _build(home: Dictionary) -> void:
	var half: float = home["wide"] * 0.5
	var plaster: Color = home["color"]
	var level: float = home["stone"]
	var front: float = 0.0
	var box: Rect2 = Rect2(-half, -home["deep"], home["wide"], home["deep"])

	_add_walls(box, 0.0, level, home["stone_color"])

	for tall: float in home["storeys"]:
		front += home["out"]
		box = Rect2(
			-half - JUTTING,
			-home["deep"] - JUTTING,
			home["wide"] + JUTTING * 2.0,
			home["deep"] + JUTTING + front
		)
		_add_walls(box, level, level + tall, plaster)
		_add_walls(box.grow(PROUD), level, level + BAND, home["band_color"])

		if tall > WINDOW.y + WINDOW_SILL:
			_add_windows(box, level + WINDOW_SILL)

		level += tall

	_add_roof(home, box, level, plaster)
	_add_chimney(home["chimney"], level)

	if home.get("turret", 0) != 0:
		_add_turret(home, half * home["turret"], level)


## A torrinha redonda do canto, de longe um caixote com chapéu de quatro águas.
func _add_turret(home: Dictionary, corner: float, eave: float) -> void:
	var middle: Vector2 = Vector2(corner - signf(corner) * 0.3, -0.35)
	var box: Rect2 = Rect2(middle - Vector2.ONE * TURRET, Vector2.ONE * TURRET * 2.0)
	var cap: Rect2 = box.grow(0.35)
	var tip: Vector3 = Vector3(middle.x, eave + TURRET_CAP, middle.y)
	var corners: Array[Vector2] = [
		Vector2(cap.position.x, cap.end.y),
		cap.end,
		Vector2(cap.end.x, cap.position.y),
		cap.position,
	]

	_add_walls(box, home["stone"], eave + 0.7, home["color"])

	for index in corners.size():
		var from: Vector2 = corners[index]
		var to: Vector2 = corners[(index + 1) % corners.size()]

		_add_triangle(
			Vector3(from.x, eave + 0.6, from.y),
			Vector3(to.x, eave + 0.6, to.y),
			tip,
			home["tile_color"]
		)


## As quatro paredes de uma caixa sem tampa; box no plano (x, z).
func _add_walls(box: Rect2, low: float, high: float, color: Color) -> void:
	var corners: Array[Vector2] = [
		Vector2(box.position.x, box.end.y),
		box.end,
		Vector2(box.end.x, box.position.y),
		box.position,
	]

	for index in corners.size():
		_add_wall(corners[index], corners[(index + 1) % corners.size()], low, high, color)


## Parede de `from` a `to`, vista de fora da esquerda para a direita.
func _add_wall(from: Vector2, to: Vector2, low: float, high: float, color: Color) -> void:
	_add_quad(
		[
			Vector3(from.x, low, from.y),
			Vector3(to.x, low, to.y),
			Vector3(to.x, high, to.y),
			Vector3(from.x, high, from.y),
		],
		color
	)


func _add_windows(box: Rect2, sill: float) -> void:
	var sides: Array[Array] = [
		[Vector2(box.position.x, box.end.y), box.end],
		[box.end, Vector2(box.end.x, box.position.y)],
		[Vector2(box.end.x, box.position.y), box.position],
		[box.position, Vector2(box.position.x, box.end.y)],
	]

	for side in sides:
		var along: Vector2 = side[0].direction_to(side[1])
		var length: float = side[0].distance_to(side[1])
		var out: Vector2 = Vector2(-along.y, along.x) * PROUD
		var count: int = maxi(roundi(length / WINDOW_STEP) - 1, 1)

		for index in count:
			var middle: Vector2 = side[0] + along * length * (index + 1.0) / (count + 1.0) + out
			var half: Vector2 = along * WINDOW.x * 0.5

			var draw: float = WildsPaintedMesh.pane_draw(Vector3(middle.x, sill, middle.y))

			_add_wall(middle - half, middle + half, sill, sill + WINDOW.y, Color(GLASS, draw))


## Duas águas com a cumeeira para a rua ou ao longo dela, cortadas nas pontas onde a casa tem
## tacaniça, e a empena em cada ponta.
func _add_roof(home: Dictionary, box: Rect2, eave: float, plaster: Color) -> void:
	var is_gabled: bool = home["is_gabled"]
	var span: float = box.size.x if is_gabled else box.size.y
	var length: float = box.size.y if is_gabled else box.size.x
	var middle: Vector2 = box.get_center()
	var rise: float = span * home["pitch"]
	var drop: float = rise / (span * 0.5) * EAVE
	var hip: float = home["hip"]
	var cut: float = hip * span * 0.5 * HIP_REACH
	var knee: float = 1.0 - hip
	var tiles: Color = home["tile_color"]
	var half: float = length * 0.5 + GABLE_EDGE
	var run: float = span * 0.5 + EAVE
	# u ao longo da cumeeira, v para o lado dela, altura.
	var place: Callable = func(u: float, v: float, height: float) -> Vector3:
		var spot: Vector2 = middle + (Vector2(-v, u) if is_gabled else Vector2(u, v))

		return Vector3(spot.x, height, spot.y)

	for way: float in [1.0, -1.0]:
		var low: Vector3 = place.call(-half * way, run * way, eave - drop)
		var low_end: Vector3 = place.call(half * way, run * way, eave - drop)
		var bend: float = run * hip * way
		var bend_height: float = eave - drop + (rise + drop) * knee
		var knee_end: Vector3 = place.call(half * way, bend, bend_height)
		var knee_start: Vector3 = place.call(-half * way, bend, bend_height)
		var top_end: Vector3 = place.call((half - cut) * way, 0.0, eave + rise)
		var top: Vector3 = place.call(-(half - cut) * way, 0.0, eave + rise)
		var other: Vector3 = place.call(half * way, -bend, bend_height)
		var wall: float = length * 0.5 * way
		var wall_top: float = eave + rise * knee

		_add_quad([low, low_end, knee_end, knee_start], tiles)
		_add_quad(
			[
				place.call(wall, span * 0.5 * way, eave),
				place.call(wall, -span * 0.5 * way, eave),
				place.call(wall, -span * 0.5 * hip * way, wall_top),
				place.call(wall, span * 0.5 * hip * way, wall_top),
			],
			plaster
		)

		if hip > 0.0:
			_add_quad([knee_start, knee_end, top_end, top], tiles)
			_add_triangle(knee_end, other, top_end, tiles)


func _add_chimney(chimney: Vector3, eave: float) -> void:
	var stack: Rect2 = Rect2(Vector2(chimney.x, -chimney.y) - STACK * 0.5, STACK)
	var top: float = eave + chimney.z

	_add_walls(stack, eave, top, STONE)
	_add_quad(
		[
			Vector3(stack.position.x, top, stack.end.y),
			Vector3(stack.end.x, top, stack.end.y),
			Vector3(stack.end.x, top, stack.position.y),
			Vector3(stack.position.x, top, stack.position.y),
		],
		TIMBER
	)


## corners: contra o relógio para quem olha de fora.
func _add_quad(corners: Array[Vector3], color: Color) -> void:
	_add_triangle(corners[0], corners[1], corners[2], color)
	_add_triangle(corners[0], corners[2], corners[3], color)


func _add_triangle(a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	var normal: Vector3 = (b - a).cross(c - a)

	if normal.is_zero_approx():
		return

	# O Godot mostra a face que gira com o relógio.
	_points.append_array([a, c, b])

	for _corner in 3:
		_normals.append(normal.normalized())
		_colors.append(WildsPaintedMesh.tint_of(color))
