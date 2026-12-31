class_name RocRoute
extends RefCounted
## O caminho da Tower Roc pelo ar: uma curva lisa por pontos do mundo, percorrida em metros. Dela
## saem o lugar, o rumo e quanto ela se deita na volta. Números do Claude.

## Quanto da distância até o ponto seguinte puxa a curva em cada ponto.
const PULL: float = 0.3
const AHEAD: float = 6.0
## Radianos deitada por radiano de volta em AHEAD metros, e o máximo.
const BANK: float = 3.2
const MOST_BANK: float = 0.75

var travelled: float = 0.0

var _curve: Curve3D = Curve3D.new()


func _init(points: Array[Vector3]) -> void:
	_curve.bake_interval = 1.0

	for index in points.size():
		var before: Vector3 = points[maxi(index - 1, 0)]
		var after: Vector3 = points[mini(index + 1, points.size() - 1)]
		var way: Vector3 = (after - before).normalized()
		var back: float = points[index].distance_to(before) * PULL
		var ahead: float = points[index].distance_to(after) * PULL

		_curve.add_point(points[index], -way * back, way * ahead)


func length() -> float:
	return _curve.get_baked_length()


func left() -> float:
	return length() - travelled


func is_over() -> bool:
	return left() < 0.05


func spot(offset: float = 0.0) -> Vector3:
	return _curve.sample_baked(clampf(travelled + offset, 0.0, length()), true)


## Onde ela está e como: o rumo de frente (+Z), deitada para dentro da volta.
func frame() -> Transform3D:
	# O olhar continua à frente quando a ponta da asa já começa a
	# baixar. Roc, 13–17 s. Distribuir a curva por duas janelas evita
	# uma troca seca de borda na passagem entre dois arcos.
	var ahead := spot(AHEAD * 0.5) - spot(-AHEAD * 0.25)
	if ahead.is_zero_approx():
		return Transform3D(Basis.IDENTITY, spot())
	var flat := ahead.slide(Vector3.UP)
	var turn := 0.0
	if not flat.is_zero_approx():
		var near := (spot(AHEAD * 1.5) - spot(AHEAD * 0.5)).slide(Vector3.UP)
		var far := (spot(AHEAD * 2.5) - spot(AHEAD * 1.5)).slide(Vector3.UP)
		turn = flat.signed_angle_to(near, Vector3.UP) * 0.68
		turn += flat.signed_angle_to(far, Vector3.UP) * 0.19
	var fade := smoothstep(0.0, AHEAD * 2.5, minf(travelled, left()))
	var bank := -clampf(turn * BANK, -MOST_BANK, MOST_BANK) * fade
	var direction := ahead.normalized()
	var up := Vector3.UP if absf(direction.y) < 0.99999 else Vector3.FORWARD
	var basis := Basis.looking_at(direction, up, true)
	return Transform3D(basis * Basis(Vector3.BACK, bank), spot())


## Sobe (positivo) ou desce, em metros por metro.
func climb() -> float:
	return (spot(AHEAD) - spot()).y / AHEAD


## De um ninho ao outro: sobe em volta, atravessa alto e chega de frente para o ninho.
static func across(from: Vector3, to: Vector3, over: float) -> Array[Vector3]:
	var way: Vector3 = ((to - from) * Vector3(1, 0, 1)).normalized()
	var high: float = maxf(from.y, to.y) + over

	return [
		from + Vector3.UP * 1.5,
		from + way * 24.0 + Vector3.UP * 9.0,
		(from.lerp(to, 0.25) * Vector3(1, 0, 1)) + Vector3.UP * high,
		(from.lerp(to, 0.72) * Vector3(1, 0, 1)) + Vector3.UP * high,
		to - way * 60.0 + Vector3.UP * 16.0,
		to - way * 14.0 + Vector3.UP * 4.4,
	]


## Uma volta larga em torno do ninho, e a chegada.
static func round_trip(nest: Vector3, reach: float, high: float, seed: int) -> Array[Vector3]:
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	var points: Array[Vector3] = [nest + Vector3.UP * 1.5]
	var start: float
	var side: float

	random.seed = seed
	start = random.randf() * TAU
	side = 1.0 if random.randf() > 0.5 else -1.0
	points.append(nest + Vector3(sin(start), 0.0, cos(start)) * 26.0 + Vector3.UP * 9.0)

	for step in range(1, 7):
		var angle: float = start + side * step * TAU / 6.5
		var out: float = reach * random.randf_range(0.75, 1.15)

		points.append(
			(
				nest
				+ Vector3(sin(angle), 0.0, cos(angle)) * out
				+ Vector3.UP * high * random.randf_range(0.8, 1.2)
			)
		)

	var last: Vector3 = ((points[-1] - nest) * Vector3(1, 0, 1)).normalized()

	points.append(nest + last * 60.0 + Vector3.UP * 16.0)
	points.append(nest + last * 14.0 + Vector3.UP * 4.4)

	return points
