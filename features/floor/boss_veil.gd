class_name BossVeil
extends RefCounted
## O chefe some na névoa e dá a volta no herói antes de saltar (BossCatalog, no golpe: "stalks", de
## que segundo a que segundo, a que distância do herói e quantos graus em volta dele). O corpo fica
## quase transparente, com os olhos acesos; ao parar, aparece e rosna: é o aviso do salto. Numa
## caverna o ar inteiro fecha junto. Com is_smoke é a fumaça de um homem: sem olhos acesos.
## Números do Claude.

const FADE_SECONDS: float = 0.3
const THIN: float = 0.9
const MIST_DENSITY: float = 0.055
const MIST_COLOR: Color = Color(0.3, 0.38, 0.5)
const MIST_HEIGHT: float = 2.6
const EYE_COLOR: Color = Color(0.45, 0.85, 1.0)
const EYE_SIZE: float = 0.017
## Dos olhos, no espaço do modelo em repouso.
const EYES: Array[Vector3] = [Vector3(0.052, 0.565, 0.385), Vector3(-0.052, 0.565, 0.385)]

static var _eye_mesh: SphereMesh

var _boss: Boss
var _span: Vector4
var _way: float = 1.0
var _from_angle: float = 0.0
var _from_reach: float = 0.0
var _has_started: bool = false
var _has_ended: bool = false
var _parts: Array[GeometryInstance3D] = []
var _eyes: BoneAttachment3D
var _is_smoke: bool = false


func _init(boss: Boss, span: Vector4, is_smoke: bool = false) -> void:
	_boss = boss
	_span = span
	_is_smoke = is_smoke


## Um passo da volta, com clock segundos do golpe.
func advance(clock: float) -> void:
	if clock < _span.x:
		return

	if not _has_started:
		_start()

	if clock <= _span.y:
		_circle(clampf(inverse_lerp(_span.x, _span.y, clock), 0.0, 1.0))
	elif not _has_ended:
		_has_ended = true
		_boss._voice.cue(&"growl")
		FallDust.burst(_boss.get_parent(), _boss.global_position, MIST_HEIGHT)

	_show(clock)


## O golpe acabou ou foi cortado: aparece de vez.
func lift() -> void:
	for part in _parts.filter(is_instance_valid):
		part.transparency = 0.0

	if is_instance_valid(_eyes):
		_eyes.queue_free()

	_thicken(0.0)


func _start() -> void:
	var offset: Vector3 = _offset()
	var ends: Array = [1.0, -1.0].map(_end_distance)

	_has_started = true
	_way = 1.0 if ends[0] < ends[1] else -1.0
	_from_angle = atan2(offset.x, offset.z)
	_from_reach = offset.length()
	_parts.assign(_boss._body.find_children("*", "MeshInstance3D", true, false))

	if not _is_smoke:
		_light_eyes()

	FallDust.burst(_boss.get_parent(), _boss.global_position, MIST_HEIGHT)


func _offset() -> Vector3:
	return (_boss.global_position - _boss.prey.global_position) * Vector3(1, 0, 1)


## A que distância do meio da arena ele acaba, dando a volta para o lado way.
func _end_distance(way: float) -> float:
	var offset: Vector3 = _offset()
	var angle: float = atan2(offset.x, offset.z) + deg_to_rad(_span.w) * way
	var spot: Vector3 = _boss.prey.global_position + Vector3(sin(angle), 0, cos(angle)) * _span.z

	return spot.distance_to(_boss.room.middle if _boss.room != null else Vector3.ZERO)


func _circle(share: float) -> void:
	var before: Vector3 = _boss.global_position
	var angle: float = _from_angle + deg_to_rad(_span.w) * _way * smoothstep(0.0, 1.0, share)
	var reach: float = lerpf(_from_reach, _span.z, minf(share * 2.0, 1.0))
	var goal: Vector3 = _boss.prey.global_position + Vector3(sin(angle), 0, cos(angle)) * reach
	var step: Vector3 = (goal - before) * Vector3(1, 0, 1)

	_boss.global_position += CreatureShape.slide_past_walls(_boss, step)
	BossSteps.hold_in(_boss, _boss.room)
	step = (_boss.global_position - before) * Vector3(1, 0, 1)

	if share < 0.86 and step.length() > 0.01:
		_boss.global_rotation.y = lerp_angle(_boss.global_rotation.y, atan2(step.x, step.z), 0.3)
	else:
		step = -_offset()
		_boss.global_rotation.y = lerp_angle(_boss.global_rotation.y, atan2(step.x, step.z), 0.3)


func _show(clock: float) -> void:
	var gone: float = minf(clock - _span.x, _span.y + FADE_SECONDS - clock) / FADE_SECONDS

	gone = clampf(gone, 0.0, 1.0)

	for part in _parts:
		if is_instance_valid(part):
			part.transparency = gone * THIN

	_thicken(gone)


func _light_eyes() -> void:
	var skeleton: Skeleton3D = _boss._body.find_children("*", "Skeleton3D", true, false)[0]
	var head: Transform3D = skeleton.get_bone_global_rest(skeleton.find_bone("head"))

	if _eye_mesh == null:
		_eye_mesh = _make_eye()

	_eyes = BoneAttachment3D.new()
	_eyes.bone_name = "head"
	skeleton.add_child(_eyes)

	for spot in EYES:
		var eye: MeshInstance3D = MeshInstance3D.new()

		eye.mesh = _eye_mesh
		eye.position = head.affine_inverse() * spot
		_eyes.add_child(eye)


static func _make_eye() -> SphereMesh:
	var ball: SphereMesh = SphereMesh.new()
	var look: StandardMaterial3D = StandardMaterial3D.new()

	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.albedo_color = EYE_COLOR
	look.emission_enabled = true
	look.emission = EYE_COLOR
	look.emission_energy_multiplier = 6.0
	look.disable_fog = true
	ball.radius = EYE_SIZE
	ball.height = EYE_SIZE * 2.0
	ball.material = look

	return ball


func _thicken(share: float) -> void:
	var place: CaveDungeon = _boss.get_parent().get_parent() as CaveDungeon

	if place == null:
		return

	place.cave.air.fog_density = lerpf(DungeonCave.FOG_DENSITY, MIST_DENSITY, share)
	place.cave.air.fog_color = DungeonCave.FOG_COLOR.lerp(MIST_COLOR, share)
