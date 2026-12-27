extends SceneTree
## Makes the splinter of rock that the blasts throw (art/vfx/debris/rock_chunk.tres): a ball chopped
## flat by a few planes, one unit on its longest side, with hard edges and the stone part of the
## boulder's own texture on every face. 80 triangles.
## Usage: godot --headless --path . -s tools_src/build_rock_chunk.gd

const OUT: String = "res://art/vfx/debris/rock_chunk.tres"
const SEED: int = 11
const CUTS: int = 9
## How deep the planes chop, in radii of the ball.
const CUT_DEPTH: Vector2 = Vector2(0.5, 0.82)
const STRETCH: Vector3 = Vector3(1.0, 0.72, 0.84)
## The boulder's texture has moss under this height: the splinter came from inside the rock.
const STONE_SHARE: float = 0.74
## Part of the texture that one face of the splinter shows.
const FACE_SHARE: float = 0.3


func _initialize() -> void:
	var corners: Array[Vector3] = _chopped(_ball())
	var box: AABB = AABB(corners[0], Vector3.ZERO)
	var tool: SurfaceTool = SurfaceTool.new()

	for corner in corners:
		box = box.expand(corner)

	tool.begin(Mesh.PRIMITIVE_TRIANGLES)

	for face in range(0, corners.size(), 3):
		_add_face(tool, corners.slice(face, face + 3), box)

	tool.index()
	print("rock chunk: ", error_string(ResourceSaver.save(tool.commit(), OUT)))
	quit()


## The triangles of an icosahedron, each split in four and blown out to a ball.
func _ball() -> Array[Vector3]:
	var sphere: Array[Vector3] = []
	var tall: float = (1.0 + sqrt(5.0)) * 0.5
	var tips: Array[Vector3] = []
	var edge: float = 2.0

	for first: float in [-1.0, 1.0]:
		for second: float in [-tall, tall]:
			(
				tips
				. append_array(
					[
						Vector3(first, second, 0.0),
						Vector3(0.0, first, second),
						Vector3(second, 0.0, first),
					]
				)
			)

	for triple in _faces_of(tips, edge):
		var a: Vector3 = triple[0]
		var b: Vector3 = triple[1]
		var c: Vector3 = triple[2]
		var middles: Array[Vector3] = [(a + b) * 0.5, (b + c) * 0.5, (c + a) * 0.5]

		sphere.append_array([a, middles[0], middles[2], middles[0], b, middles[1]])
		sphere.append_array([middles[2], middles[1], c, middles[0], middles[1], middles[2]])

	for index in sphere.size():
		sphere[index] = sphere[index].normalized()

	return sphere


## Every three tips one edge apart, wound clockwise seen from outside (Godot's front).
func _faces_of(tips: Array[Vector3], edge: float) -> Array[PackedVector3Array]:
	var faces: Array[PackedVector3Array] = []

	for code in tips.size() ** 3:
		var a: int = code % tips.size()
		var b: int = code / tips.size() % tips.size()
		var c: int = code / tips.size() ** 2
		var is_face: bool = (
			a < b
			and b < c
			and is_equal_approx(tips[a].distance_to(tips[b]), edge)
			and is_equal_approx(tips[b].distance_to(tips[c]), edge)
			and is_equal_approx(tips[c].distance_to(tips[a]), edge)
		)

		if is_face:
			faces.append(_wound(tips[a], tips[b], tips[c]))

	return faces


func _wound(a: Vector3, b: Vector3, c: Vector3) -> PackedVector3Array:
	var is_outward: bool = (c - a).cross(b - a).dot(a + b + c) > 0.0

	return PackedVector3Array([a, b, c] if is_outward else [a, c, b])


func _chopped(ball: Array[Vector3]) -> Array[Vector3]:
	var random: RandomNumberGenerator = RandomNumberGenerator.new()

	random.seed = SEED

	for _cut in CUTS:
		var way: Vector3 = Vector3(random.randfn(), random.randfn(), random.randfn()).normalized()
		var depth: float = random.randf_range(CUT_DEPTH.x, CUT_DEPTH.y)

		for index in ball.size():
			ball[index] -= way * maxf(ball[index].dot(way) - depth, 0.0)

	for index in ball.size():
		ball[index] *= STRETCH

	return ball


func _add_face(tool: SurfaceTool, corners: Array[Vector3], box: AABB) -> void:
	var size: float = box.get_longest_axis_size()
	var normal: Vector3 = (corners[2] - corners[0]).cross(corners[1] - corners[0]).normalized()
	var side: Vector3 = normal.abs()
	var axis: int = side.max_axis_index()

	if normal.is_zero_approx():
		return

	for corner in corners:
		var point: Vector3 = (corner - box.get_center()) / size
		var flat: Vector2 = Vector2(point[(axis + 1) % 3], point[(axis + 2) % 3])
		var spot: Vector2 = flat * FACE_SHARE + Vector2(0.2 + 0.3 * axis, STONE_SHARE * 0.5)

		tool.set_normal(normal)
		tool.set_uv(spot)
		tool.add_vertex(point)
