class_name DragonPath
extends RefCounted
## O caminho do dragão, do portal no céu até o alvo. Referência do dono (19/12): o Shenlong, com
## as voltas largas, tortas e quase deitadas lá em cima ("mais ao redor em cima, não descendo
## tanto"). Elas fecham para dentro; "pra atacar ele sobe perto do círculo mágico", passa por
## cima delas, encara quem conjura e desce serpenteando ("reto demais é estranho, seria mais
## curvo") até o meio do círculo do chão.
## Em metros a partir do alvo, com z para quem conjura e x para a direita dele. É assado uma vez
## numa textura pequena (linhas: lugar, rumo e costas) que o shader do corpo lê para dobrar a
## malha reta (dragon_path.gdshaderinc); aqui a mesma conta serve para a luz, o som e os testes.
## As costas vão por transporte paralelo, voltando devagar para cima, sem virar de repente.

## Pontos de controle de uma B-spline cúbica (a curva passa perto deles, e só no primeiro e no
## último por cima), ajustados por busca para nenhuma volta ser mais fechada que o corpo aguenta,
## para uma não alcançar a outra nem com as pernas, e para os últimos metros serem retos: a
## cabeça é dura, e torto ali o focinho erraria o alvo. Números do Claude, dono não escolheu.
const POINTS: PackedVector3Array = [
	Vector3(0.0, 80.0, 0.0),
	Vector3(-4.4, 72.1, -1.6),
	Vector3(-9.1, 71.2, -13.7),
	Vector3(-9.6, 71.3, -19.9),
	Vector3(-16.3, 75.6, -33.2),
	Vector3(-9.6, 70.1, -46.3),
	Vector3(25.3, 65.3, -44.5),
	Vector3(45.0, 67.2, -31.9),
	Vector3(55.7, 68.9, -14.6),
	Vector3(56.0, 69.7, 3.9),
	Vector3(46.2, 69.5, 20.3),
	Vector3(28.5, 68.2, 31.7),
	Vector3(6.7, 66.1, 36.4),
	Vector3(-15.3, 63.6, 34.0),
	Vector3(-33.4, 61.1, 25.2),
	Vector3(-44.6, 59.2, 12.1),
	Vector3(-47.2, 58.3, -2.6),
	Vector3(-41.2, 58.4, -16.2),
	Vector3(-28.1, 59.2, -26.3),
	Vector3(-10.8, 60.5, -31.2),
	Vector3(7.4, 61.5, -30.5),
	Vector3(23.1, 61.7, -24.6),
	Vector3(33.7, 60.7, -14.9),
	Vector3(37.6, 58.3, -3.6),
	Vector3(34.5, 55.0, 7.3),
	Vector3(25.4, 51.6, 15.8),
	Vector3(12.5, 48.3, 20.6),
	Vector3(-1.6, 46.3, 21.1),
	Vector3(-14.4, 46.1, 17.8),
	Vector3(-23.5, 48.4, 11.6),
	Vector3(-27.6, 52.8, 4.0),
	Vector3(-26.5, 58.9, -3.4),
	Vector3(-6.7, 56.6, -18.2),
	Vector3(-0.3, 61.6, -15.7),
	Vector3(5.0, 68.1, -14.1),
	Vector3(3.8, 73.5, -9.5),
	Vector3(0.0, 74.5, -3.0),
	Vector3(-1.4, 73.8, 3.4),
	Vector3(0.1, 73.6, 6.0),
	Vector3(0.5, 67.9, 16.7),
	Vector3(-1.4, 59.0, 27.0),
	Vector3(-5.0, 51.0, 31.0),
	Vector3(-13.1, 39.4, 29.4),
	Vector3(-9.5, 33.0, 20.1),
	Vector3(7.5, 31.3, 11.8),
	Vector3(10.7, 24.0, 2.9),
	Vector3(7.1, 15.8, 1.9),
	Vector3(3.5, 7.9, 1.0),
	Vector3(0.0, 0.0, 0.0),
]
## Distância pedida entre duas amostras da textura (a de verdade, step, divide a curva certinho).
const WANTED_STEP: float = 0.5
const DRAFT_STEPS_PER_SPAN: int = 48
## Quanto as costas voltam para cima a cada metro de corpo deitado.
const UPRIGHT_PER_METER: float = 0.12
## Linhas da textura.
const ROWS: int = 3

var length: float = 0.0
var step: float = WANTED_STEP
var texture: ImageTexture

var _positions: PackedVector3Array = []
var _forwards: PackedVector3Array = []
var _ups: PackedVector3Array = []


## points: outro caminho, para o dragão que não é o da magia.
func _init(points: PackedVector3Array = POINTS) -> void:
	_resample(_draft(points))
	_aim_forwards()
	_carry_ups()
	texture = ImageTexture.create_from_image(_image())


## Lugar a distance metros do portal; antes dele é o portal, e depois do chão segue reto no rumo do
## mergulho. A conta é a mesma do shader.
func position_at(distance: float) -> Vector3:
	var beyond: float = maxf(distance - length, 0.0)

	return _read(_positions, distance) + forward_at(distance) * beyond


func forward_at(distance: float) -> Vector3:
	return _read(_forwards, distance).normalized()


func up_at(distance: float) -> Vector3:
	return _read(_ups, distance).normalized()


func sample_count() -> int:
	return _positions.size()


## O raio da volta mais fechada, em metros.
func tightest_radius() -> float:
	var sharpest: float = 0.0

	for index in _forwards.size() - 1:
		sharpest = maxf(sharpest, _forwards[index].angle_to(_forwards[index + 1]) / step)

	return 1.0 / sharpest


## A caixa que segura o caminho inteiro.
func bounds() -> AABB:
	var box: AABB = AABB(_positions[0], Vector3.ZERO)

	for place in _positions:
		box = box.expand(place)

	return box


func _read(row: PackedVector3Array, distance: float) -> Vector3:
	var slot: float = clampf(distance / step, 0.0, row.size() - 1.0)
	var index: int = mini(int(slot), row.size() - 2)

	return row[index].lerp(row[index + 1], slot - index)


## A curva em pontos bem juntos, ainda sem passo certo.
func _draft(points: PackedVector3Array) -> PackedVector3Array:
	var last: int = points.size() - 1
	var draft: PackedVector3Array = []
	var controls: PackedVector3Array = points.duplicate()

	# Pontos fantasmas: a curva começa no portal e acaba no alvo.
	controls.insert(0, points[0] * 2.0 - points[1])
	controls.append(points[last] * 2.0 - points[last - 1])

	for tick in last * DRAFT_STEPS_PER_SPAN + 1:
		var along: float = float(tick) / DRAFT_STEPS_PER_SPAN
		var span: int = mini(int(along), last - 1)

		draft.append(_spline(controls, span, along - span))

	return draft


static func _spline(controls: PackedVector3Array, span: int, t: float) -> Vector3:
	var rest: float = 1.0 - t

	return (
		(
			controls[span] * rest ** 3.0
			+ controls[span + 1] * (3.0 * t ** 3.0 - 6.0 * t * t + 4.0)
			+ controls[span + 2] * (3.0 * rest ** 3.0 - 6.0 * rest * rest + 4.0)
			+ controls[span + 3] * t ** 3.0
		)
		/ 6.0
	)


func _resample(draft: PackedVector3Array) -> void:
	var travelled: PackedFloat32Array = [0.0]
	var count: int
	var behind: int = 0

	for index in range(1, draft.size()):
		travelled.append(travelled[index - 1] + draft[index].distance_to(draft[index - 1]))

	length = travelled[travelled.size() - 1]
	count = ceili(length / WANTED_STEP) + 1
	step = length / (count - 1)

	for index in count:
		var wanted: float = minf(index * step, length)

		behind = clampi(travelled.bsearch(wanted) - 1, 0, draft.size() - 2)
		_positions.append(
			draft[behind].lerp(
				draft[behind + 1],
				clampf(inverse_lerp(travelled[behind], travelled[behind + 1], wanted), 0.0, 1.0)
			)
		)


func _aim_forwards() -> void:
	var last: int = _positions.size() - 1

	for index in _positions.size():
		var ahead: Vector3 = _positions[mini(index + 1, last)]
		var behind: Vector3 = _positions[maxi(index - 1, 0)]

		_forwards.append(behind.direction_to(ahead))


func _carry_ups() -> void:
	# Saindo do portal para baixo, as costas ficam para quem conjura.
	var up: Vector3 = Vector3.BACK

	for forward in _forwards:
		# Deitado o alto puxa as costas; a prumo ele não aponta para lado nenhum e não mexe.
		var pulled: Vector3 = up + Vector3.UP * UPRIGHT_PER_METER * step

		up = (pulled - forward * pulled.dot(forward)).normalized()
		_ups.append(up)


func _image() -> Image:
	var floats: PackedFloat32Array = []

	for row: PackedVector3Array in [_positions, _forwards, _ups]:
		floats.append_array(_row_floats(row))

	return Image.create_from_data(
		_positions.size(), ROWS, false, Image.FORMAT_RGBAF, floats.to_byte_array()
	)


func _row_floats(row: PackedVector3Array) -> PackedFloat32Array:
	var floats: PackedFloat32Array = []

	for value in row:
		floats.append_array([value.x, value.y, value.z, 1.0])

	return floats
