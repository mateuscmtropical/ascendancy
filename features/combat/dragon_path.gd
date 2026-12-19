class_name DragonPath
extends RefCounted
## O caminho do dragão, do portal no céu até o alvo: uma volta e meia em espiral descendo em roda do
## alvo, uma volta grande de frente para quem conjura e o mergulho de cara (dono, 19/12: "tem que
## dar mais voltas").
## Em metros a partir do alvo, com z para quem conjura e x para a direita dele. É assado uma vez
## numa textura pequena (linhas: lugar, rumo e costas) que o shader do corpo lê para dobrar a malha
## reta (dragon_path.gdshaderinc); aqui a mesma conta serve para a luz, o som e os testes.
## As costas vão por transporte paralelo, voltando devagar para cima, sem virar de repente.

## Pontos de controle de uma B-spline cúbica (a curva passa perto deles, e só no primeiro e no
## último por cima), ajustados para nenhuma volta ser mais fechada que o corpo aguenta, para uma
## não alcançar a outra nem com as pernas, e para o mergulho (DragonClock.DIVE_METERS) ser reto:
## a cabeça é dura, e torto ali o focinho erraria o alvo. Ele desce pelo lado e um pouco para quem
## conjura, que vê de perfil a boca aberta até ela bater.
const POINTS: PackedVector3Array = [
	Vector3(0.0, 80.0, 0.0),
	Vector3(0.3, 74.0, 0.0),
	Vector3(5.0, 69.0, -3.0),
	Vector3(14.0, 66.5, -6.0),
	Vector3(24.1, 65.0, 2.5),
	Vector3(15.7, 63.7, 15.4),
	Vector3(1.2, 62.4, 21.0),
	Vector3(-13.7, 61.1, 16.9),
	Vector3(-23.4, 59.8, 4.8),
	Vector3(-24.1, 58.5, -10.6),
	Vector3(-15.6, 57.2, -23.5),
	Vector3(-1.1, 56.0, -29.0),
	Vector3(13.8, 54.7, -24.8),
	Vector3(23.4, 53.4, -12.7),
	Vector3(24.1, 50.4, 2.8),
	Vector3(15.5, 46.8, 15.6),
	Vector3(0.9, 41.4, 21.0),
	Vector3(-14.0, 34.2, 16.7),
	Vector3(-23.5, 27.0, 4.6),
	Vector3(-20.0, 13.5, -3.0),
	Vector3(-11.0, 11.5, -9.0),
	Vector3(-1.1, 11.9, -15.1),
	Vector3(9.9, 12.8, -16.8),
	Vector3(20.0, 16.0, -15.1),
	Vector3(26.9, 22.0, -13.5),
	Vector3(29.0, 29.0, -12.2),
	Vector3(25.9, 35.0, -11.1),
	Vector3(19.7, 36.3, -9.4),
	Vector3(15.0, 32.8, -7.8),
	Vector3(11.3, 24.7, -5.9),
	Vector3(5.7, 12.5, -3.0),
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
