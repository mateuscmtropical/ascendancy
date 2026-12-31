class_name HavenHens
extends MultiMeshInstance3D
## As galinhas dos quintais de Glasshaven: um bando só, que mora no galinheiro mais perto do
## jogador. Ciscam dentro da cerca, e três fugiram para o quintal; quem chega correndo as espalha
## batendo as asas. De noite dormem no galinheiro. Números do Claude; o dono não escolheu nenhum.

const COUNT: int = 9
## As primeiras ficam dentro da cerca; as outras, fora.
const PENNED: int = 6
## Metros do galinheiro: para o lado e para a frente dele.
const PEN: Rect2 = Rect2(-2.3, 1.0, 4.6, 1.4)
const LOOSE: Rect2 = Rect2(-2.6, 3.4, 5.2, 2.6)
const SEEN_FROM: float = 45.0
const LOOK_SECONDS: float = 0.5
const SCARE_RADIUS: float = 2.6
const SCARE_SPEED: float = 2.0
const WALK_SPEED: float = 0.45
const RUN_SPEED: float = 3.4
const TURN_SPEED: float = 9.0
const PECK_SECONDS: Vector2 = Vector2(1.2, 4.5)
const PECK_RATE: float = 7.0
const STRIDE: float = 26.0
const FRIGHT_SECONDS: float = 1.6
const SIZE: Vector2 = Vector2(1.0, 1.2)
const COMB: Color = Color(0.55, 0.05, 0.04, 0.0)
const HORN: Color = Color(0.72, 0.45, 0.12, 0.0)
const FEATHER: Color = Color.WHITE
const SIDES: int = 8
## O corpo da cauda ao bico: [para a frente, altura, meia largura, meia altura].
const SPINE: Array[Vector4] = [
	Vector4(-0.21, 0.35, 0.008, 0.03),
	Vector4(-0.17, 0.32, 0.03, 0.055),
	Vector4(-0.11, 0.24, 0.07, 0.075),
	Vector4(-0.02, 0.21, 0.092, 0.09),
	Vector4(0.06, 0.225, 0.08, 0.085),
	Vector4(0.105, 0.28, 0.048, 0.055),
	Vector4(0.12, 0.34, 0.03, 0.036),
	Vector4(0.135, 0.375, 0.027, 0.03),
	Vector4(0.16, 0.38, 0.012, 0.014),
]

## Um galinheiro: leste, sul, giro.
var coops: PackedVector3Array = PackedVector3Array()
var coop: int = -1

var _place: WildsPlace
var _listener: Node3D
var _day_night: DayNightCycle
var _hens: Array[Hen] = []
var _random: RandomNumberGenerator = RandomNumberGenerator.new()
var _look_left: float = 0.0
var _clock: float = 0.0
var _last_seen: Vector2 = Vector2.INF


## Uma galinha, em metros do galinheiro.
class Hen:
	var here: Vector2
	var goal: Vector2
	var turn: float = 0.0
	var peck_left: float = 0.0
	var fright: float = 0.0
	var wings := 0.0
	var stride: float = 0.0
	var size: float = 1.0
	var kind: float = 0.0


func _init(place: WildsPlace, listener: Node3D, day_night: DayNightCycle) -> void:
	var flock: MultiMesh = MultiMesh.new()

	name = "Hens"
	top_level = true
	_place = place
	_listener = listener
	_day_night = day_night
	_random.seed = COUNT
	flock.transform_format = MultiMesh.TRANSFORM_3D
	flock.use_custom_data = true
	flock.mesh = _hen()
	flock.instance_count = COUNT
	multimesh = flock
	visible = false

	for yard in WildsHavenPlan.of(place).yards:
		for piece in yard.pieces:
			if piece[0] == WildsAlleyParts.Part.YARD_COOP:
				coops.append(Vector3(piece[1].x, piece[1].y, piece[2]))

	for index in COUNT:
		var hen: Hen = Hen.new()

		hen.size = _random.randf_range(SIZE.x, SIZE.y)
		hen.kind = index % 3 * 0.5
		_hens.append(hen)


func _process(delta: float) -> void:
	_look_left -= delta

	if _look_left <= 0.0:
		_look_left = LOOK_SECONDS
		look_around()

	if visible:
		_live(delta)


## Muda o bando para o galinheiro mais perto; de noite, ou longe de todos, não há galinha.
func look_around() -> void:
	var here: Vector2 = Vector2(_listener.global_position.x, _listener.global_position.z)
	var nearest: int = -1
	var away: float = SEEN_FROM

	for index in coops.size():
		var distance: float = here.distance_to(Vector2(coops[index].x, coops[index].y))

		if distance < away:
			nearest = index
			away = distance

	visible = nearest >= 0 and (_day_night == null or _day_night.lamp_amount() < 0.5)

	if nearest >= 0 and nearest != coop:
		_move_in(nearest)


## Onde a galinha index pode andar, em metros do galinheiro.
static func ground_of(index: int) -> Rect2:
	return PEN if index < PENNED else LOOSE


## Onde a galinha está no mundo (leste, sul).
func spot_of(index: int) -> Vector2:
	return _on_map(_hens[index].here)


func _move_in(index: int) -> void:
	coop = index
	_last_seen = Vector2.INF

	for number in COUNT:
		_hens[number].here = _any_spot(number)
		_hens[number].goal = _any_spot(number)
		_hens[number].turn = _random.randf() * TAU
		_hens[number].peck_left = _random.randf() * PECK_SECONDS.y

	custom_aabb = (
		AABB(
			Vector3(
				coops[index].x, _floor_at(Vector2(coops[index].x, coops[index].y)), coops[index].y
			),
			Vector3.ZERO
		)
		. grow(9.0)
	)
	_live(0.0)


func _live(delta: float) -> void:
	var hero: Vector2 = Vector2(_listener.global_position.x, _listener.global_position.z)
	var speed: float = hero.distance_to(_last_seen) / maxf(delta, 0.001)
	var is_rushing: bool = speed > SCARE_SPEED and speed < 60.0

	_last_seen = hero
	_clock += delta

	for index in COUNT:
		if is_rushing and spot_of(index).distance_to(hero) < SCARE_RADIUS:
			_startle(index, hero)

		_step(index, delta)
		var hen := _hens[index]
		var target := 1.0 if hen.fright > 0.0 else 0.0
		var rate := 19.0 if target > 0.0 else 7.0
		hen.wings = lerpf(hen.wings, target, 1.0 - exp(-rate * delta))
		_show(index)


## Foge para o canto do chão dela mais longe de quem chegou.
func _startle(index: int, hero: Vector2) -> void:
	var ground: Rect2 = ground_of(index)
	var away: float = 0.0

	if _hens[index].fright > FRIGHT_SECONDS * 0.5:
		return

	_hens[index].fright = FRIGHT_SECONDS * _random.randf_range(0.8, 1.2)
	_hens[index].peck_left = 0.0

	for try in 4:
		var spot: Vector2 = _any_spot(index)

		if _on_map(spot).distance_to(hero) > away:
			away = _on_map(spot).distance_to(hero)
			_hens[index].goal = spot.clamp(ground.position, ground.end)


func _step(index: int, delta: float) -> void:
	var hen: Hen = _hens[index]
	var way: Vector2 = hen.goal - hen.here
	var speed: float = RUN_SPEED if hen.fright > 0.0 else WALK_SPEED

	hen.fright = maxf(hen.fright - delta, 0.0)

	if hen.peck_left > 0.0:
		hen.peck_left -= delta

		return

	if way.length() < 0.05:
		hen.goal = _any_spot(index)
		hen.peck_left = (
			0.0 if hen.fright > 0.0 else _random.randf_range(PECK_SECONDS.x, PECK_SECONDS.y)
		)

		return

	hen.here = hen.here.move_toward(hen.goal, speed * delta)
	hen.stride += speed * delta * STRIDE / (2.0 if hen.fright > 0.0 else 1.0)
	hen.turn = lerp_angle(hen.turn, atan2(way.x, way.y), minf(TURN_SPEED * delta, 1.0))


func _show(index: int) -> void:
	var hen: Hen = _hens[index]
	var spot: Vector2 = spot_of(index)
	var basis: Basis = Basis(Vector3.UP, coops[coop].z + hen.turn).scaled(Vector3.ONE * hen.size)
	var peck: float = 0.0

	if hen.peck_left > 0.0:
		# Bica duas ou três vezes e levanta a cabeça para olhar.
		peck = maxf(sin(_clock * PECK_RATE + index * 2.0), 0.0)
		peck *= step_up(sin(_clock * 0.9 + index * 1.7))

	multimesh.set_instance_transform(
		index, Transform3D(basis, Vector3(spot.x, _floor_at(spot), spot.y))
	)
	multimesh.set_instance_custom_data(index, Color(peck, hen.stride, hen.kind, hen.wings))


static func step_up(wave: float) -> float:
	return smoothstep(-0.2, 0.1, wave)


func _any_spot(index: int) -> Vector2:
	var ground: Rect2 = ground_of(index)

	return ground.position + ground.size * Vector2(_random.randf(), _random.randf())


func _on_map(spot: Vector2) -> Vector2:
	var turned: Vector3 = Basis(Vector3.UP, coops[coop].z) * Vector3(spot.x, 0.0, spot.y)

	return Vector2(coops[coop].x + turned.x, coops[coop].y + turned.z)


func _floor_at(spot: Vector2) -> float:
	return _place.floor_at(spot.x, spot.y) + _place.layout.relief(spot)


## Uma galinha de 40 cm olhando para +z: o corpo em anéis (SPINE), asas, cauda em leque, crista,
## barbela, bico e as duas patas, que o shader anda e abaixa.
static func _hen() -> ArrayMesh:
	var tool: SurfaceTool = SurfaceTool.new()
	var material: ShaderMaterial = ShaderMaterial.new()

	material.shader = preload("res://art/shaders/haven_hen.gdshader")
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)

	for index in SPINE.size() - 1:
		for side in SIDES:
			var corners: Array[Vector3] = [
				_rim(SPINE[index], side),
				_rim(SPINE[index], side + 1),
				_rim(SPINE[index + 1], side + 1),
				_rim(SPINE[index + 1], side)
			]

			_quad(tool, corners, FEATHER)

	tool.set_smooth_group(-1)
	_add_fan(tool)
	_add_face(tool)

	for side: float in [-1.0, 1.0]:
		_add_wing(tool, side)
		_add_leg(tool, side)

	tool.generate_normals()
	tool.set_material(material)

	return tool.commit()


static func _rim(ring: Vector4, side: int) -> Vector3:
	var angle: float = TAU * (side % SIDES) / SIDES

	return Vector3(sin(angle) * ring.z, ring.y + cos(angle) * ring.w, ring.x)


static func _add_fan(tool: SurfaceTool) -> void:
	var root: Vector3 = Vector3(0.0, 0.27, -0.13)

	for index in 5:
		var lean: float = (index - 2) * 0.05
		var tip: Vector3 = Vector3(lean, 0.45 - absf(lean) * 0.7, -0.24 - index % 2 * 0.02)

		_triangle(tool, [root, tip + Vector3(0.03, -0.03, 0.0), tip], FEATHER)
		_triangle(tool, [root, tip, tip + Vector3(-0.03, -0.03, 0.0)], FEATHER)


static func _add_face(tool: SurfaceTool) -> void:
	for index in 3:
		var ahead: float = 0.11 + index * 0.02

		_triangle(
			tool,
			[
				Vector3(0.0, 0.395, ahead - 0.012),
				Vector3(0.0, 0.438 - absf(index - 1.0) * 0.012, ahead),
				Vector3(0.0, 0.395, ahead + 0.014)
			],
			COMB
		)

	_triangle(
		tool,
		[Vector3(0.0, 0.365, 0.15), Vector3(0.0, 0.325, 0.148), Vector3(0.0, 0.362, 0.168)],
		COMB
	)

	for side: float in [-1.0, 1.0]:
		_triangle(
			tool,
			[
				Vector3(0.012 * side, 0.385, 0.155),
				Vector3(0.0, 0.372, 0.196),
				Vector3(0, 0.366, 0.155)
			],
			HORN
		)
		_triangle(
			tool,
			[
				Vector3(0.027 * side, 0.388, 0.138),
				Vector3(0.027 * side, 0.38, 0.146),
				Vector3(0.028 * side, 0.379, 0.136)
			],
			Color(0.02, 0.015, 0.01, 0.0)
		)


static func _add_wing(tool: SurfaceTool, side: float) -> void:
	var shoulder: Vector3 = Vector3(0.09 * side, 0.265, 0.05)
	var tip: Vector3 = Vector3(0.075 * side, 0.2, -0.15)

	_triangle(tool, [shoulder, Vector3(0.108 * side, 0.18, 0.0), tip], FEATHER, 0.0, 1.0)
	_triangle(tool, [shoulder, tip, Vector3(0.085 * side, 0.275, -0.07)], FEATHER, 0.0, 1.0)


static func _add_leg(tool: SurfaceTool, side: float) -> void:
	var hip: Vector3 = Vector3(0.04 * side, 0.15, 0.0)
	var foot: Vector3 = Vector3(0.045 * side, 0.004, 0.0)
	var thick: Vector3 = Vector3(0.007, 0.0, 0.0)

	_triangle(tool, [hip - thick, hip + thick, foot + thick], HORN, side)
	_triangle(tool, [hip - thick, foot + thick, foot - thick], HORN, side)

	for toe: float in [-0.025, 0.0, 0.025]:
		_triangle(
			tool,
			[foot - thick, foot + thick, foot + Vector3(toe, 0.0, 0.05 - absf(toe) * 0.4)],
			HORN,
			side
		)


static func _quad(tool: SurfaceTool, corners: Array[Vector3], tint: Color) -> void:
	_triangle(tool, [corners[0], corners[2], corners[1]], tint)
	_triangle(tool, [corners[0], corners[3], corners[2]], tint)


static func _triangle(
	tool: SurfaceTool, corners: Array[Vector3], tint: Color, leg: float = 0.0, wing: float = 0.0
) -> void:
	for corner in corners:
		tool.set_color(tint)
		tool.set_uv(Vector2(leg, wing))
		tool.add_vertex(corner)
