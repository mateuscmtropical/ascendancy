class_name ArcheryKit
extends RefCounted
## As malhas de quem atira: arco de madeira e chifre, flecha emplumada e aljava. Feitas por conta,
## uma vez cada, e a mesma para todos. O arco fica de pé na origem, com a frente para +Z e a mão no
## meio; a flecha voa para +Z, com o meio na origem; a aljava tem a boca para +Y.
## Medidas em metros, do tamanho de um goblin; números do Claude.

const SIDES: int = 7
const BOW_REACH: float = 0.47
## Quanto o braço do arco verga para o arqueiro, e quanto a ponta volta para a frente.
const BOW_BELLY: float = 0.17
const BOW_FLICK: float = 0.1
const BOW_STEPS: int = 22
const ARROW_LENGTH: float = 0.72
const STRING_WIDTH: float = 0.004

const WOOD: Color = Color(0.3, 0.17, 0.085)
const HORN: Color = Color(0.62, 0.52, 0.36)
const LEATHER: Color = Color(0.16, 0.085, 0.05)
const THONG: Color = Color(0.42, 0.27, 0.14)
const SHAFT: Color = Color(0.5, 0.36, 0.2)
const IRON: Color = Color(0.2, 0.2, 0.21)
const FEATHERS: Array[Color] = [Color(0.45, 0.09, 0.06), Color(0.62, 0.57, 0.48)]
const TWINE: Color = Color(0.66, 0.6, 0.47)

static var _made: Dictionary[StringName, Mesh] = {}
static var _paint: StandardMaterial3D


static func bow() -> Mesh:
	return kept(&"bow", _bend_bow)


static func _bend_bow() -> Mesh:
	var plain: Array = arrays_of(_build_bow)
	var points: PackedVector3Array = (plain[Mesh.ARRAY_VERTEX] as PackedVector3Array).duplicate()
	var bent: Array = plain.duplicate()

	for index in points.size():
		points[index] += deflection(points[index].y)

	bent[Mesh.ARRAY_VERTEX] = points

	return shifting(&"Draw", plain, bent)


## At full draw both horn tips come back and close towards the grip. The grip
## stays rigid. The string uses the same curve as the two wooden limbs.
static func deflection(height: float) -> Vector3:
	var reach: float = clampf((absf(height) - 0.09) / (BOW_REACH - 0.09), 0.0, 1.0)

	return Vector3(0.0, -signf(height) * 0.114 * reach, -0.195) * reach * reach


static func arrays_of(build: Callable) -> Array:
	var tool: SurfaceTool = SurfaceTool.new()

	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	build.call(tool)

	return tool.commit_to_arrays()


## A mesh with one blend shape: both states built by the same steps, vertex for vertex.
static func shifting(shape: StringName, plain: Array, shifted: Array) -> ArrayMesh:
	var mesh: ArrayMesh = ArrayMesh.new()
	var other: Array = []

	other.resize(Mesh.ARRAY_MAX)

	for part: int in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TANGENT]:
		other[part] = shifted[part]

	mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	mesh.add_blend_shape(shape)
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, plain, [other])
	mesh.surface_set_material(0, _material())

	return mesh


static func arrow() -> Mesh:
	return once(&"arrow", func(tool: SurfaceTool) -> void: _lay_arrow(tool, Transform3D()))


static func quiver() -> Mesh:
	return once(&"quiver", _build_quiver)


## Um metro de corda ao longo de +Y, da origem: quem usa estica.
static func string() -> Mesh:
	return once(
		&"string",
		func(tool: SurfaceTool) -> void:
			tube(
				tool,
				[Vector3.ZERO, Vector3.UP],
				[Vector2.ONE * STRING_WIDTH, Vector2.ONE * STRING_WIDTH],
				[TWINE, TWINE]
			)
	)


## Onde a corda se prende na ponta de cima (side 1) ou de baixo (-1).
static func tip(side: float) -> Vector3:
	return _limb(side * 0.97)


## O arco nesta parte dele, de -1 (embaixo) a 1.
static func _limb(share: float) -> Vector3:
	var far: float = absf(share)

	return Vector3(
		0.0, share * BOW_REACH, -BOW_BELLY * pow(far, 1.7) + BOW_FLICK * smoothstep(0.72, 1.0, far)
	)


## A mesh made once and shared by all.
static func kept(key: StringName, make: Callable) -> Mesh:
	if not _made.has(key):
		_made[key] = make.call()

	return _made[key]


## The same for one built with a SurfaceTool.
static func once(key: StringName, build: Callable) -> Mesh:
	return kept(
		key,
		func() -> Mesh:
			var tool: SurfaceTool = SurfaceTool.new()

			tool.begin(Mesh.PRIMITIVE_TRIANGLES)
			build.call(tool)
			tool.set_material(_material())

			return tool.commit()
	)


static func _material() -> StandardMaterial3D:
	if _paint == null:
		_paint = StandardMaterial3D.new()
		_paint.vertex_color_use_as_albedo = true
		_paint.vertex_color_is_srgb = true
		_paint.roughness = 0.82
		_paint.metallic_specular = 0.25
		_paint.cull_mode = BaseMaterial3D.CULL_DISABLED

	return _paint


static func _build_bow(tool: SurfaceTool) -> void:
	var points: Array[Vector3] = []
	var radii: Array[Vector2] = []
	var colors: Array[Color] = []

	for step in BOW_STEPS + 1:
		var share: float = lerpf(-1.0, 1.0, float(step) / BOW_STEPS)
		var far: float = absf(share)
		var knot: float = 0.0018 * sin(share * 31.0) + 0.001 * sin(share * 67.0)

		points.append(_limb(share) + Vector3(0.006 * sin(share * 9.0), 0.0, 0.0))
		# Largo de lado e fino de frente, como tábua; torto, que é goblin quem faz.
		radii.append(Vector2(lerpf(0.02, 0.009, far) + knot, lerpf(0.015, 0.007, far) + knot))
		colors.append(HORN if far > 0.86 else WOOD.lerp(WOOD * 1.35, 0.5 + 0.5 * sin(share * 23.0)))

	tube(tool, points, radii, colors)
	# O cabo de couro e as amarras que seguram o chifre.
	_wrap(tool, 0.0, 0.12, 0.026, LEATHER)

	for band: float in [-0.84, -0.42, 0.45, 0.82]:
		_wrap(tool, band, 0.045, lerpf(0.026, 0.017, absf(band)), THONG)


static func _wrap(
	tool: SurfaceTool, share: float, half: float, radius: float, color: Color
) -> void:
	var points: Array[Vector3] = []
	var radii: Array[Vector2] = []
	var colors: Array[Color] = []

	for step in 9:
		var turn: float = float(step) / 8.0

		points.append(_limb(share + lerpf(-half, half, turn)))
		radii.append(Vector2.ONE * radius * (1.0 if step % 2 == 0 else 0.86))
		colors.append(color if step % 2 == 0 else color * 0.7)

	tube(tool, points, radii, colors)


static func _lay_arrow(tool: SurfaceTool, place: Transform3D) -> void:
	var tail: float = -ARROW_LENGTH * 0.5
	var head: float = ARROW_LENGTH * 0.5
	var thin: Vector2 = Vector2.ONE * 0.0065

	tube(
		tool,
		[place * Vector3(0, 0, tail), place * Vector3(0, 0, head - 0.05)],
		[thin, thin],
		[SHAFT, SHAFT]
	)
	tube(
		tool,
		[
			place * Vector3(0, 0, head - 0.075),
			place * Vector3(0, 0, head - 0.055),
			place * Vector3(0, 0, head)
		],
		[Vector2(0.007, 0.007), Vector2(0.021, 0.007), Vector2(0.001, 0.001)],
		[IRON * 0.7, IRON, IRON * 1.7]
	)

	for vane in 3:
		var out: Vector3 = Vector3.UP.rotated(Vector3.BACK, TAU * vane / 3.0)
		var color: Color = FEATHERS[0 if vane == 0 else 1]

		_quad(
			tool,
			[
				place * Vector3(0, 0, tail + 0.13),
				place * (out * 0.03 + Vector3(0, 0, tail + 0.075)),
				place * (out * 0.034 + Vector3(0, 0, tail - 0.005)),
				place * Vector3(0, 0, tail + 0.015)
			],
			color
		)


static func _build_quiver(tool: SurfaceTool) -> void:
	var ups: Array[float] = [-0.2, -0.19, -0.02, 0.0, 0.02, 0.15, 0.155, 0.18, 0.18, 0.1]
	var wide: Array[float] = [0.002, 0.042, 0.05, 0.056, 0.05, 0.056, 0.064, 0.064, 0.05, 0.045]
	var points: Array[Vector3] = []
	var radii: Array[Vector2] = []
	var colors: Array[Color] = []

	for ring in ups.size():
		points.append(Vector3(0.0, ups[ring], 0.0))
		radii.append(Vector2(wide[ring], wide[ring] * 0.8))
		colors.append(THONG if ring in [3, 6, 7] else LEATHER * (0.4 if ring > 7 else 1.0))

	tube(tool, points, radii, colors)

	for index in 5:
		var angle: float = TAU * index / 5.0 + 0.4
		var foot: Vector3 = Vector3(cos(angle) * 0.026, -0.03 + 0.02 * sin(index * 2.3), 0.0)
		# De ponta para baixo, um pouco abertas.
		var way: Basis = Basis(Vector3.RIGHT, PI * 0.5 + 0.09 * sin(angle))

		foot.z = sin(angle) * 0.02
		_lay_arrow(tool, Transform3D(way.rotated(Vector3.BACK, -0.1 * cos(angle)), foot))


## Um tubo de anéis elípticos (radii: de lado e de frente) ao longo de points. A face de fora gira
## no sentido do relógio, como o motor pede: ao contrário, o material de dois lados vira a normal e
## a peça pega a luz do lado errado.
static func tube(
	tool: SurfaceTool, points: Array, radii: Array, colors: Array, sides: int = SIDES
) -> void:
	var rings: Array[PackedVector3Array] = []
	var outs: Array[PackedVector3Array] = []

	for index in points.size():
		var way: Vector3 = points[mini(index + 1, points.size() - 1)] - points[maxi(index - 1, 0)]
		var ahead: Vector3 = way.normalized() if way.length() > 0.0001 else Vector3.UP
		var side: Vector3 = Vector3.RIGHT

		if absf(ahead.dot(side)) > 0.9:
			side = Vector3.BACK

		var front: Vector3 = side.cross(ahead).normalized()
		var ring: PackedVector3Array = PackedVector3Array()
		var normals: PackedVector3Array = PackedVector3Array()

		side = ahead.cross(front)

		for corner in sides + 1:
			var angle: float = TAU * corner / sides
			var out: Vector3 = side * cos(angle) + front * sin(angle)

			ring.append(
				(
					points[index]
					+ side * cos(angle) * radii[index].x
					+ front * sin(angle) * radii[index].y
				)
			)
			normals.append(out)

		rings.append(ring)
		outs.append(normals)

	for index in points.size() - 1:
		for corner in sides:
			for at: Vector2i in [
				Vector2i(0, 0),
				Vector2i(1, 1),
				Vector2i(1, 0),
				Vector2i(0, 0),
				Vector2i(0, 1),
				Vector2i(1, 1)
			]:
				tool.set_color(colors[index + at.x])
				tool.set_normal(outs[index + at.x][corner + at.y])
				tool.add_vertex(rings[index + at.x][corner + at.y])


static func _quad(tool: SurfaceTool, corners: Array, color: Color) -> void:
	var normal: Vector3 = (corners[1] - corners[0]).cross(corners[3] - corners[0]).normalized()

	for index: int in [0, 1, 2, 0, 2, 3]:
		tool.set_color(color * (1.0 if index in [0, 3] else 0.8))
		tool.set_normal(normal)
		tool.add_vertex(corners[index])
