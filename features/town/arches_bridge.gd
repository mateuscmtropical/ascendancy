class_name ArchesBridge
extends Node3D
## A ponte de pedra da Watch Road por cima da garganta, ao lado dos Arcos Longos: oito arcos em
## fila entre as cabeceiras de ArchesGround.BRIDGE. Peças: tools_src/haven_towers.py.

const SPAN: float = 16.0
const PARAPET: Vector2 = Vector2(1.9, 0.5)
const PIER_SIZE: Vector3 = Vector3(2.6, 17.0, 9.6)
const PIER_TOP: float = -9.0
const DECK: float = 0.9


func _init() -> void:
	var start: Vector3 = ArchesGround.BRIDGE[0]
	var way: Vector3 = ArchesGround.BRIDGE[1] - start
	var count: int = roundi(way.length() / SPAN)
	var body: StaticBody3D = StaticBody3D.new()
	var bays: Array[Transform3D] = []
	var piers: Array[Transform3D] = []
	var side: Vector3 = way.cross(Vector3.UP).normalized()
	var flat: Basis = Basis(way.normalized(), side.cross(way).normalized(), side)
	var level: Basis = Basis(Vector3(way.x, 0.0, way.z).normalized(), Vector3.UP, side)

	name = "WatchBridge"
	position = start
	body.name = "Solid"
	add_child(body)
	flat = flat.scaled_local(Vector3(way.length() / (count * SPAN), 1.0, 1.0))

	for index in count:
		bays.append(Transform3D(flat, way * index / count))

	for index in range(1, count):
		piers.append(Transform3D(level, way * index / count))
		block(
			body, piers[-1].translated_local(Vector3.UP * (PIER_TOP - PIER_SIZE.y * 0.5)), PIER_SIZE
		)

	var middle: Transform3D = Transform3D(flat.orthonormalized(), way * 0.5)

	block(
		body,
		middle.translated_local(Vector3.DOWN * DECK * 0.5),
		Vector3(way.length(), DECK, ArchesGround.BRIDGE_HALF * 2.0)
	)

	for across: float in [-1.0, 1.0]:
		block(
			body,
			middle.translated_local(
				Vector3(0.0, 0.1, across * (ArchesGround.BRIDGE_HALF - PARAPET.y * 0.5))
			),
			Vector3(way.length(), PARAPET.x, PARAPET.y)
		)

	for child in ArchesSection.levels_of("arches_road_bay", bays, SPAN * count * 0.5):
		add_child(child)

	for child in ArchesSection.levels_of("arches_road_pier", piers, SPAN * count * 0.5):
		add_child(child)


static func block(body: StaticBody3D, where: Transform3D, size: Vector3) -> void:
	var box: BoxShape3D = BoxShape3D.new()
	var holder: int = body.create_shape_owner(body)

	box.size = size
	body.shape_owner_set_transform(holder, where)
	body.shape_owner_add_shape(holder, box)
