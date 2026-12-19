class_name DragonPath
extends RefCounted
## O caminho do dragão, do portal no céu até o alvo: grandes voltas abertas e o mergulho de cara.
## Em metros a partir do alvo, com z para quem conjura e x para a direita dele. É assado uma vez
## numa textura pequena (linhas: lugar, rumo e costas) que o shader do corpo lê para dobrar a malha
## reta (dragon_path.gdshaderinc); aqui a mesma conta serve para a luz, o som e os testes.
## As costas vão por transporte paralelo, voltando devagar para cima, sem virar de repente.

## Pontos de controle de uma B-spline cúbica (a curva passa perto deles, e só no primeiro e no
## último por cima), ajustados para nenhuma volta ser mais fechada que o corpo aguenta e para o
## mergulho ser quase reto: a cabeça é dura, e torto ali o focinho erraria o alvo. Ele cai de trás
## do alvo para quem conjura, que vê a boca aberta vindo.
const POINTS: PackedVector3Array = [
	Vector3(0.0, 44.0, 0.0),
	Vector3(-0.4, 39.2, -0.1),
	Vector3(5.8, 33.0, 1.8),
	Vector3(15.2, 32.3, 2.7),
	Vector3(19.7, 29.3, -0.4),
	Vector3(20.0, 26.6, -5.4),
	Vector3(17.2, 27.7, -11.7),
	Vector3(7.4, 34.3, -13.6),
	Vector3(-6.1, 30.3, -2.2),
	Vector3(-16.5, 27.1, 2.6),
	Vector3(-20.7, 21.9, 0.9),
	Vector3(-19.3, 15.5, -1.8),
	Vector3(-11.0, 12.8, -5.1),
	Vector3(-3.0, 22.2, -9.3),
	Vector3(8.0, 24.5, -11.7),
	Vector3(13.2, 18.1, -9.6),
	Vector3(11.8, 13.6, -6.6),
	Vector3(9.9, 12.3, -5.5),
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


func _init() -> void:
	_resample(_draft())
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
func _draft() -> PackedVector3Array:
	var last: int = POINTS.size() - 1
	var draft: PackedVector3Array = []
	var controls: PackedVector3Array = POINTS.duplicate()

	# Pontos fantasmas: a curva começa no portal e acaba no alvo.
	controls.insert(0, POINTS[0] * 2.0 - POINTS[1])
	controls.append(POINTS[last] * 2.0 - POINTS[last - 1])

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
