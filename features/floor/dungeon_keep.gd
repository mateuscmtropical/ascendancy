class_name DungeonKeep
extends Node3D
## A masmorra das armaduras vivas montada a partir da planta (KeepPlan): um nó por trecho, com um
## desenho por peça (MultiMesh) e um corpo sólido, mais as grades, os baús, o elevador e o trono. O
## KeepDungeon a põe no mundo. De longe só ficam os muros e os telhados: piso, enfeite, objeto,
## estátua e luz têm cada um a sua distância.

const KITS: Array[String] = [
	DungeonKit.CASTLE,
	"res://art/dungeons/keep_kit.glb",
	"res://art/dungeons/armory_kit.glb",
	"res://art/dungeons/cave_kit.glb",
	KeepWorks.KIT,
]
const GATE_RISE: float = 3.0
const LEVER_ASIDE: float = 1.3
const LEVER_BACK: float = 1.6
## Do meio do quadrado à parede em que o baú encosta.
const CHEST_BACK: float = 0.9
## What the chest of these rooms holds besides its own loot. Rooms chosen by Claude: the water
## of the cistern and the top of the tower one has to find.
const JEWEL_BY_ROOM: Dictionary[String, StringName] = {
	"Cistern": &"colar_lua", "Hidden tower": &"anel_vigia"
}
## O canal: altura da água sobre o piso e o quanto ela para antes da parede.
const FLOOD_DEPTH: float = 0.14
const FLOOD_MARGIN: float = 0.6
## A alavanca de chamar o elevador: metros a oeste da beira do poço e ao sul do meio dele.
const LIFT_LEVER: Vector2 = Vector2(1.3, 0.8)
## O trono (keep_throne) fica em cima do estrado (keep_dais), encostado na parede do fundo.
const THRONE_RISE: float = 1.44
const THRONE_BACK: float = 7.2
const THRONE_SCALE: float = 1.15
## O luar que cai sobre o trono por cima do muro: de onde, abertura e força da luz.
const MOONBEAM_FROM: Vector3 = Vector3(-5.0, 21.0, -13.0)
const MOONBEAM_ANGLE: float = 15.0
const MOONBEAM_ENERGY: float = 60.0
const MOONBEAM_COLOR: Color = Color(0.7, 0.78, 0.92)
## Atrás do assento, a mesma luz recorta o cavaleiro e as espadas contra o fundo escuro.
const HALO_FROM: Vector3 = Vector3(0.0, 5.5, -3.2)
const HALO_REACH: float = 9.0
const HALO_ENERGY: float = 5.0
## O corpo de quem está de pé, sentado ou de joelhos; por cima do caído se passa.
const STATUE_SIZE: Vector3 = Vector3(0.7, 1.7, 0.7)
## A meia largura, com os ombros e a arma, e a altura dela para quem olha por trás (SightClearer).
const STATUE_SIGHT: Vector2 = Vector2(0.45, 2.2)
const LYING_POSE: String = "fallen"
## De mais longe que isto não se desenham as estátuas (10 mil triângulos cada) nem os objetos.
const STATUE_RANGE: float = 70.0
const PROP_RANGE: float = 90.0
## O mesmo do piso e das peças pequenas das outras masmorras (Dungeon), contado da borda do trecho.
const FLOOR_RANGE: float = 220.0
const SMALL_RANGE: float = 90.0
const FADE: float = 10.0
## Piso e o que só se vê de dentro; e o enfeite miúdo.
const FLOORS: Array[String] = ["keep_floor", "keep_plank", "keep_carpet"]
const SMALL_PIECES: Array[String] = [
	"bones",
	"candles",
	"keep_crow",
	"rubble_s",
	"tuft_c",
	"torch",
	"weapon_rack",
	"brazier",
	"oath_table",
	"oath_shields",
	"oath_tomb",
	"oath_drain",
]
## A luz do trono (com sombra) apaga a esta distância: a porta da arena fica a 50 m.
const THRONE_LIGHT_RANGE: Vector2 = Vector2(75.0, 15.0)
const NO_SHADOW: Array[String] = ["keep_floor", "keep_plank", "keep_slate"]
## Fogo grande, que manda na luz: onde nasce na peça, altura da labareda, alcance da luz em m.
const FIRES: Dictionary[String, Array] = {
	"torch": [Vector3(0.0, 0.5, 0.36), 0.42, 11.0],
	"brazier": [Vector3(0.0, 1.08, 0.0), 1.3, 18.0],
	"campfire": [Vector3(0.0, 0.12, 0.0), 1.3, 16.0],
	"forge_hearth": [Vector3(0.0, 1.05, 0.2), 0.9, 14.0],
	"candles": [Vector3(0.0, 0.35, 0.0), 0.0, 6.5],
	# O ferro derretido do cadinho já brilha na peça: só empresta a luz.
	"oath_crucible": [Vector3(0.0, 2.2, 0.9), 0.0, 15.0],
}
## Toda tocha queima, mas só acende o chão quem está a isto do fogo aceso mais perto (m).
const LIGHT_GAP: float = 13.0

static var _statue_scene: PackedScene

var plan: KeepPlan
var regions: Dictionary[String, Node3D] = {}
var chests: Array[DungeonChest] = []
var gates: Array[DungeonGate] = []
var lift: DungeonLift
var works: KeepWorks

var _kit: DungeonKit
var _pieces_by_region: Dictionary[String, Array] = {}


## A cena da armadura também carrega os scripts do castelo. Um preload durante essa
## leitura circular guardava uma PackedScene vazia, sem estátuas nem seus sólidos.
static func new_statue() -> LivingArmorModel:
	if _statue_scene == null:
		_statue_scene = load(CreatureBody.model_path_for(Creature.Species.LIVING_ARMOR))

	return _statue_scene.instantiate()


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
	# Cada região conserva o seu MultiMesh, transformações, sombras, LOD e alcance.
	# A geometria fria da mesma peça é imutável e pode ser dividida entre elas.
	var cold_pieces: Dictionary[String, Mesh] = {}

	plan.rooms.map(_raise_room.bind(rooms))
	plan.data["dressing"].map(_dress)
	_pieces_by_region.keys().map(_show_region.bind(cold_pieces))

	plan.data["props"].map(_add_prop)
	plan.data["statues"].map(_add_statue)
	plan.gates.keys().map(_add_gate)
	plan.data["chests"].map(_add_chest)
	plan.rooms.filter(func(room: Dictionary) -> bool: return room["kind"] == "water").map(_flood)
	_add_lift()
	_add_throne()
	works = KeepWorks.raise_in(self, _kit)
	KeepProbes.add_to(self)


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


## Um desenho por peça no trecho inteiro: poucas chamadas valem mais que esconder por cômodo.
func _show_region(letter: String, cold_pieces: Dictionary[String, Mesh]) -> void:
	var region: Node3D = _region(letter)
	var pieces: Array = _pieces_by_region[letter]
	var places: Dictionary[String, Array] = {}

	for piece: Array in pieces:
		places.get_or_add(piece[0], []).append(piece[1])

	for piece in places:
		if not cold_pieces.has(piece):
			cold_pieces[piece] = chilled(_kit.mesh_of(piece))

		region.add_child(_drawing(piece, places[piece], cold_pieces[piece]))

	region.add_child(_flames(pieces.filter(func(one: Array) -> bool: return one[0] in FIRES)))


func _raise_room(room: Dictionary, rooms: KeepRooms) -> void:
	var raised: Dictionary = rooms.raise_room(room)

	_pieces_by_region.get_or_add(room["region"], []).append_array(raised["pieces"])
	DungeonGate.add_solids(_region(room["region"]).get_node(^"Solid"), raised["solids"])


func _drawing(piece: String, places: Array, geometry: Mesh) -> MultiMeshInstance3D:
	var shown: MultiMeshInstance3D = MultiMeshInstance3D.new()

	shown.name = piece.to_pascal_case()
	shown.multimesh = MultiMesh.new()
	shown.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	shown.multimesh.mesh = geometry
	shown.multimesh.instance_count = places.size()

	for index in places.size():
		shown.multimesh.set_instance_transform(index, places[index])

	if _is_among(piece, NO_SHADOW):
		shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	_fade_far(shown, _range_of(piece))

	return shown


static func _is_among(piece: String, starts: Array[String]) -> bool:
	return starts.any(func(start: String) -> bool: return piece.begins_with(start))


## 0: sempre à vista (o vulto da fortaleza).
static func _range_of(piece: String) -> float:
	if _is_among(piece, FLOORS):
		return FLOOR_RANGE

	return SMALL_RANGE if _is_among(piece, SMALL_PIECES) else 0.0


## O motor mede do meio do desenho, e um desenho cobre o trecho inteiro: soma a metade dele.
static func _fade_far(shown: MultiMeshInstance3D, distance: float) -> void:
	if distance <= 0.0:
		return

	shown.visibility_range_end = distance + shown.multimesh.get_aabb().size.length() * 0.5
	shown.visibility_range_end_margin = FADE


static func _flames(burning: Array) -> DungeonFlames:
	var listed: Array = burning.map(
		func(piece: Array) -> Array:
			return [piece[0], piece[1].origin, rad_to_deg(piece[1].basis.get_euler().y)]
	)

	return DungeonFlames.make(listed, FIRES, LIGHT_GAP)


## A malha do kit com a pedra fria desta masmorra; a do castelo fica como é.
static func chilled(mesh: Mesh) -> Mesh:
	var own: Mesh = mesh.duplicate()

	for surface in own.get_surface_count():
		own.surface_set_material(surface, DungeonSurfaces.cold(mesh.surface_get_material(surface)))

	return own


## Peça de enfeite do kit: [trecho, peça, [x, y, z] em metros, giro, tamanho].
func _dress(listed: Array) -> void:
	if not regions.has(listed[0]):
		return

	var where: Transform3D = _place(listed)
	var solids: Array = _kit.shapes_of(listed[1]).map(
		func(solid: Array) -> Array: return [solid[0], where * solid[1]]
	)

	_pieces_by_region[listed[0]].append([listed[1], where])
	DungeonGate.add_solids(regions[listed[0]].get_node(^"Solid"), solids)


## Objeto de cena com o corpo sólido dele (carroça, jaula, estacas): como _dress, com o caminho.
func _add_prop(listed: Array) -> void:
	if not regions.has(listed[0]):
		return

	var prop: Node3D = (load(listed[1]) as PackedScene).instantiate()

	prop.transform = _place(listed)
	regions[listed[0]].add_child(prop, true)
	_show_until(PROP_RANGE, prop)

	if prop.find_children("*", "CollisionObject3D", true, false).is_empty():
		_box_in(prop, regions[listed[0]].get_node(^"Solid"))


static func _show_until(distance: float, thing: Node3D) -> void:
	for shown: GeometryInstance3D in thing.find_children("*", "GeometryInstance3D", true, false):
		shown.visibility_range_end = distance


## Corpo para o objeto que veio sem: uma caixa em volta da malha dele.
static func _box_in(prop: Node3D, body: StaticBody3D) -> void:
	for shown: MeshInstance3D in prop.find_children("*", "MeshInstance3D", true, false):
		var box: BoxShape3D = BoxShape3D.new()
		var around: AABB = prop.transform * shown.transform * shown.get_aabb()

		box.size = around.size
		DungeonGate.add_solids(body, [[box, Transform3D(Basis(), around.get_center())]])


## Armadura vazia de enfeite, que nunca acorda: [trecho, pose, [x, y, z], giro, tamanho].
func _add_statue(listed: Array) -> void:
	if not regions.has(listed[0]):
		return

	var statue: LivingArmorModel = new_statue()

	statue.is_statue = true
	statue.rest_pose = listed[1]
	_size_as_living(statue)
	statue.transform = _place(listed) * statue.transform
	# As armas só nascem no _ready dela.
	statue.ready.connect(_show_until.bind(STATUE_RANGE, statue))
	regions[listed[0]].add_child(statue, true)

	if listed[1] != LYING_POSE:
		var body: BoxShape3D = BoxShape3D.new()

		SightClearer.watch(statue, STATUE_SIGHT * listed[4])
		body.size = STATUE_SIZE * listed[4]
		DungeonGate.add_solids(
			regions[listed[0]].get_node(^"Solid"),
			[[body, statue.transform.orthonormalized().translated(Vector3.UP * body.size.y * 0.5)]]
		)


## Do tamanho da que acorda, para uma não se distinguir da outra.
static func _size_as_living(statue: LivingArmorModel) -> void:
	var meshes: Array[GeometryInstance3D] = []

	meshes.assign(statue.find_children("*", "GeometryInstance3D", true, false))
	CreatureBodyTables.prepare_model(statue, meshes, Creature.Species.LIVING_ARMOR)


## O giro é só em volta de si, ou [x, y, z] para o que está tombado ou fincado.
static func _place(listed: Array) -> Transform3D:
	var turn: Array = listed[3] if listed[3] is Array else [0.0, listed[3], 0.0]
	var angles: Vector3 = Vector3(turn[0], turn[1], turn[2]) * PI / 180.0

	return Transform3D(
		Basis.from_euler(angles).scaled(Vector3.ONE * listed[4]),
		Vector3(listed[2][0], listed[2][1], listed[2][2])
	)


## A água parada do canal, rasa, por cima do piso de cada trecho dele: só se vê, não molha.
func _flood(room: Dictionary) -> void:
	for rect: Rect2i in room["at"]:
		var shown: MeshInstance3D = MeshInstance3D.new()
		var sheet: PlaneMesh = PlaneMesh.new()
		var middle: Vector2 = Rect2(rect).get_center() * KeepPlan.TILE

		sheet.size = Vector2(rect.size) * KeepPlan.TILE - Vector2.ONE * FLOOD_MARGIN
		sheet.material = DungeonSurfaces.of("sewage")
		shown.mesh = sheet
		shown.position = Vector3(middle.x, room["level"] * KeepPlan.LEVEL + FLOOD_DEPTH, middle.y)
		shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_region(room["region"]).add_child(shown)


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
	_fill(chest, plan.data["loot"][listed[0]])

	if JEWEL_BY_ROOM.has(listed[0]):
		chest.loot[JEWEL_BY_ROOM[listed[0]]] = 1

	_region(room["region"]).add_child(chest, true)
	chests.append(chest)


## O que o baú da sala guarda: {"coins": n, item: quantos} (tools_src/keep_plan/veste.py, LOOT).
static func _fill(chest: DungeonChest, loot: Dictionary) -> void:
	chest.coins = loot.get("coins", 0)
	chest.loot = {}

	for item: String in loot:
		if item != "coins":
			chest.loot[StringName(item)] = int(loot[item])


## O estrado do poço, à espera na parada do meio, onde o herói chega primeiro; a alavanca de chamar
## fica no quadrado a oeste do poço, em cada andar.
func _add_lift() -> void:
	var shaft: Dictionary = plan.room_named("Lift shaft")

	if shaft.is_empty():
		return

	var at: Rect2i = shaft["at"][0]
	var middle: Vector2 = Rect2(at).get_center() * KeepPlan.TILE
	var stops: Array = plan.data["lift"]["stops"].map(plan.room_named).filter(
		func(room: Dictionary) -> bool: return not room.is_empty()
	)
	var heights: PackedFloat32Array = PackedFloat32Array(
		stops.map(func(room: Dictionary) -> float: return room["level"] * KeepPlan.LEVEL)
	)
	var width: float = at.size.x * KeepPlan.TILE

	lift = DungeonLift.make(
		_kit, width, heights, Vector3(-width * 0.5 - LIFT_LEVER.x, 0.0, LIFT_LEVER.y), 1
	)
	lift.position = Vector3(middle.x, 0.0, middle.y)
	_region(shaft["region"]).add_child(lift)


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
	throne.mesh = chilled(_kit.mesh_of("keep_throne"))
	throne.position = spot + Vector3(0.0, THRONE_RISE, THRONE_BACK)
	throne.basis = KeepRooms.turn_to(Vector2(0.0, signf(door.z * 0.5 - cell.z))).scaled(
		Vector3.ONE * THRONE_SCALE
	)
	_region("H").add_child(throne)

	DungeonGate.add_solids(
		_region("H").get_node(^"Solid"),
		_kit.shapes_of("keep_throne").map(
			func(solid: Array) -> Array: return [solid[0], throne.transform * solid[1]]
		)
	)
	_region("H").add_child(_moonbeam(throne.position))
	_region("H").add_child(_halo(throne.position))


static func _halo(target: Vector3) -> OmniLight3D:
	var light: OmniLight3D = OmniLight3D.new()

	light.position = target + HALO_FROM
	light.light_color = MOONBEAM_COLOR
	light.light_energy = HALO_ENERGY
	light.omni_range = HALO_REACH

	return _dim_far(light)


static func _moonbeam(target: Vector3) -> SpotLight3D:
	var light: SpotLight3D = SpotLight3D.new()

	light.look_at_from_position(target + MOONBEAM_FROM, target)
	light.light_color = MOONBEAM_COLOR
	light.light_energy = MOONBEAM_ENERGY
	light.spot_range = MOONBEAM_FROM.length() * 1.5
	light.spot_angle = MOONBEAM_ANGLE
	light.shadow_enabled = true

	return _dim_far(light)


static func _dim_far(light: Light3D) -> Light3D:
	light.distance_fade_enabled = true
	light.distance_fade_begin = THRONE_LIGHT_RANGE.x
	light.distance_fade_shadow = THRONE_LIGHT_RANGE.x
	light.distance_fade_length = THRONE_LIGHT_RANGE.y

	return light
