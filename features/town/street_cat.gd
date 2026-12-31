class_name StreetCat
extends Node3D
## Um gato da sarjeta de Glasshaven (docs/review/andar1_completo.md, §9.1): sentado ou deitado em
## cima das patas, abana o rabo, respira, pisca e segue com a cabeça quem passa. Deixa coçar a
## orelha: fecha os olhos e empurra a cabeça. Corre-se em cima dele e ele abre os olhos, e não sai
## do lugar. Com a sarjeta correndo ele não está. Sem ronrono: som gravado depende do dono.
## Referência: os gatos de Stray e de Ghost of Tsushima. Lugares, frases e números do Claude.

enum Pose { SIT, LOAF }

const BODIES: Dictionary[Pose, PackedScene] = {
	Pose.SIT: preload("res://art/town/cat_sit.glb"),
	Pose.LOAF: preload("res://art/town/cat_loaf.glb"),
}
const HEAD: PackedScene = preload("res://art/town/cat_head.glb")
const FUR: Shader = preload("res://art/shaders/street_cat.gdshader")
const EYE: Shader = preload("res://art/shaders/cat_eye.gdshader")
## Onde a cabeça se prende (tools_src/build_street_cat.py, NECK).
const NECKS: Dictionary[Pose, Vector3] = {
	Pose.SIT: Vector3(0.0, 0.335, 0.075), Pose.LOAF: Vector3(0.0, 0.2, 0.165)
}
const EYE_AT: Vector3 = Vector3(0.028, 0.052, 0.079)
const EYE_SIZE: float = 0.0175
const NOSE_AT: Vector3 = Vector3(0.0, 0.032, 0.107)
const NOSE_COLOR: Color = Color(0.72, 0.4, 0.38)
## Um pouco maior que um gato de verdade, para se ler na altura do herói.
const SIZE: float = 1.18
const SEEN_TO: float = 60.0
const PROMPT: String = "Scratch its ears"
const REACH: float = 1.4
const HIGH: float = 0.95
## Segue com a cabeça quem está a menos disto, até este giro.
const WATCHES: float = 7.0
const MOST_TURN: float = 1.25
const TURN_SPEED: float = 2.6
const BLINK_EVERY: float = 4.3
const BLINK_SECONDS: float = 0.16
const PURR_SECONDS: float = 5.0
const RUSH: float = 4.0
const RUSH_NEAR: float = 3.0
const STARE_SECONDS: float = 3.0
## Olho quase fechado de quem cochila.
const DROWSY: float = 0.16

var listener: Node3D
var pose: Pose
var talk: PlaceTalk

var _head: Node3D = Node3D.new()
var _eyes: Array[MeshInstance3D] = []
var _eye_paint: ShaderMaterial = ShaderMaterial.new()
var _clock: float = 0.0
var _purr_left: float = 0.0
var _stare_left: float = 0.0
var _smoothed_rush := 0.0
var _last_seen: Vector3 = Vector3.INF


## coat e stripe: as cores do pelo; says: o que se nota ao coçar.
func _init(stand: Pose, coat: Color, stripe: Color, says: Array) -> void:
	var fur: ShaderMaterial = ShaderMaterial.new()

	name = "Cat"
	pose = stand
	scale = Vector3.ONE * SIZE
	fur.shader = FUR
	fur.set_shader_parameter(&"coat", coat)
	fur.set_shader_parameter(&"stripe", stripe)
	_eye_paint.shader = EYE
	add_child(_dressed(BODIES[pose], fur))
	_head.position = NECKS[pose]
	_head.add_child(_dressed(HEAD, fur))
	add_child(_head)

	for side: float in [-1.0, 1.0]:
		_eyes.append(_ball(EYE_AT * Vector3(side, 1.0, 1.0), EYE_SIZE, _eye_paint))
		_eyes[-1].rotation.y = side * 0.3

	_ball(NOSE_AT, 0.006, _matte(NOSE_COLOR))
	_add_solid()
	talk = PlaceTalk.new(PROMPT, says, REACH, HIGH)
	talk.told.connect(purr)
	add_child(talk)


func _process(delta: float) -> void:
	var here: Vector3

	if listener == null or not visible:
		return

	here = to_local(listener.global_position)

	if here.length() * SIZE > SEEN_TO:
		_last_seen = Vector3.INF
		return

	if _last_seen.is_finite():
		notice(here, (here - _last_seen).length() * SIZE / maxf(delta, 0.001))

	_last_seen = here
	live(here, delta)


## Alguém em here (deste nó), a speed metros por segundo: correu em cima dele?
func notice(here: Vector3, speed: float) -> void:
	if speed > RUSH and speed < 40.0 and here.length() * SIZE < RUSH_NEAR:
		_stare_left = STARE_SECONDS
		_purr_left = 0.0


func purr() -> void:
	_purr_left = PURR_SECONDS
	_stare_left = 0.0


func is_purring() -> bool:
	return _purr_left > 0.0


func is_staring() -> bool:
	return _stare_left > 0.0


## Um instante da vida dele, com alguém em here.
func live(here: Vector3, delta: float) -> void:
	var turn: float = 0.0
	var nod: float = 0.0
	var lean: float = 0.0
	var is_awake: bool = pose == Pose.SIT or is_staring()

	_clock += delta
	_purr_left = maxf(_purr_left - delta, 0.0)
	_stare_left = maxf(_stare_left - delta, 0.0)

	if is_purring():
		lean = 0.32 * sin(_clock * 2.4)
		nod = -0.28
	elif is_awake and here.length() * SIZE < WATCHES:
		turn = clampf(atan2(here.x, here.z), -MOST_TURN, MOST_TURN)
		nod = -clampf(1.5 / maxf(Vector2(here.x, here.z).length(), 1.0), 0.0, 0.6)
	elif is_awake:
		turn = 0.7 * sin(_clock * 0.31) * smoothstep(0.2, 0.7, absf(sin(_clock * 0.17)))
	else:
		nod = 0.22

	# Sustinho curto ao ouvir a corrida, depois acompanha sem perder a
	# direção. Não usar o tempo global para iniciar a reação.
	var age := STARE_SECONDS - _stare_left
	var recoil := smoothstep(0.0, 0.08, age) * (1.0 - smoothstep(0.08, 0.42, age))
	_smoothed_rush = lerpf(_smoothed_rush, recoil, 1.0 - exp(-24.0 * delta))
	_head.position = NECKS[pose] + Vector3(0.0, 0.028, -0.038) * _smoothed_rush
	nod -= 0.17 * _smoothed_rush
	var share := 1.0 - exp(-TURN_SPEED * (2.6 if is_staring() else 1.0) * delta)

	_head.rotation = _head.rotation.lerp(Vector3(nod, turn, lean), share)
	_open_eyes(is_awake)


func eye_opening() -> float:
	return _eyes[0].scale.y


func _open_eyes(is_awake: bool) -> void:
	var opening: float = 1.0 if is_awake else DROWSY

	if is_purring():
		opening = 0.08
	elif not is_staring():
		var blink := fposmod(_clock, BLINK_EVERY) / BLINK_SECONDS
		var close := smoothstep(0.0, 0.38, blink) * (1.0 - smoothstep(0.46, 1.0, blink))
		opening = lerpf(opening, 0.08, close)

	for eye in _eyes:
		eye.scale = Vector3(1.0, opening, 0.5)

	_eye_paint.set_shader_parameter(&"wide", 0.85 if is_staring() else 0.2)


static func _dressed(model: PackedScene, fur: ShaderMaterial) -> Node3D:
	var shown: Node3D = model.instantiate()

	for mesh: MeshInstance3D in shown.find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = fur
		mesh.visibility_range_end = SEEN_TO

	return shown


func _ball(at: Vector3, radius: float, paint: Material) -> MeshInstance3D:
	var ball: MeshInstance3D = MeshInstance3D.new()
	var round_mesh: SphereMesh = SphereMesh.new()

	round_mesh.radius = radius
	round_mesh.height = radius * 2.0
	round_mesh.radial_segments = 16
	round_mesh.rings = 8
	round_mesh.material = paint
	ball.mesh = round_mesh
	ball.position = at
	ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ball.visibility_range_end = SEEN_TO * 0.4
	_head.add_child(ball)

	return ball


static func _matte(color: Color) -> StandardMaterial3D:
	var look: StandardMaterial3D = StandardMaterial3D.new()

	look.albedo_color = color
	look.roughness = 0.6

	return look


## Ninguém passa por dentro dele nem sobe em cima.
func _add_solid() -> void:
	var body: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	var pole: CylinderShape3D = CylinderShape3D.new()

	pole.radius = 0.16
	pole.height = 1.0
	shape.shape = pole
	shape.position.y = 0.5
	body.add_child(shape)
	add_child(body)
