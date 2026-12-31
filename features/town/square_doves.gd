class_name SquareDoves
extends MultiMeshInstance3D
## As pombas do largo: ciscam em volta do chafariz e, com alguém correndo no meio delas, levantam
## todas, dão uma volta por cima dos telhados e pousam quando o chão esvazia. De noite não há pomba.
## Bando e tempos são números do Claude.

const COUNT: int = 22
const CENTER: Vector3 = Vector3(-5.0, 14.06, -76.0)
## Do meio do largo: onde ciscam (mínimo e máximo).
const RING: Vector2 = Vector2(3.6, 8.5)
const SCARE_RADIUS: float = 5.5
const SCARE_SPEED: float = 3.2
const FLIGHT_SECONDS: float = 9.0
## Parte do voo em que ainda dá para arremeter.
const LAST_LAP: float = 0.78
const FLIGHT_RADIUS: float = 17.0
const FLIGHT_HEIGHT: float = 15.0
const SEEN_FROM: float = 130.0
const PECK_RATE: float = 2.4
const FLAP_RATE: float = 17.0
const FEATHERS: Array[Color] = [
	Color(0.62, 0.65, 0.72), Color(0.36, 0.4, 0.5), Color(0.5, 0.42, 0.38), Color(0.85, 0.85, 0.83)
]

var listener: Node3D
var day_night: DayNightCycle

var _spots: Array[Vector3] = []
var _phases: Array[float] = []
var _flight: float = -1.0
var _clock: float = 0.0
var _last_seen: Vector3 = Vector3.INF


func _init() -> void:
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	var flock: MultiMesh = MultiMesh.new()

	name = "Doves"
	random.seed = COUNT
	flock.transform_format = MultiMesh.TRANSFORM_3D
	flock.use_colors = true
	flock.use_custom_data = true
	flock.mesh = _dove()
	flock.instance_count = COUNT
	multimesh = flock
	custom_aabb = AABB(CENTER - Vector3(24.0, 2.0, 24.0), Vector3(48.0, 26.0, 48.0))
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	for index in COUNT:
		var turn: float = random.randf() * TAU
		var away: float = random.randf_range(RING.x, RING.y)

		_spots.append(CENTER + Vector3(cos(turn) * away, 0.0, sin(turn) * away))
		_phases.append(random.randf() * TAU)
		flock.set_instance_color(index, FEATHERS[index % FEATHERS.size()])

	pose(0.0)


func _process(delta: float) -> void:
	var here: Vector3

	visible = day_night == null or day_night.lamp_amount() < 0.5

	if (
		listener == null
		or not visible
		or listener.global_position.distance_to(to_global(CENTER)) > SEEN_FROM
	):
		return

	here = to_local(listener.global_position)
	_clock += delta

	if _flight >= 0.0:
		_flight += delta

		# Com gente no meio do pouso elas dão mais uma volta, em vez de descer em cima dela.
		if _is_near_any(here):
			_flight = minf(_flight, FLIGHT_SECONDS * LAST_LAP)
	elif is_scared_by(here, (here - _last_seen).length() / maxf(delta, 0.001)):
		scare()

	if _flight > FLIGHT_SECONDS:
		_flight = -1.0

	_last_seen = here
	pose(_clock)


## Alguém no ponto here (deste nó), a speed metros por segundo, espanta o bando.
func is_scared_by(here: Vector3, speed: float) -> bool:
	return speed > SCARE_SPEED and speed < 60.0 and _is_near_any(here)


func scare() -> void:
	_flight = 0.0


func is_flying() -> bool:
	return _flight >= 0.0 and _flight < FLIGHT_SECONDS


func pose(clock: float) -> void:
	var spread := 0.0
	if is_flying():
		spread = smoothstep(0.0, 0.16, _flight) * smoothstep(0.0, 0.28, FLIGHT_SECONDS - _flight)
	for index in COUNT:
		multimesh.set_instance_transform(index, _stand_of(index, clock))
		multimesh.set_instance_custom_data(index, Color(spread, 0.0, 0.0))


func _is_near_any(here: Vector3) -> bool:
	return (
		absf(here.y - CENTER.y) < 3.0
		and _spots.any(func(spot: Vector3) -> bool: return spot.distance_to(here) < SCARE_RADIUS)
	)


func _stand_of(index: int, clock: float) -> Transform3D:
	var phase: float = _phases[index]
	var spot: Vector3 = _spots[index]
	var share: float = clampf(_flight / FLIGHT_SECONDS, 0.0, 1.0)
	var peck: float = maxf(0.0, sin(clock * PECK_RATE + phase * 3.0)) * 0.7

	if not is_flying():
		return Transform3D(
			Basis(Vector3.UP, phase + floorf(clock * 0.2 + phase)).rotated(
				Basis(Vector3.UP, phase + floorf(clock * 0.2 + phase)).x, peck
			),
			spot
		)

	var here: Vector3 = _flight_point(index, share)
	var ahead: Vector3 = _flight_point(index, minf(share + 0.01, 1.0))

	if here.is_equal_approx(ahead):
		return Transform3D(
			Basis(Vector3.UP, phase + floorf(clock * 0.2 + phase)) * Basis(Vector3.RIGHT, peck),
			spot
		)

	var forward := ahead - here
	var stand := Basis(Vector3.UP, phase + floorf(clock * 0.2 + phase)) * Basis(Vector3.RIGHT, peck)
	var arc := smoothstep(0.0, 0.14, share) * smoothstep(0.0, 0.14, 1.0 - share)
	if forward.slide(Vector3.UP).length_squared() < 0.00000001:
		return Transform3D(stand, here)
	var flying := Basis.looking_at(forward, Vector3.UP, true)
	var bank := 0.36 * smoothstep(0.18, 0.32, share) * smoothstep(0.18, 0.32, 1.0 - share)
	return Transform3D(stand.slerp(flying * Basis(Vector3.BACK, bank), arc), here)


## Sai do chão, abre até a roda por cima dos telhados e volta ao mesmo ponto.
func _flight_point(index: int, share: float) -> Vector3:
	var phase: float = _phases[index]
	var lift: float = smoothstep(0.0, 0.22, share) * (1.0 - smoothstep(0.8, 1.0, share))
	var turn: float = atan2(_spots[index].z - CENTER.z, _spots[index].x - CENTER.x) + share * TAU
	var away: float = FLIGHT_RADIUS + 2.5 * sin(phase * 5.0)
	var round_spot: Vector3 = (
		CENTER + Vector3(cos(turn) * away, FLIGHT_HEIGHT + 2.0 * sin(phase * 2.0), sin(turn) * away)
	)

	return _spots[index].lerp(round_spot, lift)


## Uma pomba de 30 cm olhando para +z: corpo em losango, cauda e as duas asas, que o shader bate.
static func _dove() -> ArrayMesh:
	var tool: SurfaceTool = SurfaceTool.new()
	var material: ShaderMaterial = ShaderMaterial.new()
	var nose: Vector3 = Vector3(0.0, 0.19, 0.2)
	var tail: Vector3 = Vector3(0.0, 0.08, -0.2)
	var ring: Array[Vector3] = [
		Vector3(0.0, 0.2, 0.0),
		Vector3(0.085, 0.11, 0.0),
		Vector3(0.0, 0.02, 0.02),
		Vector3(-0.085, 0.11, 0.0)
	]

	material.shader = preload("res://art/shaders/dove.gdshader")
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)

	for index in ring.size():
		var after: Vector3 = ring[(index + 1) % ring.size()]

		_triangle(tool, [nose, after, ring[index]])
		_triangle(tool, [tail, ring[index], after])

	for side: float in [-1.0, 1.0]:
		_triangle(
			tool,
			[
				Vector3(0.03 * side, 0.14, 0.09),
				Vector3(0.3 * side, 0.14, -0.05),
				Vector3(0.03 * side, 0.14, -0.1)
			]
		)

	tool.generate_normals()
	tool.set_material(material)

	return tool.commit()


static func _triangle(tool: SurfaceTool, corners: Array[Vector3]) -> void:
	for corner in corners:
		tool.add_vertex(corner)
