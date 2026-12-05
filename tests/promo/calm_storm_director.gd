class_name CalmStormDirector
extends Node
## Vídeo "Hearth and Steel": a jornada da heroína do mundo em paz (vila com fumaça de chaminé,
## praça, fazenda, campos com flores, borboletas, pólen e revoadas) até a chegada da Mula sem
## cabeça no crepúsculo, a batalha crescente com magias e destruição real, o clímax da ópera com
## explosão máxima e queda súbita na derrota da Mula, terminando sob o céu estrelado com vaga-lumes
## e chuva de meteoros.
## Uma câmera de cinema própria anda entre duas poses por tomada (fixa ou acompanhando a heroína);
## a heroína é o PlayerController do jogo com teclas seguradas e magias reais disparadas pelo
## diretor; a Mula é a MulaSemCabeca da própria cena. Cada tomada espera SETTLE_SECONDS no começo
## (cortado na edição, tools_src/cut_calm_storm.py).
## Gravar: env RECORD_FPS=60 bash tools_src/record.sh tests/promo/calm_storm.tscn <raw.avi>
## [--shots=a,b]. Prints: tools_src/shot.sh com --shot-times e --shots.

const OFFSCREEN_POSITION: Vector2i = Vector2i(-20000, -20000)
const SHOTS_ARGUMENT: String = "--shots="
const SHOT_ARGUMENT: String = "--shot-out="
const SHOT_CAPTURE: Script = preload("res://tests/shots/shot_capture.gd")
const HEROINE: CharacterSelect.Choice = CharacterSelect.Choice.FEMALE
## Inclinação da câmera para a explosão perto e longe (a mira dela hoje é o AimDrone; a câmera só
## enquadra o alvo, com os valores da mira antiga).
const EXPLOSION_PITCH_NEAR: float = -0.45
const EXPLOSION_PITCH_FAR: float = 0.2
## Começo de cada tomada que fica fora do vídeo: o mundo em volta carrega e o corpo assenta.
const SETTLE_SECONDS: float = 2.0
const PROMPT_NODE_NAME: String = "Prompt"
const DEFAULT_FOV: float = 50.0
const GROUND_PROBE_TOP: float = 40.0
const GROUND_PROBE_BOTTOM: float = -20.0
const SHAKE_DECAY: float = 2.6
const SHAKE_OFFSET_METERS: float = 0.55
const SHAKE_SPEED: Vector3 = Vector3(27.0, 33.0, 21.0)
const RECORDING_QUALITY: Dictionary[GameSettings.Setting, int] = {
	GameSettings.Setting.MSAA: 3,
	GameSettings.Setting.SCREEN_SPACE_AA: 2,
	GameSettings.Setting.SHADOWS: 3,
	GameSettings.Setting.AMBIENT_OCCLUSION: 1,
	GameSettings.Setting.INDIRECT_LIGHT: 1,
	GameSettings.Setting.GLOW: 1,
}
## Passo da Mula em metros por segundo para cada clipe de andar ("mule_go").
const MULA_SPEEDS: Dictionary[String, float] = {"Walk": 2.0, "Run": 7.0}
const MOVE_ACTIONS: Array[StringName] = [&"move_forward", &"walk", &"sprint"]
const SPELL_NODE_NAMES: Array[String] = ["ExplosionSpell", "FireballSpell", "CleaveSpell"]
const MOOD_BY_NAME: Dictionary[String, FaceAnimator.Mood] = {
	"neutral": FaceAnimator.Mood.NEUTRAL,
	"happy": FaceAnimator.Mood.HAPPY,
	"focused": FaceAnimator.Mood.FOCUSED,
	"effort": FaceAnimator.Mood.EFFORT,
	"pain": FaceAnimator.Mood.PAIN,
	"surprised": FaceAnimator.Mood.SURPRISED,
	"sad": FaceAnimator.Mood.SAD,
}

@export var hub: Hub

var _player: PlayerController
var _model: CharacterModel
var _camera_yaw: PlayerCamera
var _camera_pitch: Node3D
var _streamer: WildsStreamer
var _mula: MulaSemCabeca
var _camera: Camera3D = Camera3D.new()
var _shots: Array[Dictionary] = []
var _shot_index: int = -1
var _shot_elapsed: float = 0.0
var _total_elapsed: float = 0.0
var _next_event: int = 0
## Base da tomada: chão no lugar da heroína, rumo para onde ela olha (frente local = +Z).
var _frame: Transform3D = Transform3D.IDENTITY
var _is_grounded: bool = false
var _mula_start: Vector3 = Vector3.ZERO
var _mula_end: Vector3 = Vector3.ZERO
var _mula_move_start: float = 0.0
var _mula_move_duration: float = 0.0
var _mula_has_explicit_facing: bool = false
var _mula_facing_yaw: float = 0.0
## Clipe de andar da Mula em curso; ao chegar ela volta ao Idle.
var _mula_moving_animation: StringName = &""
var _shake_amount: float = 0.0
var _event_players: Dictionary[String, Callable] = {
	"walk": _play_hold.bind([&"move_forward", &"walk"] as Array[StringName]),
	"run": _play_hold.bind([&"move_forward"] as Array[StringName]),
	"sprint": _play_hold.bind([&"move_forward", &"sprint"] as Array[StringName]),
	"stop": _play_hold.bind([] as Array[StringName]),
	"charge": _charge,
	"release": _release,
	"mood": _set_mood,
	"turn": _turn_heroine,
	"mula_turbo": _set_mula_turbo,
	"time": _set_time_event,
	"mule": _show_mula,
	"mule_go": _send_mula,
	"mule_anim": _play_mula_animation,
	"mule_hide": _hide_mula,
	"meteors": _start_meteor_shower,
	"look_up": _look_up,
}


func _ready() -> void:
	var wanted: PackedStringArray = _read_wanted_shots()

	DisplayServer.window_set_position(OFFSCREEN_POSITION)
	hub.show_scenery()
	hub.preview_choice(HEROINE)
	_player = hub.get_node("Player") as PlayerController
	_connect_spell_shake()
	_model = _player.get_node("CharacterModel") as CharacterModel
	_camera_yaw = _player.get_node("CameraYaw") as PlayerCamera
	_camera_pitch = _camera_yaw.get_node("CameraPitch") as Node3D
	_streamer = hub.get_node("WildsStreamer") as WildsStreamer
	_mula = hub.get_node("MulaSemCabeca") as MulaSemCabeca
	_streamer.focus = _player
	_player.is_input_enabled = true
	_camera_yaw.set_collides(false)
	_camera.fov = DEFAULT_FOV
	_camera.far = OpenWorld.CAMERA_FAR
	hub.add_child(_camera)
	_camera.make_current()

	for prompt in hub.find_children(PROMPT_NODE_NAME, "Label3D", true, false):
		(prompt as Node3D).hide()

	for setting in RECORDING_QUALITY:
		GameSettings.choose(setting, RECORDING_QUALITY[setting])

	for shot in CalmStormShots.all_shots():
		if wanted.is_empty() or shot["name"] in wanted:
			_shots.append(shot)

	if SHOT_ARGUMENT in " ".join(OS.get_cmdline_user_args()):
		_add_shot_capture()

	_start_shot(0)


func _physics_process(delta: float) -> void:
	var shot: Dictionary = _shots[_shot_index]
	var play_seconds: float = _shot_elapsed - SETTLE_SECONDS
	var duration: float = float(shot["seconds"])

	_shot_elapsed += delta
	_total_elapsed += delta
	_shake_amount = maxf(_shake_amount - SHAKE_DECAY * delta, 0.0)

	if not _is_grounded or play_seconds < 0.0:
		_try_ground()

	_camera.make_current()
	_update_mula(shot, play_seconds)
	_move_camera(shot, clampf(play_seconds / duration, 0.0, 1.0))

	if play_seconds >= 0.0:
		_fire_due_events(shot, play_seconds)

	if play_seconds < duration:
		return

	if _shot_index + 1 < _shots.size():
		_start_shot(_shot_index + 1)
	else:
		get_tree().quit()


## Duração de cada tomada no vídeo cru, com a espera do começo (a edição usa a mesma conta).
static func raw_seconds(shot: Dictionary) -> float:
	return SETTLE_SECONDS + float(shot["seconds"])


## Recebe o tranco das magias ao acertarem (explosão, bola de fogo e corte).
func shake(amount: float) -> void:
	_shake_amount = maxf(_shake_amount, clampf(amount, 0.0, 1.4))


func _connect_spell_shake() -> void:
	var explosion: ExplosionSpell = _player.get_node("ExplosionSpell") as ExplosionSpell
	var fireball: FireballSpell = _player.get_node("FireballSpell") as FireballSpell
	var cleave: CleaveSpell = _player.get_node("CleaveSpell") as CleaveSpell

	explosion.blasted.connect(_on_spell_impact)
	fireball.exploded.connect(_on_spell_impact)
	cleave.cut.connect(_on_spell_impact)


func _on_spell_impact(impact: Impact) -> void:
	shake(clampf(impact.energy / 2200.0, 0.25, 1.35))


func _start_shot(index: int) -> void:
	var shot: Dictionary = _shots[index]
	var spot: Vector2 = shot["spot"]
	var yaw: float = deg_to_rad(float(shot["facing"]))
	var mood_name: String = shot.get("mood", "neutral")

	_shot_index = index
	_shot_elapsed = 0.0
	_next_event = 0
	_shake_amount = 0.0
	_hold([])
	_cancel_all_spells()
	print("SHOT %s raw=%.2f" % [shot["name"], raw_seconds(shot)])
	hub.set_time_of_day(float(shot["time"]))
	_camera.fov = float(shot.get("fov", DEFAULT_FOV))
	_frame = Transform3D(Basis(Vector3.UP, yaw), Vector3(spot.x, 0.0, spot.y))
	_is_grounded = false
	_try_ground()
	_model.global_rotation.y = yaw
	_camera_yaw.global_rotation.y = yaw + PI
	_camera_pitch.rotation.x = 0.0
	_model.rest_expression(MOOD_BY_NAME.get(mood_name, FaceAnimator.Mood.NEUTRAL))
	_setup_mula(shot)


## Acha o chão com colisão pronta no lugar e segura a heroína nele durante o assentamento.
func _try_ground() -> void:
	var solid_ground: float = _solid_ground_height_at(_frame.origin.x, _frame.origin.z)
	var preview_ground: float = _streamer.height_at(_frame.origin.x, _frame.origin.z)

	if is_finite(solid_ground):
		_is_grounded = true
		_frame.origin.y = solid_ground
	elif is_finite(preview_ground):
		_frame.origin.y = preview_ground

	_player.global_position = _frame.origin + Vector3.UP * 0.1
	_player.velocity = Vector3.ZERO


func _solid_ground_height_at(world_x: float, world_z: float) -> float:
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		Vector3(world_x, GROUND_PROBE_TOP, world_z),
		Vector3(world_x, GROUND_PROBE_BOTTOM, world_z),
		Destruction.WORLD_LAYER
	)
	var hit: Dictionary = _player.get_world_3d().direct_space_state.intersect_ray(query)

	if hit.has("position"):
		return (hit["position"] as Vector3).y

	return NAN


func _ground_height_at(world_x: float, world_z: float) -> float:
	var wilds_height: float = _streamer.height_at(world_x, world_z)

	if is_finite(wilds_height):
		return wilds_height

	return _solid_ground_height_at(world_x, world_z)


## Câmera entre as poses da tomada (2 ou mais pares [olho, alvo], espaçados igualmente no tempo).
func _move_camera(shot: Dictionary, progress: float) -> void:
	var poses: Array = shot["camera"]
	var span_count: int = maxi(poses.size() - 1, 1)
	var scaled: float = clampf(progress, 0.0, 1.0) * span_count
	var segment: int = mini(int(scaled), span_count - 1)
	var local_t: float = scaled - segment
	var is_linear: bool = shot.get("ease", "smooth") == "linear"
	var factor: float = local_t if is_linear else smoothstep(0.0, 1.0, local_t)
	var eye: Vector3 = (poses[segment][0] as Vector3).lerp(poses[segment + 1][0], factor)
	var target: Vector3 = (poses[segment][1] as Vector3).lerp(poses[segment + 1][1], factor)
	var anchor: Transform3D = _camera_anchor(shot)
	var jitter: Vector3 = _shake_offset()

	_camera.global_position = anchor * eye + jitter
	_camera.look_at(anchor * target + jitter * 0.5)


func _camera_anchor(shot: Dictionary) -> Transform3D:
	if shot.get("follow_player", false):
		return Transform3D(_frame.basis, _player.global_position)

	return _frame


func _shake_offset() -> Vector3:
	var strength: float

	if _shake_amount <= 0.001:
		return Vector3.ZERO

	strength = _shake_amount * _shake_amount * SHAKE_OFFSET_METERS

	return Vector3(
		sin(_total_elapsed * SHAKE_SPEED.x) * strength,
		cos(_total_elapsed * SHAKE_SPEED.y) * strength,
		sin(_total_elapsed * SHAKE_SPEED.z) * strength * 0.5
	)


## Cada tomada começa sem a Mula; os eventos "mule" e "mule_go" a trazem.
func _setup_mula(_shot: Dictionary) -> void:
	_hide_mula([])
	_mula_move_duration = 0.0


func _update_mula(_shot: Dictionary, play_seconds: float) -> void:
	var progress: float
	var local_position: Vector3
	var travel: Vector3

	if not _mula.visible:
		return

	if _mula_move_duration <= 0.0 or _mula_start.is_equal_approx(_mula_end):
		_place_mula_at_local(_mula_start, Vector3.ZERO)

		return

	progress = clampf((play_seconds - _mula_move_start) / _mula_move_duration, 0.0, 1.0)
	local_position = _mula_start.lerp(_mula_end, progress)
	travel = _mula_end - _mula_start
	_place_mula_at_local(local_position, travel)

	if progress >= 1.0 and not _mula_moving_animation.is_empty():
		_mula_moving_animation = &""
		_mula.play_animation(MulaSemCabeca.IDLE_ANIMATION)


func _place_mula_at_local(local_position: Vector3, local_travel: Vector3) -> void:
	var world_position: Vector3 = _frame * local_position
	var ground: float = _ground_height_at(world_position.x, world_position.z)
	var world_travel: Vector3

	if is_finite(ground):
		world_position.y = ground

	_mula.global_position = world_position

	if _mula_has_explicit_facing:
		_mula.global_rotation.y = _mula_facing_yaw

		return

	if local_travel.length_squared() > 0.01:
		world_travel = _frame.basis * local_travel
		_mula.global_rotation.y = atan2(world_travel.x, world_travel.z)

		return

	world_travel = _player.global_position - world_position
	_mula.global_rotation.y = atan2(world_travel.x, world_travel.z)


func _fire_due_events(shot: Dictionary, play_seconds: float) -> void:
	var events: Array = shot.get("events", [])

	while _next_event < events.size() and play_seconds >= float(events[_next_event][0]):
		var event: Array = events[_next_event]

		_event_players[event[1]].call(event.slice(2))
		_next_event += 1


func _play_hold(_arguments: Array, held: Array) -> void:
	_hold(held)


func _hold(held: Array) -> void:
	for action in MOVE_ACTIONS:
		Input.action_release(action)

	for action: StringName in held:
		Input.action_press(action)


func _cancel_all_spells() -> void:
	for spell_name in SPELL_NODE_NAMES:
		var spell: Node = _player.get_node_or_null(spell_name)

		if spell != null and spell.has_method(&"cancel"):
			spell.cancel()


## [nome do nó da magia, alvo no espaço da base]: vira câmera do jogo e corpo para o alvo e carrega.
func _charge(arguments: Array) -> void:
	var spell: Node = _player.get_node(arguments[0] as String)
	var target: Vector3 = _frame * (arguments[1] as Vector3)
	var from: Vector3 = _player.global_position + Vector3.UP * 1.6
	var flat: Vector3 = Vector3(target.x - from.x, 0.0, target.z - from.z)
	var pitch: float = atan2(target.y - from.y, maxf(flat.length(), 0.01))

	_hold([])

	if spell is ExplosionSpell:
		var distance_share: float = clampf(
			inverse_lerp(
				ExplosionSpell.FULL_CAST_DISTANCE, ExplosionSpell.MAX_CAST_DISTANCE, flat.length()
			),
			0.0,
			1.0
		)

		pitch = lerpf(EXPLOSION_PITCH_NEAR, EXPLOSION_PITCH_FAR, distance_share)

	_model.global_rotation.y = atan2(flat.x, flat.z)
	_camera_yaw.global_rotation.y = atan2(-flat.x, -flat.z)
	_camera_pitch.rotation.x = pitch

	if spell.has_method(&"aim_at"):
		spell.aim_at(target)

	(_player.get_node("SpellCaster") as SpellCaster).aim_at(target)
	QuickCharge.begin(spell)


func _release(arguments: Array) -> void:
	_player.get_node(arguments[0] as String).release()


func _set_mood(arguments: Array) -> void:
	var mood_name: String = arguments[0] as String

	_model.rest_expression(MOOD_BY_NAME.get(mood_name, FaceAnimator.Mood.NEUTRAL))


func _turn_heroine(arguments: Array) -> void:
	var yaw: float = deg_to_rad(float(arguments[0]))

	_model.global_rotation.y = yaw
	_camera_yaw.global_rotation.y = yaw + PI


func _play_mula_animation(arguments: Array) -> void:
	_mula.play_animation(StringName(arguments[0] as String))


## [lugar na base, rumo em graus na base]: mostra a Mula parada ali.
func _show_mula(arguments: Array) -> void:
	_mula.visible = true
	_mula.has_rider = true
	_mula.is_airborne = false
	_mula_start = arguments[0] as Vector3
	_mula_end = _mula_start
	_mula_move_duration = 0.0
	_mula_moving_animation = &""
	_mula_has_explicit_facing = true
	_mula_facing_yaw = _frame.basis.get_euler().y + deg_to_rad(float(arguments[1]))
	_place_mula_at_local(_mula_start, Vector3.ZERO)
	_mula.play_animation(MulaSemCabeca.IDLE_ANIMATION)


## [destino na base, clipe "Walk"/"Run"]: a Mula vai até lá no passo do clipe.
func _send_mula(arguments: Array) -> void:
	var animation_name: String = arguments[1] as String

	_mula_start = _frame.affine_inverse() * _mula.global_position
	_mula_start.y = 0.0
	_mula_end = arguments[0] as Vector3
	_mula_move_start = _shot_elapsed - SETTLE_SECONDS
	_mula_move_duration = _mula_start.distance_to(_mula_end) / MULA_SPEEDS.get(animation_name, 2.0)
	_mula_has_explicit_facing = false
	_mula_moving_animation = StringName(animation_name)
	_mula.play_animation(_mula_moving_animation)


func _hide_mula(_arguments: Array) -> void:
	_mula.visible = false
	_mula.set_turbo(false)


func _set_mula_turbo(arguments: Array) -> void:
	_mula.set_turbo(bool(arguments[0]))


func _start_meteor_shower(_arguments: Array) -> void:
	hub.start_meteor_shower()


func _look_up(arguments: Array) -> void:
	_hold([])
	_camera_pitch.rotation.x = deg_to_rad(float(arguments[0]))


func _set_time_event(arguments: Array) -> void:
	hub.set_time_of_day(float(arguments[0]))


func _add_shot_capture() -> void:
	var capture: Node = Node.new()

	capture.name = "ShotCapture"
	capture.set_script(SHOT_CAPTURE)
	add_child(capture)


func _read_wanted_shots() -> PackedStringArray:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with(SHOTS_ARGUMENT):
			return argument.trim_prefix(SHOTS_ARGUMENT).split(",")

	return PackedStringArray()
