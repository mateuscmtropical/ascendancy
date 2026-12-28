class_name BowShape
## The shape of the spirit bow and of its arrows (SpiritBow, MagicArrow), built once and shared: a
## carved bow of dark bronze from the grip to the middle of the limbs, and crystallised lightning
## that breaks out of it in thorns, taller than half of who holds it. +Y is up the bow, -Z is where
## it shoots. The thorns point ahead and to both sides: from behind, where the camera is, a bow is
## only a line, and they are what draws it. Drawn here, taken from no other game.

## Half the bow (m), how far the tips lie behind the grip and how far forward they curl again.
const LIMB_METRES: float = 1.06
const BELLY_METRES: float = 0.3
const CURL_METRES: float = 0.16
const GRIP_METRES: float = 0.06
## Where the string rests, behind the grip.
const REST_METRES: float = BELLY_METRES - CURL_METRES
const LIMB_STEPS: int = 18
## Half the width and half the depth of the crystal of a limb, at the grip and at the tip.
const LIMB_WIDE: Vector2 = Vector2(0.036, 0.006)
const LIMB_DEEP: Vector2 = Vector2(0.052, 0.008)
## The kinks of a bolt: how far (m) the limb leaves its line, one way and the other.
const KINK: float = 0.02
## The thorns of a limb and their length near the grip and near the tip (m).
const THORNS: int = 17
const THORN_METRES: Vector2 = Vector2(0.34, 0.13)
const THORN_WIDE: float = 0.024
## The ways they grow, one after the other, round the limb (rad from straight ahead): ahead, to a
## side, ahead, to the other side.
const THORN_TURNS: PackedFloat32Array = [0.0, 1.15, -0.45, -1.2, 0.5, 1.75, -0.1, -1.8]
## How much of the limb is bronze, and its half width and depth at the grip.
const METAL_SHARE: float = 0.5
const METAL_THICK: Vector2 = Vector2(0.026, 0.034)
const BRONZE: Color = Color(0.2, 0.125, 0.075)
const GOLD: Color = Color(0.85, 0.58, 0.24)
const SEED: int = 23
const ARROW_METRES: float = 0.95

static var _energy: ArrayMesh
static var _metal: ArrayMesh
static var _arrow: ArrayMesh
static var _tail: ArrayMesh


## The middle of the limb of that side (1 up, -1 down), from the grip (0) to the tip (1).
static func spine(share: float, side: float) -> Vector3:
	return Vector3(
		0.0,
		side * lerpf(GRIP_METRES, LIMB_METRES, share),
		BELLY_METRES * pow(share, 1.7) - CURL_METRES * smoothstep(0.68, 1.0, share)
	)


## Points all along both limbs, for what jumps off them.
static func points() -> PackedVector3Array:
	var found: PackedVector3Array = []

	for step in 40:
		found.append(spine(step / 39.0, 1.0))
		found.append(spine(step / 39.0, -1.0))

	return found


static func energy() -> ArrayMesh:
	var builder: SurfaceTool
	var random: RandomNumberGenerator = RandomNumberGenerator.new()

	if _energy != null:
		return _energy

	random.seed = SEED
	builder = _begin()

	for side: float in [1.0, -1.0]:
		_grow_limb(builder, side, random)

	_energy = _finish(builder)

	return _energy


static func _grow_limb(builder: SurfaceTool, side: float, random: RandomNumberGenerator) -> void:
	var line: PackedVector3Array = []
	var thickness: PackedVector2Array = []

	for step in LIMB_STEPS + 1:
		var share: float = float(step) / LIMB_STEPS
		var kink: float = (KINK if step % 2 == 0 else -KINK) * sin(share * PI)
		var swell: float = 1.35 if step % 3 == 1 else 0.85

		line.append(spine(share, side) + Vector3(kink * 0.8, 0.0, -kink))
		thickness.append(
			(
				Vector2(
					lerpf(LIMB_WIDE.x, LIMB_WIDE.y, share),
					lerpf(LIMB_DEEP.x, LIMB_DEEP.y, pow(share, 0.8))
				)
				* swell
			)
		)

	sweep(builder, line, thickness, Vector2(0.0, 1.0))

	for index in THORNS:
		var share: float = lerpf(0.08, 0.95, (index + random.randf_range(0.0, 0.7)) / THORNS)
		var turn: float = THORN_TURNS[index % THORN_TURNS.size()] + random.randf_range(-0.2, 0.2)
		var length: float = (
			lerpf(THORN_METRES.x, THORN_METRES.y, share) * random.randf_range(0.55, 1.2)
		)
		var root: Vector3 = spine(share, side)
		var way: Vector3 = Vector3(sin(turn), side * 0.85, -cos(turn)).normalized()
		var elbow: Vector3 = root + way * length * 0.45 + Vector3.UP * side * length * 0.08
		var wide: float = THORN_WIDE * lerpf(1.1, 0.6, share)

		sweep(
			builder,
			PackedVector3Array(
				[root - way * 0.03, elbow, root + (way + Vector3.UP * side * 0.5) * length]
			),
			PackedVector2Array(
				[Vector2(wide, wide * 1.3), Vector2(wide * 0.8, wide), Vector2(0.0006, 0.0006)]
			),
			Vector2(share, minf(share + 0.1, 1.0)),
			true
		)


## The carved part: a grip bound with cord, a collar at each end of it and two arms that open like
## leaves along the first half of the limbs.
static func metal() -> ArrayMesh:
	var builder: SurfaceTool

	if _metal != null:
		return _metal

	builder = _begin()
	builder.set_color(BRONZE)
	_bind_grip(builder)

	for side: float in [1.0, -1.0]:
		var line: PackedVector3Array = []
		var thickness: PackedVector2Array = []

		for step in 11:
			var share: float = step / 10.0
			# Three swellings, each smaller than the one before, as a stalk with its knots.
			var knot: float = 1.0 + 0.55 * pow(absf(cos(share * PI * 3.0)), 6.0)

			line.append(spine(share * METAL_SHARE, side) + Vector3(0.0, 0.0, 0.018))
			thickness.append(METAL_THICK * lerpf(1.0, 0.16, share) * knot)

		_paint_sweep(builder, line, thickness, BRONZE)
		_add_leaves(builder, side)
		_add_ring(builder, spine(0.03, side), 0.05, 0.016)
		_add_ring(builder, spine(METAL_SHARE * 0.34, side), 0.04, 0.012)
		_add_ring(builder, spine(METAL_SHARE * 0.67, side), 0.032, 0.01)

	_metal = _finish(builder)

	return _metal


static func _bind_grip(builder: SurfaceTool) -> void:
	var line: PackedVector3Array = []
	var thickness: PackedVector2Array = []

	for step in 13:
		var share: float = step / 12.0
		var cord: float = 0.0028 if step % 2 == 0 else 0.0

		line.append(Vector3(0.0, lerpf(-GRIP_METRES, GRIP_METRES, share), 0.004))
		thickness.append(Vector2(0.017, 0.022) + Vector2.ONE * cord)

	_paint_sweep(builder, line, thickness, BRONZE * 0.55)


## Two gold blades that curl off the limb, ahead and to each side.
static func _add_leaves(builder: SurfaceTool, side: float) -> void:
	for wing: float in [-1.0, 1.0]:
		for place: float in [0.05, 0.24]:
			var root: Vector3 = spine(place, side)
			var length: float = 0.24 - place * 0.35

			_paint_sweep(
				builder,
				PackedVector3Array(
					[
						root,
						root + Vector3(wing * 0.055, side * length * 0.35, -0.05),
						root + Vector3(wing * 0.085, side * length * 0.75, -0.055),
						root + Vector3(wing * 0.06, side * length * 1.1, -0.02),
					]
				),
				PackedVector2Array(
					[
						Vector2(0.012, 0.014),
						Vector2(0.008, 0.02),
						Vector2(0.005, 0.013),
						Vector2(0.0006, 0.0006),
					]
				),
				GOLD
			)


static func _add_ring(builder: SurfaceTool, middle: Vector3, radius: float, height: float) -> void:
	_paint_sweep(
		builder,
		PackedVector3Array(
			[
				middle - Vector3.UP * height,
				middle - Vector3.UP * height * 0.4,
				middle + Vector3.UP * height * 0.4,
				middle + Vector3.UP * height,
			]
		),
		PackedVector2Array(
			[
				Vector2.ONE * radius * 0.6,
				Vector2.ONE * radius,
				Vector2.ONE * radius,
				Vector2.ONE * radius * 0.6,
			]
		),
		GOLD
	)


## Its point at the origin, the shaft behind it (+Z): a long head of three barbs, a kinked shaft
## and swept feathers. UV.y from the nock (0) to the point (1).
static func arrow() -> ArrayMesh:
	var builder: SurfaceTool
	var tail: Vector3 = Vector3.BACK * ARROW_METRES
	var shaft: PackedVector3Array = [tail]
	var thickness: PackedVector2Array = [Vector2(0.007, 0.007)]

	if _arrow != null:
		return _arrow

	for step in range(1, 6):
		var kink: float = 0.007 if step % 2 == 0 else -0.007

		shaft.append(Vector3(0.0, kink, lerpf(ARROW_METRES, 0.26, step / 5.0)))
		thickness.append(Vector2(0.01, 0.01))

	shaft.append_array([Vector3.BACK * 0.22, Vector3.BACK * 0.14, Vector3.ZERO])
	thickness.append_array([Vector2(0.04, 0.03), Vector2(0.026, 0.022), Vector2(0.0005, 0.0005)])
	builder = _begin()
	sweep(builder, shaft, thickness, Vector2(0.0, 1.0))

	for index in 4:
		var out_way: Vector3 = Vector3.UP.rotated(Vector3.BACK, 0.4 + index * PI / 2.0)

		# Barbs that sweep back from the head, and the feathers.
		for part: Vector3 in [Vector3(0.2, 0.36, 0.075), Vector3(0.74, 1.04, 0.07)]:
			sweep(
				builder,
				PackedVector3Array(
					[
						Vector3.BACK * part.x,
						Vector3.BACK * lerpf(part.x, part.y, 0.5) + out_way * part.z * 0.7,
						Vector3.BACK * part.y + out_way * part.z,
					]
				),
				PackedVector2Array(
					[Vector2(0.004, 0.014), Vector2(0.006, 0.018), Vector2(0.0005, 0.0005)]
				),
				Vector2(1.0 - part.x, 1.0 - part.x * 0.95)
			)

	_arrow = _finish(builder)

	return _arrow


## Two sheets crossed on the line of flight, one metre long: UV.y runs away from the arrow.
static func tail() -> ArrayMesh:
	var builder: SurfaceTool = SurfaceTool.new()

	if _tail != null:
		return _tail

	builder.begin(Mesh.PRIMITIVE_TRIANGLES)

	for side: Vector3 in [Vector3.RIGHT, Vector3.UP]:
		for corner: Vector2 in [
			Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)
		]:
			builder.set_uv(corner)
			builder.add_vertex(side * (corner.x - 0.5) + Vector3.BACK * corner.y)

	_tail = builder.commit()

	return _tail


static func _begin() -> SurfaceTool:
	var builder: SurfaceTool = SurfaceTool.new()

	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	builder.set_custom_format(0, SurfaceTool.CUSTOM_RGB_FLOAT)

	return builder


static func _finish(builder: SurfaceTool) -> ArrayMesh:
	builder.generate_normals()

	return builder.commit()


static func _paint_sweep(
	builder: SurfaceTool, line: PackedVector3Array, thickness: PackedVector2Array, paint: Color
) -> void:
	sweep(builder, line, thickness, Vector2.ZERO, false, paint)


## A closed lozenge along the points of line: thickness is half of it across and half of it along
## the plane. made: what UV.y goes from and to. A thorn grows out of its first point (CUSTOM0).
## With no paint, COLOR says which way is out of the line.
static func sweep(
	builder: SurfaceTool,
	line: PackedVector3Array,
	thickness: PackedVector2Array,
	made: Vector2,
	is_thorn: bool = false,
	paint: Color = Color.TRANSPARENT
) -> void:
	var rings: Array[PackedVector3Array] = []
	var last: int = line.size() - 1
	var across: Vector3 = Vector3.RIGHT

	for index in line.size():
		var way: Vector3 = (line[mini(index + 1, last)] - line[maxi(index - 1, 0)]).normalized()

		# Square to the line, and the same side all along it: a thorn may go sideways.
		if absf(way.dot(across)) > 0.95:
			across = Vector3.BACK

		var wide: Vector3 = (across - way * across.dot(way)).normalized()
		var deep: Vector3 = way.cross(wide)

		(
			rings
			. append(
				PackedVector3Array(
					[
						line[index] + wide * thickness[index].x,
						line[index] + deep * thickness[index].y,
						line[index] - wide * thickness[index].x,
						line[index] - deep * thickness[index].y,
					]
				)
			)
		)

	for index in last:
		for corner in 4:
			for spot: Vector2i in [
				Vector2i(0, 0),
				Vector2i(1, 1),
				Vector2i(0, 1),
				Vector2i(0, 0),
				Vector2i(1, 0),
				Vector2i(1, 1),
			]:
				var ring: int = index + spot.x
				var point: Vector3 = rings[ring][(corner + spot.y) % 4]
				var out_way: Vector3 = (point - line[ring]).normalized() * 0.5 + Vector3.ONE * 0.5

				builder.set_uv(
					Vector2((corner + spot.y) * 0.25, lerpf(made.x, made.y, float(ring) / last))
				)
				builder.set_uv2(Vector2(float(is_thorn), float(ring) / last))
				builder.set_color(
					paint if paint.a > 0.0 else Color(out_way.x, out_way.y, out_way.z)
				)
				builder.set_custom(0, Color(line[0].x, line[0].y, line[0].z))
				builder.set_smooth_group(-1)
				builder.add_vertex(point)
