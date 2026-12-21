class_name DungeonKeep
extends Node3D
## A masmorra das armaduras vivas montada a partir da planta (KeepPlan): um nó por trecho, com um
## desenho por peça e cômodo (MultiMesh) e um corpo sólido, mais as grades, os baús e o trono. Os
## trechos são nós separados para o mundo ligar e desligar pela distância. Ainda fora do catálogo.

const KITS: Array[String] = [DungeonKit.CASTLE, "res://art/dungeons/keep_kit.glb"]
const GATE_RISE: float = 3.0
const LEVER_ASIDE: float = 1.3
const LEVER_BACK: float = 1.6
## Do meio do quadrado à parede em que o baú encosta.
const CHEST_BACK: float = 0.9
const FLOOR_RANGE: float = 140.0
const FLOOR_PIECES: Array[String] = ["keep_floor", "keep_plank", "keep_slate", "keep_inlay"]

var plan: KeepPlan
var regions: Dictionary[String, Node3D] = {}
var chests: Array[DungeonChest] = []
var gates: Array[DungeonGate] = []

var _kit: DungeonKit


## letters: os trechos a montar ("ABH"); vazio, todos.
static func make(letters: String = "") -> DungeonKeep:
	var keep: DungeonKeep = DungeonKeep.new()

	keep.name = "ArmorKeep"
	keep.plan = KeepPlan.read(letters)
	keep._kit = DungeonKit.of_all(KITS)
	keep._build()

	return keep


## Para onde olha quem está no quadrado, encostado na primeira parede dele.
func back_to_wall(cell: Vector3i) -> Vector2i:
	var shut: Array = KeepPlan.SIDES.filter(
		func(side: Vector2i) -> bool:
			return (
				plan.room_at(KeepPlan.beside(cell, side)) != plan.room_at(cell)
				and not plan.open_edges.has(KeepPlan.edge_of(cell, side))
			)
	)

	return Vector2i(0, 1) if shut.is_empty() else -shut[0]


func _build() -> void:
	var rooms: KeepRooms = KeepRooms.new(plan)

	for room in plan.rooms:
		_show_room(room, rooms.raise_room(room))

	plan.gates.keys().map(_add_gate)
	plan.data["chests"].map(_add_chest)
	_add_throne()


func _region(letter: String) -> Node3D:
	if not regions.has(letter):
		var region: Node3D = Node3D.new()
		var body: StaticBody3D = StaticBody3D.new()

		region.name = "Region" + letter
		body.name = "Solid"
		region.add_child(body)
		add_child(region)
		regions[letter] = region

	return regions[letter]


func _show_room(room: Dictionary, raised: Dictionary) -> void:
	var region: Node3D = _region(room["region"])
	var places: Dictionary[String, Array] = {}

	for piece: Array in raised["pieces"]:
		places.get_or_add(piece[0], []).append(piece[1])

	for piece in places:
		region.add_child(_drawing(piece, places[piece]), true)

	for solid: Array in raised["solids"]:
		_add_solid(region.get_node(^"Solid"), solid)

	if places.has("torch"):
		region.add_child(_flames(places["torch"]), true)


func _drawing(piece: String, places: Array) -> MultiMeshInstance3D:
	var shown: MultiMeshInstance3D = MultiMeshInstance3D.new()

	shown.name = piece.to_pascal_case()
	shown.multimesh = MultiMesh.new()
	shown.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	shown.multimesh.mesh = _kit.mesh_of(piece)
	shown.multimesh.instance_count = places.size()

	for index in places.size():
		shown.multimesh.set_instance_transform(index, places[index])

	if FLOOR_PIECES.any(func(start: String) -> bool: return piece.begins_with(start)):
		shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		shown.visibility_range_end = FLOOR_RANGE

	return shown


static func _flames(torches: Array) -> DungeonFlames:
	var listed: Array = torches.map(
		func(place: Transform3D) -> Array:
			return ["torch", place.origin, rad_to_deg(place.basis.get_euler().y)]
	)

	return DungeonFlames.make(listed, {"torch": CastleRuinsPlan.FLAME_BY_PIECE["torch"]})


static func _add_solid(body: StaticBody3D, solid: Array) -> void:
	var holder: int = body.create_shape_owner(body)

	body.shape_owner_set_transform(holder, solid[1])
	body.shape_owner_add_shape(holder, solid[0])


## A grade na divisa e a alavanca do lado do cômodo dela, ao pé da ombreira.
func _add_gate(edge: Vector3i) -> void:
	var inside: Dictionary = plan.room_named(plan.gates[edge])
	var cell: Vector3i = plan.exits_of(inside)[edge]
	var side: Vector2i = Vector2i(edge.x - cell.x * 2, edge.z - cell.z * 2)
	var turn: Basis = KeepRooms.turn_to(side)
	var foot: Vector3 = Vector3(edge.x * 0.5 + 0.5, 0.0, edge.z * 0.5 + 0.5) * KeepPlan.TILE
	var lever: Vector3 = Vector3(LEVER_ASIDE, 0.0, -LEVER_BACK)
	var gate: DungeonGate = DungeonGate.make(_kit, Vector3.ZERO, lever, GATE_RISE)

	gate.transform = Transform3D(turn, foot + Vector3.UP * edge.y * KeepPlan.LEVEL)
	_region(inside["region"]).add_child(gate, true)
	gates.append(gate)


func _add_chest(listed: Array) -> void:
	var room: Dictionary = plan.room_named(listed[0])

	if room.is_empty():
		return

	var chest: DungeonChest = DungeonChest.make(_kit)
	var cell: Vector3i = KeepPlan.to_cell(listed[1], room["level"])
	var facing: Vector2i = back_to_wall(cell)

	chest.position = KeepPlan.spot_of(cell) - Vector3(facing.x, 0, facing.y) * CHEST_BACK
	chest.basis = KeepRooms.turn_to(facing)
	_region(room["region"]).add_child(chest, true)
	chests.append(chest)


## O trono do chefe, de frente para a porta da arena.
func _add_throne() -> void:
	var arena: Dictionary = plan.room_named("Arena")

	if arena.is_empty():
		return

	var cell: Vector3i = KeepPlan.to_cell(plan.data["throne"], arena["level"])
	var door: Vector3i = plan.shared_edges(arena, plan.room_named("Short hall"))[0]
	var middle: Rect2i = arena["at"][0]
	var spot: Vector3 = KeepPlan.spot_of(cell)
	var throne: MeshInstance3D = MeshInstance3D.new()

	spot.x = middle.get_center().x * KeepPlan.TILE
	throne.name = "Throne"
	throne.mesh = _kit.mesh_of("throne")
	throne.position = spot
	throne.basis = KeepRooms.turn_to(Vector2(0.0, signf(door.z * 0.5 - cell.z)))
	_region("H").add_child(throne)

	for solid: Array in _kit.shapes_of("throne"):
		_add_solid(_region("H").get_node(^"Solid"), [solid[0], throne.transform * solid[1]])
