class_name BarrowHull
extends RefCounted
## A colisão da Old Barrow: o casco é um casco convexo só, e o convés, a escada, o patamar, a ponte
## do cesto e os parapeitos são caixas. Medidas iguais às do modelo (tools_src/build_old_barrow.py).

const DECK_Y: float = 17.0
const DECK_HALF: Vector2 = Vector2(5.6, 7.0)
const LANDING_Y: float = 13.2
const PERCH_Y: float = 16.0
const THICK: float = 0.4
const RAIL_HEIGHT: float = 1.0
const RAIL_THICK: float = 0.12
## A camada dos moradores: o herói bate nela, a câmera não.
const RAIL_LAYER: int = 4
const STAIR_WIDTH: float = 2.1
const RAMP_WIDTH: float = 1.9
## Quanto o pé da escada entra por baixo do piso seguinte: rente a ele, a quina prende o herói.
const STAIR_TUCK: float = 1.2
## Meio do chão (x, y do topo, z) e tamanho (x, z). A beira para de frente para a escada um palmo
## antes do topo dela: passando dali, vira um degrau que prende o herói.
const FLOORS: Array[Array] = [
	[Vector3(0.0, DECK_Y, 0.0), Vector2(11.0, 9.6)],
	[Vector3(0.0, DECK_Y, 0.0), Vector2(8.0, 13.3)],
	[Vector3(1.8, LANDING_Y, -12.93), Vector2(9.6, 1.9)],
	[Vector3(5.2, LANDING_Y, -16.35), Vector2(1.4, 5.1)],
	[Vector3(0.0, PERCH_Y, 9.95), Vector2(3.8, 2.9)],
]
## Escadas: topo e pé.
const FLIGHTS: Array[Array] = [
	[Vector3(0.0, DECK_Y, -6.7), Vector3(0.0, LANDING_Y, -12.0)],
	[Vector3(0.0, LANDING_Y, -13.9), Vector3(0.0, 9.3, -19.1)],
	[Vector3(0.0, DECK_Y, 6.7), Vector3(0.0, PERCH_Y, 8.6)],
]
## Parapeitos, de ponta a ponta no nível do chão deles.
const RAILS: Array[Array] = [
	[Vector3(-5.5, DECK_Y, -4.0), Vector3(-5.5, DECK_Y, 4.0)],
	[Vector3(5.5, DECK_Y, -4.0), Vector3(5.5, DECK_Y, 4.0)],
	[Vector3(-5.5, DECK_Y, 4.0), Vector3(-3.6, DECK_Y, 6.3)],
	[Vector3(-3.6, DECK_Y, 6.3), Vector3(-1.2, DECK_Y, 6.9)],
	[Vector3(5.5, DECK_Y, 4.0), Vector3(3.6, DECK_Y, 6.3)],
	[Vector3(3.6, DECK_Y, 6.3), Vector3(1.2, DECK_Y, 6.9)],
	[Vector3(-5.5, DECK_Y, -4.0), Vector3(-3.6, DECK_Y, -6.3)],
	[Vector3(-3.6, DECK_Y, -6.3), Vector3(-1.2, DECK_Y, -6.9)],
	[Vector3(5.5, DECK_Y, -4.0), Vector3(3.6, DECK_Y, -6.3)],
	[Vector3(3.6, DECK_Y, -6.3), Vector3(1.2, DECK_Y, -6.9)],
	[Vector3(-3.0, LANDING_Y, -12.0), Vector3(-3.0, LANDING_Y, -14.0)],
	[Vector3(-3.0, LANDING_Y, -14.0), Vector3(-1.3, LANDING_Y, -14.0)],
	[Vector3(1.3, LANDING_Y, -14.0), Vector3(4.5, LANDING_Y, -14.0)],
	[Vector3(5.9, LANDING_Y, -14.0), Vector3(6.6, LANDING_Y, -14.0)],
	[Vector3(6.6, LANDING_Y, -14.0), Vector3(6.6, LANDING_Y, -12.0)],
	[Vector3(4.55, LANDING_Y, -14.1), Vector3(4.55, LANDING_Y, -18.7)],
	[Vector3(5.85, LANDING_Y, -14.1), Vector3(5.85, LANDING_Y, -18.7)],
	[Vector3(-1.9, PERCH_Y, 8.6), Vector3(-1.9, PERCH_Y, 11.3)],
	[Vector3(-1.9, PERCH_Y, 11.4), Vector3(1.9, PERCH_Y, 11.4)],
	[Vector3(1.9, PERCH_Y, 8.6), Vector3(1.9, PERCH_Y, 11.3)],
]


static func shape(hull: AnimatableBody3D) -> void:
	for shell_part in _shell_convex_parts():
		hull.add_child(shell_part)
	hull.add_child(_convex("belly"))

	for floor_part in FLOORS:
		var size: Vector2 = floor_part[1]

		hull.add_child(
			_box(
				Transform3D(Basis.IDENTITY, floor_part[0] + Vector3.DOWN * THICK * 0.5),
				Vector3(size.x, THICK, size.y)
			)
		)

	for stair in FLIGHTS:
		var down: Vector3 = (stair[1] as Vector3) - stair[0]

		hull.add_child(_slope(stair[0], stair[1] + down.normalized() * STAIR_TUCK, STAIR_WIDTH))

	hull.add_child(_rails())


## Os parapeitos seguram quem anda, mas não a câmera, que passa por cima deles.
static func _rails() -> AnimatableBody3D:
	var fence: AnimatableBody3D = AnimatableBody3D.new()

	fence.name = "Rails"
	fence.sync_to_physics = false
	fence.collision_layer = RAIL_LAYER

	for rail in RAILS:
		fence.add_child(_rail(rail[0], rail[1]))

	for stair in FLIGHTS:
		_fence_stair(fence, stair[0], stair[1])

	return fence


static func _fence_stair(fence: Node3D, top: Vector3, foot: Vector3) -> void:
	var aside: Vector3 = Vector3.RIGHT * (STAIR_WIDTH + RAIL_THICK) * 0.5

	fence.add_child(_rail(top + aside, foot + aside))
	fence.add_child(_rail(top - aside, foot - aside))


## A rampa da cauda, do pé da escada até um pouco dentro do chão com ela deitada (drop de altura).
static func ramp(top: Vector3, slope: float, drop: float) -> CollisionShape3D:
	var fall: float = top.y - drop + 0.3
	var foot: Vector3 = top + Vector3(0.0, -fall, -fall / tan(slope))

	return _slope(top, foot, RAMP_WIDTH)


## O tornozelo e a canela, para ninguém atravessar a pata plantada.
static func pillar() -> CollisionShape3D:
	var found: CollisionShape3D = CollisionShape3D.new()
	var cylinder: CylinderShape3D = CylinderShape3D.new()

	cylinder.radius = 1.6
	cylinder.height = 4.0
	found.shape = cylinder
	found.position = Vector3(0.0, 2.0 - BarrowGait.ANKLE_HEIGHT, 0.0)

	return found


## Altura do piso em que se anda em cima dela, no ponto z do tronco (cauda, escadas e convés).
static func walk_height(z: float) -> float:
	for stair in FLIGHTS:
		var top: Vector3 = stair[0]
		var foot: Vector3 = stair[1]
		var share: float = (z - top.z) / (foot.z - top.z)

		if share >= 0.0 and share <= 1.0:
			return lerpf(top.y, foot.y, share)

	if z < FLIGHTS[1][1].z:
		return FLIGHTS[1][1].y + (z - FLIGHTS[1][1].z) * tan(BarrowBody.TAIL_DROOP)

	if z > FLIGHTS[2][1].z:
		return PERCH_Y

	return DECK_Y if z > FLIGHTS[0][0].z else LANDING_Y


## O casco dividido no encontro do patamar (z = -11.85), cada metade aparada abaixo de um plano
## único (patamar atrás, plano da escada à frente) para o envoltório convexo nunca atravessar o
## piso nem os degraus.
static func _shell_convex_parts() -> Array[CollisionShape3D]:
	var scene: Node = (load(BarrowBody.PART_PATH % "shell") as PackedScene).instantiate()
	var mesh_node: MeshInstance3D = scene.find_children("*", "MeshInstance3D", true, false)[0]
	var front_points: PackedVector3Array = PackedVector3Array()
	var rear_points: PackedVector3Array = PackedVector3Array()
	var split_z: float = -11.85
	var slope: float = (DECK_Y - LANDING_Y) / (-6.7 - split_z)
	var parts: Array[CollisionShape3D] = []

	for surface in mesh_node.mesh.get_surface_count():
		var verts: PackedVector3Array = mesh_node.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]

		for v in verts:
			if v.z >= split_z:
				var stair_plane: float = LANDING_Y - 0.2 + slope * (v.z - split_z)

				front_points.append(Vector3(v.x, minf(v.y, stair_plane), v.z))
			if v.z <= split_z + 0.2:
				rear_points.append(Vector3(v.x, minf(v.y, LANDING_Y - 0.2), v.z))

	scene.free()

	for cloud: PackedVector3Array in [front_points, rear_points]:
		var found: CollisionShape3D = CollisionShape3D.new()
		var temp: ArrayMesh = ArrayMesh.new()
		var arrays: Array = []

		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = cloud
		temp.add_surface_from_arrays(Mesh.PRIMITIVE_POINTS, arrays)
		# simplify=false: PRIMITIVE_POINTS não tem triângulos para simplificar a malha antes do casco.
		found.shape = temp.create_convex_shape(true, false)
		parts.append(found)

	return parts


static func _convex(part_name: String) -> CollisionShape3D:
	var found: CollisionShape3D = CollisionShape3D.new()
	var scene: Node = (load(BarrowBody.PART_PATH % part_name) as PackedScene).instantiate()
	var mesh: MeshInstance3D = scene.find_children("*", "MeshInstance3D", true, false)[0]

	found.shape = mesh.mesh.create_convex_shape(true, true)
	scene.free()

	return found


static func _slope(top: Vector3, foot: Vector3, width: float) -> CollisionShape3D:
	var basis: Basis = Basis.looking_at(foot - top, Vector3.UP)
	var middle: Vector3 = (top + foot) * 0.5 - basis.y * THICK * 0.5

	return _box(Transform3D(basis, middle), Vector3(width, THICK, top.distance_to(foot)))


static func _rail(from: Vector3, to: Vector3) -> CollisionShape3D:
	var basis: Basis = Basis.looking_at(to - from, Vector3.UP)
	var middle: Vector3 = (from + to) * 0.5 + Vector3.UP * RAIL_HEIGHT * 0.5

	return _box(Transform3D(basis, middle), Vector3(RAIL_THICK, RAIL_HEIGHT, from.distance_to(to)))


static func _box(at: Transform3D, size: Vector3) -> CollisionShape3D:
	var found: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()

	box.size = size
	found.shape = box
	found.transform = at

	return found
