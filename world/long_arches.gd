class_name LongArches
extends RefCounted
## As linhas dos Arcos Longos, o aqueduto seco do andar 1: a alta, de Glasshaven pela garganta e
## pelo corte da serra até a torre da queda; a baixa, dali até Eastwater; o ramo, do farol até o
## posto do meio; e, solto, o pedaço que passa por cima do muro do forte dos bandidos. Só o traçado
## (world/floors/floor1_arches.json, escrito por tools_src/plan_arches.py, que explica a letra de
## cada vão); as peças são de
## tools_src/haven_arches.py, haven_ruins.py e haven_towers.py e quem as põe na cena é o ArchesView.
## O traçado é do Claude (docs/review/andar1_completo.md, §6.7); o dono não escolheu os números.

const SHAPE_PATH: String = "res://world/floors/floor1_arches.json"
## Do meio de um pilar ao do próximo.
const BAY: float = 11.0
## O fundo do canal acima do chão do portão da cidade, no começo da linha.
const CHANNEL: float = 19.5
## Meia largura do pé dos pilares.
const HALF_WIDTH: float = 2.0
## Vão sem nada: soterrado ou caído.
const GONE: String = "x"
const CELL: float = 32.0


class Line:
	extends RefCounted
	var name: String
	## O fundo do canal no meio de cada pilar.
	var piers: PackedVector3Array = PackedVector3Array()
	## Uma letra por vão.
	var bays: String
	var stairs: PackedInt32Array = PackedInt32Array()


## Prontas quando a classe carrega: as threads do mundo só leem, sem trava.
static var lines: Array[Line] = []
## O pilar da linha alta em que o farol está e o ramo começa.
static var beacon: int = 0
## Célula de CELL metros -> os trechos (x, z de um pilar e do seguinte) que passam por ela.
static var _near: Dictionary[Vector2i, PackedVector4Array] = _read()


static func line_of(name: String) -> Line:
	for line in lines:
		if line.name == name:
			return line

	return null


## O ponto está debaixo dos arcos, ou a menos de margin metros da beira deles: ali não nasce planta
## alta.
static func is_under(x: float, z: float, margin: float = 0.0) -> bool:
	var reach: float = HALF_WIDTH + margin
	var point: Vector2 = Vector2(x, z)
	var from: Vector2i = Vector2i(((point - Vector2.ONE * margin) / CELL).floor())
	var to: Vector2i = Vector2i(((point + Vector2.ONE * margin) / CELL).floor())

	for column in range(from.x, to.x + 1):
		for row in range(from.y, to.y + 1):
			for bay: Vector4 in _near.get(Vector2i(column, row), PackedVector4Array()):
				var spot: Vector2 = Geometry2D.get_closest_point_to_segment(
					point, Vector2(bay.x, bay.y), Vector2(bay.z, bay.w)
				)

				if spot.distance_to(point) < reach:
					return true

	return false


static func _read() -> Dictionary[Vector2i, PackedVector4Array]:
	var found: Dictionary[Vector2i, PackedVector4Array] = {}
	var document: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SHAPE_PATH))

	beacon = int(document["beacon"])

	for entry: Dictionary in document["lines"]:
		var line: Line = Line.new()

		line.name = entry["name"]
		line.bays = entry["bays"]
		line.stairs = PackedInt32Array(entry["stairs"])

		for pier: Array in entry["piers"]:
			line.piers.append(Vector3(pier[0], pier[2], pier[1]))

		lines.append(line)

		for index in line.bays.length():
			if line.bays[index] != GONE:
				_mark(found, line.piers[index], line.piers[index + 1])

	return found


## O trecho entra em toda célula que ele toca com a largura do pé.
static func _mark(
	found: Dictionary[Vector2i, PackedVector4Array], from: Vector3, to: Vector3
) -> void:
	var box: Rect2 = Rect2(from.x, from.z, 0.0, 0.0).expand(Vector2(to.x, to.z)).grow(HALF_WIDTH)

	for column in range(floori(box.position.x / CELL), floori(box.end.x / CELL) + 1):
		for row in range(floori(box.position.y / CELL), floori(box.end.y / CELL) + 1):
			var cell: PackedVector4Array = found.get(Vector2i(column, row), PackedVector4Array())

			cell.append(Vector4(from.x, from.z, to.x, to.z))
			found[Vector2i(column, row)] = cell
