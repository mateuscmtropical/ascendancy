extends GutTest
## Os portões da avenida: os dois arcos deixam passar o jogador, a montaria e a carroça, nada do que
## fica na beira da estrada invade a pista, e o muro tem o acabamento em volta da vila inteira.

const HUB_SCENE: PackedScene = preload("res://features/hub/hub.tscn")
const AVENUE_Z: float = -57.0
## Do meio da avenida ao meio de cada arco.
const LANE_OFFSET: float = 4.9
## Montado na Mula cabe até aqui (comprimento, altura, largura); a pé, isto.
const RIDER: Vector3 = Vector3(2.4, 3.6, 5.0)
const WALKER: Vector3 = Vector3(0.6, 1.8, 0.6)
## De onde o corpo sai, dentro da vila, e quanto anda: atravessa o portão e pisa na estrada.
const START_X: float = 99.5
const WALK_LENGTH: float = 9.0
const GROUND_CLEARANCE: float = 0.35
## Área de textura por metro quadrado: o ladrilho maior do muro (2,4 m) dá 0,17.
const LEAST_UV_DENSITY: float = 0.1

var _hub: Node3D


func before_all() -> void:
	_hub = HUB_SCENE.instantiate()
	add_child(_hub)
	await wait_physics_frames(2)


func after_all() -> void:
	_hub.free()


func test_a_rider_goes_out_through_both_arches_of_both_gates() -> void:
	for lane in [
		Vector2(-1.0, AVENUE_Z - LANE_OFFSET),
		Vector2(-1.0, AVENUE_Z + LANE_OFFSET),
		Vector2(1.0, AVENUE_Z - LANE_OFFSET),
		Vector2(1.0, AVENUE_Z + LANE_OFFSET),
	]:
		var stopper: String = await _stopper_on_the_way_out(lane.x, lane.y, RIDER)

		assert_eq(stopper, "", "arco livre em z = %s" % lane.y)


func test_the_gate_piers_stop_whoever_walks_into_them() -> void:
	for side in [-1.0, 1.0]:
		var stopper: String = await _stopper_on_the_way_out(side, AVENUE_Z, WALKER)

		assert_string_contains(stopper, "MiddlePier")


func test_nothing_at_the_roadside_stands_on_the_road() -> void:
	var road_map: WildsRoadMap = WildsClearing.hub_default().road_map
	var gates: Node3D = _hub.get_node("TownGates")
	var roadside: Array = gates.get_children().filter(
		func(piece: Node3D) -> bool: return absf(piece.global_position.x) > 104.0
	)

	assert_gt(roadside.size(), 5)

	for piece: Node3D in roadside:
		var spot: Vector3 = piece.global_position

		assert_gt(road_map.spot_at(spot.x, spot.z).x, 0.8, "%s fora da pista" % piece.name)


func test_the_wall_dressing_goes_all_around_the_town() -> void:
	var dressing: Node3D = _hub.get_node("TownGates/WallDressing")
	var tiles: Array = dressing.find_children("*GateRoof*", "MeshInstance3D", true, false)
	var around: AABB = (
		tiles
		. map(func(mesh: MeshInstance3D) -> AABB: return mesh.global_transform * mesh.get_aabb())
		. reduce(func(sum: AABB, part: AABB) -> AABB: return sum.merge(part))
	)

	assert_eq(tiles.size(), 7, "um telhadinho por trecho de muro")
	assert_almost_eq(around.size.x, 206.4, 2.0)
	assert_almost_eq(around.size.z, 186.4, 2.0)


## Textura esticada em listras = triângulo grande que quase não ocupa área na textura.
func test_no_stretched_texture_on_the_wall_dressing() -> void:
	for mesh: MeshInstance3D in _hub.get_node("TownGates").find_children(
		"Wall*", "MeshInstance3D", true, false
	):
		var surface: Array = mesh.mesh.surface_get_arrays(0)
		var stretched: int = _stretched_triangles(
			surface[Mesh.ARRAY_VERTEX], surface[Mesh.ARRAY_TEX_UV], surface[Mesh.ARRAY_INDEX]
		)

		assert_eq(stretched, 0, "%s sem textura esticada" % mesh.name)


func _stretched_triangles(
	points: PackedVector3Array, uvs: PackedVector2Array, indices: PackedInt32Array
) -> int:
	var stretched: int = 0

	for first in range(0, indices.size(), 3):
		var a: int = indices[first]
		var b: int = indices[first + 1]
		var c: int = indices[first + 2]
		var area: float = (points[b] - points[a]).cross(points[c] - points[a]).length()
		var uv_area: float = absf((uvs[b] - uvs[a]).cross(uvs[c] - uvs[a]))

		if area > 0.1 and uv_area / area < LEAST_UV_DENSITY:
			stretched += 1

	return stretched


## O que para um corpo desse tamanho que sai da vila em linha reta por z (side: -1 oeste, 1 leste);
## vazio quando ele passa.
func _stopper_on_the_way_out(side: float, z: float, size: Vector3) -> String:
	var body: CharacterBody3D = CharacterBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	var height: float = WildsClearing.HUB_GROUND_HEIGHT + GROUND_CLEARANCE + size.y / 2.0
	var hit: KinematicCollision3D

	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.position = Vector3(side * START_X, height, z)
	_hub.add_child(body)
	await wait_physics_frames(2)
	hit = body.move_and_collide(Vector3(side * WALK_LENGTH, 0.0, 0.0))
	body.queue_free()

	return "" if hit == null else str((hit.get_collider() as Node).get_path())
