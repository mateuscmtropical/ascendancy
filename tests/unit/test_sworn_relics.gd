extends GutTest
## As peças dos juramentados nos salões (sworn_kit, HallsDressing). O dono: "algumas coisas ainda
## tem o 3D ruim de dentro da dungeon": o colosso era de tijolo, o morto do túmulo, de caixas, e as
## armas do armeiro pareciam remos.

const KIT: String = "res://art/dungeons/sworn_kit.glb"
const OF_BOXES: Array[String] = [
	"weapon_rack",
	"oath_shields",
	"oath_colossus",
	"oath_tomb_box",
	"oath_tomb_lid",
	"oath_tomb_empty"
]
const TOMB: String = "sworn_tomb"
const LID: String = "sworn_effigy"
const LID_HEIGHT: float = 0.95
const NEAR: float = 0.01
## Triângulos do que foi esculpido do corpo de uma armadura, sem pesar mais que duas.
const DETAIL: Vector2 = Vector2(15000.0, 50000.0)
const CARVED: Array[String] = ["sworn_colossus", "sworn_effigy", "sworn_tomb_empty"]
const IN_THE_WAY: Array[String] = ["sworn_colossus", TOMB, "sworn_tomb_empty", "sworn_rack"]
## Peça -> modelo de arma que está nela -> superfície dele que se confere.
const ARMS: Dictionary[String, Dictionary] = {
	"sworn_rack": {"res://art/weapons/espada_longa.glb": "M_TownMetal"},
	"sworn_shields": {"res://art/weapons/escudo_do_juramento.glb": "M_ShieldFace"},
}
const COLOSSUS_TALL: Vector2 = Vector2(5.5, 7.5)
## Um escudo da parede tem ao menos isto de altura; espaço maior que ROW_GAP separa as fileiras.
const SHIELD_TALL: float = 1.0
const ROW_GAP: float = 0.05
const TOMB_HALF: Vector2 = Vector2(0.62, 1.25)
const AWAY: float = 3.0
## Até onde a vista entra na parede de um túmulo antes de dar nela: os arcos são rasos.
const WALL_DEEP: float = 0.16
const SIDES: int = 4
## Quanto para o lado e a que altura se olha cada parede.
const GLANCES: Array[Vector2] = [Vector2(-0.34, 0.3), Vector2(0.06, 0.45), Vector2(0.4, 0.66)]


func test_nothing_made_of_boxes_is_left_in_the_halls() -> void:
	var placed: Array = _placed()

	assert_eq(placed.filter(func(prop: Array) -> bool: return prop[0] in OF_BOXES), [])

	for piece in _kit_pieces():
		assert_true(placed.any(func(prop: Array) -> bool: return prop[0] == piece), piece)


func test_the_figures_are_carved_from_a_whole_armour() -> void:
	var kit: DungeonKit = DungeonKit.of(KIT)

	for piece in CARVED:
		assert_between(float(_triangles(kit.mesh_of(piece))), DETAIL.x, DETAIL.y, piece)

	assert_between(
		kit.mesh_of("sworn_colossus").get_aabb().end.y, COLOSSUS_TALL.x, COLOSSUS_TALL.y, "altura"
	)


func test_the_arms_on_the_walls_look_like_the_ones_of_the_game() -> void:
	var kit: DungeonKit = DungeonKit.of(KIT)

	for piece: String in ARMS:
		for model: String in ARMS[piece]:
			var slot: String = ARMS[piece][model]
			var theirs: BaseMaterial3D = _material(_mesh_of(model), slot)
			var ours: BaseMaterial3D = _material(kit.mesh_of(piece), slot)

			assert_not_null(ours, piece)
			assert_eq(ours.albedo_texture, theirs.albedo_texture, piece)
			assert_eq(ours.metallic, theirs.metallic, piece)
			assert_true(ours.vertex_color_use_as_albedo, "o tempo escurece a arma")


## Da porta do salão, a 20 m, duas fileiras de escudos pequenos liam como rabiscos vermelhos.
func test_the_shields_on_the_wall_are_told_from_the_door() -> void:
	var heights: PackedFloat32Array = _heights_of("sworn_shields", "M_ShieldFace")
	var foot: float = heights[0]
	var tallest: float = 0.0

	for index in range(1, heights.size()):
		if heights[index] - heights[index - 1] > ROW_GAP:
			foot = heights[index]

		tallest = maxf(tallest, heights[index] - foot)

	assert_gt(tallest, SHIELD_TALL)


func test_what_stands_in_the_way_stops_who_walks() -> void:
	var kit: DungeonKit = DungeonKit.of(KIT)

	for piece in IN_THE_WAY:
		assert_gt(kit.shapes_of(piece).size(), 0, piece)


func test_from_outside_nobody_sees_through_the_walls_of_a_tomb() -> void:
	var faces: PackedVector3Array = DungeonKit.of(KIT).mesh_of(TOMB).get_faces()
	var depths: Array = range(SIDES * GLANCES.size()).map(
		func(glance: int) -> float: return _depth_seen(faces, glance)
	)

	assert_lt(depths.max(), WALL_DEEP, "uma parede do avesso mostra o lado de dentro")


func test_each_lid_lies_on_its_tomb() -> void:
	var lids: Array = _placed().filter(func(prop: Array) -> bool: return prop[0] == LID)

	assert_gt(lids.size(), 0)
	assert_eq(lids.filter(_lies_on_nothing), [])


## Quanto a vista entra no túmulo até a primeira face virada para quem olha.
func _depth_seen(faces: PackedVector3Array, glance: int) -> float:
	var turn: Basis = Basis(Vector3.UP, glance % SIDES * PI / 2.0)
	var spot: Vector2 = GLANCES[glance / SIDES]
	var from: Vector3 = turn * Vector3(AWAY + TOMB_HALF[glance % 2], spot.y, spot.x)
	var way: Vector3 = turn * Vector3.LEFT
	var nearest: float = INF

	for first in range(0, faces.size(), 3):
		var side: Plane = Plane(faces[first], faces[first + 1], faces[first + 2])
		var hit: Variant = Geometry3D.ray_intersects_triangle(
			from, way, faces[first], faces[first + 1], faces[first + 2]
		)

		if hit != null and side.normal.dot(way) < 0.0:
			nearest = minf(nearest, from.distance_to(hit))

	return nearest - AWAY


func _lies_on_nothing(lid: Array) -> bool:
	return not _placed().any(
		func(prop: Array) -> bool:
			var apart: Vector3 = lid[1] - prop[1] - Vector3.UP * LID_HEIGHT

			return prop[0] == TOMB and apart.length() < NEAR and is_equal_approx(prop[2], lid[2])
	)


func _placed() -> Array:
	var found: Array = []

	for title in HallsDressing.PROPS:
		found.append_array(HallsDressing.PROPS[title])

	return found


func _kit_pieces() -> Array:
	return DungeonKit.of(KIT)._meshes.keys()


func _mesh_of(model: String) -> Mesh:
	var scene: Node = autofree((load(model) as PackedScene).instantiate())

	return (scene.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh


## A que altura está cada ponto desse material na peça, de baixo para cima.
func _heights_of(piece: String, slot: String) -> PackedFloat32Array:
	var mesh: Mesh = DungeonKit.of(KIT).mesh_of(piece)
	var heights: PackedFloat32Array = []

	for surface in mesh.get_surface_count():
		if mesh.surface_get_material(surface).resource_name == slot:
			var spots: PackedVector3Array = mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]

			heights.append_array(
				Array(spots).map(func(spot: Vector3) -> float: return spot.y) as Array
			)

	heights.sort()

	return heights


func _material(mesh: Mesh, slot: String) -> BaseMaterial3D:
	for surface in mesh.get_surface_count():
		if mesh.surface_get_material(surface).resource_name == slot:
			return mesh.surface_get_material(surface)

	return null


func _triangles(mesh: Mesh) -> int:
	return mesh.get_faces().size() / 3
