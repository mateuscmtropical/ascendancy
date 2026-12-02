class_name WorldActionDirector
extends Node
## Vídeo "Hearth and Steel" v2: a heroína jogada de verdade pelo mundo todo (vila, fazenda, campos,
## rios, voo na Mula, combate, as três magias) com a câmera de cinema CineRig. Tudo que ela faz
## passa pelo HeroPilot (entradas do jogo), então cada passo, golpe, montaria e voo toca o clipe
## de verdade. A tabela das tomadas é do diretor de arte (WorldActionShots); aqui só se executa:
## cada tomada assenta SETTLE_SECONDS parada no lugar (cortado na edição), roda "lead_in" segundos
## antes do song_in (já em movimento no corte) e segue até song_out + TAIL_SECONDS.
## Gravar: env RECORD_FPS=60 bash tools_src/record.sh tests/promo/world_action.tscn <raw.avi>
## [--shots=a,b]. Cada tomada imprime "SHOT nome raw=s lead=s" e, no fim, "OCCLUDED nome s".

const OFFSCREEN_POSITION: Vector2i = Vector2i(-20000, -20000)
const SHOTS_ARGUMENT: String = "--shots="
const HEROINE: CharacterSelect.Choice = CharacterSelect.Choice.FEMALE
const SETTLE_SECONDS: float = 2.0
const TAIL_SECONDS: float = 0.5
const GROUND_PROBE_TOP: float = 400.0
const GROUND_PROBE_BOTTOM: float = -60.0
const GROUND_CHECK_REACH: float = 40.0
const GROUND_WAIT_LIMIT: float = 30.0
const CUES_ARGUMENT: String = "--cues="
const CLEANUP_TIMES: PackedFloat32Array = [0.6, 1.2, 1.8]
const MOUNT_SIDE: Vector3 = Vector3(1.6, 0.0, 0.4)
const MULA_PARK_DISTANCE: float = 40.0
## Montada no ar: sobe segurando o pulo por este tempo no fim do assentamento.
const AIRBORNE_CLIMB_SECONDS: float = 1.2
const CLEAR_SKY_CLOUDS: float = 0.08
## Padrão do uniform cloud_coverage do sky.gdshader (o material não o define).
const SHADER_DEFAULT_CLOUDS: float = 0.48
## "sky" da tabela: evento do céu forçado na tomada ("meteors" começa a chuva no assentamento).
const FORCED_SKY: Dictionary[String, DayNightCycle.ForcedEvent] = {
	"none": DayNightCycle.ForcedEvent.NONE,
	"eclipse": DayNightCycle.ForcedEvent.SOLAR_ECLIPSE,
	"blood_moon": DayNightCycle.ForcedEvent.LUNAR_ECLIPSE,
	"meteors": DayNightCycle.ForcedEvent.NONE,
}

@export var hub: Hub

var _player: PlayerController
var _streamer: WildsStreamer
var _mula: MulaSemCabeca
var _mula_mount: MulaMount
var _day_night: DayNightCycle
var _sky_material: ShaderMaterial
var _default_clouds: float = 0.48
var _pilot: HeroPilot = HeroPilot.new()
var _rig: CineRig = CineRig.new()
var _look: CinemaLook = CinemaLook.new()
var _take_seconds: float = 0.0
var _ground_wait: float = 0.0
var _is_cued: bool = false
var _qa: ShotQa = ShotQa.new()
var _cue_file: FileAccess
var _shots: Array[Dictionary] = []
var _shot_index: int = -1
var _elapsed: float = 0.0
var _next_event: int = 0
var _next_camera: int = 0
## Base da tomada: chão no lugar de partida, rumo de partida (frente local = +Z, direita = -X).
var _frame: Transform3D = Transform3D.IDENTITY
var _verbs: Dictionary[String, Callable] = {
	"go": _go,
	"tap": _tap,
	"hold": _hold,
	"double_tap": _double_tap,
	"cast": _cast,
	"face": _face,
	"mount": _mount,
	"dismount": _dismount,
	"mood": _mood,
	"look_up": _look_up,
	"shake": _shake,
	"meteors": _meteors,
}
var _starts: Dictionary[String, Callable] = {
	"foot": _start_on_foot,
	"mounted": _start_mounted,
	"flying_mounted": _start_flying_mounted,
}


func _ready() -> void:
	var wanted: PackedStringArray = _read_wanted_shots()

	DisplayServer.window_set_position(OFFSCREEN_POSITION)
	hub.show_scenery()
	hub.preview_choice(HEROINE)
	_player = hub.get_node("Player") as PlayerController
	_streamer = hub.get_node("WildsStreamer") as WildsStreamer
	_mula = hub.get_node("MulaSemCabeca") as MulaSemCabeca
	_mula_mount = _mula.get_node("MountReach") as MulaMount
	_day_night = hub.get_node("DayNight") as DayNightCycle
	_sky_material = _player.get_world_3d().environment.sky.sky_material as ShaderMaterial
	_default_clouds = (
		_sky_material.get_shader_parameter(&"cloud_coverage")
		if (_sky_material.get_shader_parameter(&"cloud_coverage") != null)
		else SHADER_DEFAULT_CLOUDS
	)
	_streamer.focus = _player
	_pilot.setup(_player)
	add_child(_pilot)
	_rig.far = OpenWorld.CAMERA_FAR
	_rig.ground_height = ground_height_at
	_rig.add_to_group(Destruction.SHAKE_GROUP)
	hub.add_child(_rig)
	_rig.make_current()
	_rig.exclude_from_occlusion([_player.get_rid()])
	_rig.add_blockers(hub.get_node("Trees").get_children() + hub.get_node("Lamps").get_children())

	add_child(_look)
	_look.setup(hub, _player, _rig)
	_open_cue_file()

	for shot in WorldActionShots.all_shots():
		if wanted.is_empty() or shot["name"] in wanted:
			_shots.append(shot)

	_start_shot(0)


func _physics_process(delta: float) -> void:
	var shot: Dictionary
	var song_seconds: float

	if _shot_index < 0 or _shot_index >= _shots.size():
		return

	shot = _shots[_shot_index]
	_take_seconds += delta
	_elapsed += delta

	if _elapsed < SETTLE_SECONDS:
		_clear_leftovers_at(_elapsed - delta, _elapsed)
		_settle(shot)
		_wait_for_ground(shot, delta)

		return

	if not _is_cued:
		_write_cue(shot)

	_qa.measure_stillness(_player.global_position, delta, _pilot.is_steering())
	_rig.moving_blocker = null if _player.is_riding() else _mula

	song_seconds = _elapsed - SETTLE_SECONDS - lead_in_of(shot)
	_fire_due_cameras(shot, song_seconds)
	_fire_due_events(shot, song_seconds)
	_pilot.advance(delta)
	_rig.advance(delta)

	if _elapsed >= raw_seconds(shot):
		print("QA %s %s" % [shot["name"], _qa.summary(_rig)])
		_start_shot(_shot_index + 1)


## O que a tomada anterior quebrou ou queimou e ainda estava caindo (a bola de fogo no ar, a lava)
## chega depois da troca: o mundo volta inteiro de novo em CLEANUP_TIMES do assentamento.
func _clear_leftovers_at(before: float, now: float) -> void:
	for moment in CLEANUP_TIMES:
		if before < moment and moment <= now:
			_clear_leftovers()


func _clear_leftovers() -> void:
	Destruction.restore_world(get_tree())


## Longe do último lugar o chão do mundo ainda está carregando: o assentamento só começa a contar
## com colisão firme debaixo dela (senão ela cai pelo terreno no primeiro quadro).
func _wait_for_ground(shot: Dictionary, delta: float) -> void:
	var origin: Vector3 = _frame.origin
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		origin + Vector3.UP * GROUND_CHECK_REACH,
		origin + Vector3.DOWN * GROUND_CHECK_REACH,
		Destruction.WORLD_LAYER
	)

	if not _player.get_world_3d().direct_space_state.intersect_ray(query).is_empty():
		return

	_elapsed = 0.0
	_ground_wait += delta

	if _ground_wait > GROUND_WAIT_LIMIT:
		push_error("no ground under %s after %.0f s" % [shot["name"], _ground_wait])
		_ground_wait = 0.0


## Onde, no vídeo bruto, começa a parte útil de cada tomada (fim do assentamento): o corte e a
## revisão leem isto em vez de somar durações, porque a espera pelo chão varia.
func _write_cue(shot: Dictionary) -> void:
	_is_cued = true
	print("CUE %s %.4f" % [shot["name"], _take_seconds])

	if _cue_file != null:
		_cue_file.store_line("%s %.4f" % [shot["name"], _take_seconds])
		_cue_file.flush()


static func lead_in_of(shot: Dictionary) -> float:
	return float(shot.get("lead_in", 0.0))


## Duração gravada da tomada (assentamento + entrada + trecho da música + sobra).
static func raw_seconds(shot: Dictionary) -> float:
	var song_length: float = float(shot["song_out"]) - float(shot["song_in"])

	return SETTLE_SECONDS + lead_in_of(shot) + song_length + TAIL_SECONDS


func _open_cue_file() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with(CUES_ARGUMENT):
			_cue_file = FileAccess.open(argument.trim_prefix(CUES_ARGUMENT), FileAccess.WRITE)


## Chão de verdade (colisão) ou, sem ela ainda, o do ruído do terreno.
func ground_height_at(world_x: float, world_z: float) -> float:
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		Vector3(world_x, GROUND_PROBE_TOP, world_z),
		Vector3(world_x, GROUND_PROBE_BOTTOM, world_z),
		Destruction.WORLD_LAYER
	)
	var hit: Dictionary = _player.get_world_3d().direct_space_state.intersect_ray(query)

	if hit.has("position"):
		return (hit["position"] as Vector3).y

	return _streamer.terrain.height_at(world_x, world_z)


func _start_shot(index: int) -> void:
	var shot: Dictionary

	_shot_index = index

	if index >= _shots.size():
		get_tree().quit()

		return

	shot = _shots[index]
	_elapsed = 0.0
	_ground_wait = 0.0
	_qa = ShotQa.new()
	_is_cued = false
	_next_event = 0
	_next_camera = 0
	_pilot.release_all()

	if _player.is_riding():
		_mula_mount.toggle_ride(_player)

	_clear_leftovers()
	hub.set_time_of_day(float(shot["time"]))
	_set_sky(shot)
	print("SHOT %s raw=%.2f lead=%.2f" % [shot["name"], raw_seconds(shot), lead_in_of(shot)])
	_settle(shot)


func _set_sky(shot: Dictionary) -> void:
	var sky: String = shot.get("sky", "none")
	var clouds: float = CLEAR_SKY_CLOUDS if shot.get("clear_sky", false) else _default_clouds

	_day_night.forced_event = FORCED_SKY.get(sky, DayNightCycle.ForcedEvent.NONE)
	_sky_material.set_shader_parameter(&"cloud_coverage", clouds)

	if sky == "meteors":
		hub.start_meteor_shower()


## Segura a heroína parada no lugar enquanto o mundo em volta carrega; no fim monta ou levanta voo
## pelas entradas de verdade, para o primeiro quadro útil já estar em movimento.
func _settle(shot: Dictionary) -> void:
	var start: Callable = _starts[shot.get("start", "foot")]

	_frame = _frame_of(shot)
	start.call(shot)
	_rig.play(_first_camera(shot), _player, deg_to_rad(float(shot.get("facing_deg", 0.0))))


func _frame_of(shot: Dictionary) -> Transform3D:
	var place: Vector2 = _place_of(shot)
	var yaw: float = deg_to_rad(float(shot.get("facing_deg", 0.0)))
	var ground: float = ground_height_at(place.x, place.y)

	return Transform3D(Basis(Vector3.UP, yaw), Vector3(place.x, ground, place.y))


func _place_of(shot: Dictionary) -> Vector2:
	var marker: Node3D

	if not shot.has("place_node"):
		return shot["place"]

	marker = hub.find_child(shot["place_node"], true, false) as Node3D

	return Vector2(marker.global_position.x, marker.global_position.z)


## "mula_at" (ponto da tabela): onde a mula espera, longe da lente, enquanto ela anda a pé.
func _start_on_foot(shot: Dictionary) -> void:
	_put_player_at(_frame.origin)

	if shot.has("mula_at") and not _player.is_riding():
		_mula.global_position = _world(shot["mula_at"])


func _start_mounted(_shot: Dictionary) -> void:
	_put_player_at(_frame.origin)
	_mula.global_position = _frame * _local(MOUNT_SIDE)

	if not _player.is_riding():
		_mula_mount.toggle_ride(_player)


func _start_flying_mounted(shot: Dictionary) -> void:
	var climb_starts_at: float = SETTLE_SECONDS - AIRBORNE_CLIMB_SECONDS

	_start_mounted(shot)

	if (
		_elapsed >= climb_starts_at
		and _elapsed - get_physics_process_delta_time() < climb_starts_at
	):
		_pilot.double_tap(&"jump")
		_pilot.hold(&"jump", AIRBORNE_CLIMB_SECONDS)


func _put_player_at(point: Vector3) -> void:
	if _player.is_riding() and _elapsed > SETTLE_SECONDS - AIRBORNE_CLIMB_SECONDS:
		return

	_player.global_position = point + Vector3.UP * 0.1
	_player.velocity = Vector3.ZERO
	_player.get_node("CharacterModel").global_rotation.y = _frame.basis.get_euler().y
	(_player.get_node("CameraYaw") as Node3D).global_rotation.y = _frame.basis.get_euler().y + PI


## Ponto da tabela (x direita, y cima, z frente) para o espaço da base da tomada.
func _local(table_point: Vector3) -> Vector3:
	return Vector3(-table_point.x, table_point.y, table_point.z)


func _world(table_point: Vector3) -> Vector3:
	return _frame * _local(table_point)


func _first_camera(shot: Dictionary) -> Dictionary:
	var cameras: Array = shot.get("cameras", [])

	if cameras.is_empty():
		return {"mode": "chase"}

	return cameras[0][1]


func _fire_due_cameras(shot: Dictionary, song_seconds: float) -> void:
	var cameras: Array = shot.get("cameras", [])

	while _next_camera < cameras.size() and song_seconds >= float(cameras[_next_camera][0]):
		var move: Dictionary = _resolved_move(cameras[_next_camera][1])

		if _next_camera == 0:
			_rig.play(move, _player, _frame.basis.get_euler().y)
		else:
			_rig.blend_to(move, _player, _frame.basis.get_euler().y)

		_next_camera += 1


## Trilho e mira da tabela vêm no espaço da tomada: passam para o mundo aqui.
func _resolved_move(move: Dictionary) -> Dictionary:
	var resolved: Dictionary = move.duplicate()
	var points: Array = []

	if move.has("aim"):
		resolved["aim"] = _world(move["aim"])

	for point: Vector3 in move.get("points", []):
		points.append(_world(point))

	if move.has("points"):
		resolved["points"] = points

	return resolved


func _fire_due_events(shot: Dictionary, song_seconds: float) -> void:
	var events: Array = shot.get("events", [])

	while _next_event < events.size() and song_seconds >= float(events[_next_event][0]):
		var event: Array = events[_next_event]

		_verbs[event[1]].call(event.slice(2))
		_next_event += 1


func _go(arguments: Array) -> void:
	var points: Array = []

	for point: Vector3 in arguments[0]:
		points.append(_world(point))

	_pilot.go_to(points, arguments[1])


func _tap(arguments: Array) -> void:
	if arguments[0] == "summon_mount":
		_park_mula_nearby()

	_pilot.tap(StringName(arguments[0]))


## Antes de chamar: a Mula espera fora do quadro, atrás e ao lado, para o voo de chamada (arco do
## próprio jogo) durar pouco e cair dentro da tomada.
func _park_mula_nearby() -> void:
	var behind: Vector3 = _rig.global_position - _player.global_position
	var flat_behind: Vector3 = Vector3(behind.x, 0.0, behind.z).normalized()
	var spot: Vector3 = (
		_player.global_position
		+ flat_behind * MULA_PARK_DISTANCE
		+ flat_behind.cross(Vector3.UP) * 12.0
	)

	spot.y = ground_height_at(spot.x, spot.z)
	_mula.global_position = spot


func _hold(arguments: Array) -> void:
	_pilot.hold(StringName(arguments[0]), float(arguments[1]))


func _double_tap(arguments: Array) -> void:
	_pilot.double_tap(StringName(arguments[0]))


func _cast(arguments: Array) -> void:
	_pilot.cast(int(arguments[0]), _world(arguments[1]), float(arguments[2]))


func _face(arguments: Array) -> void:
	_pilot.face(_world(arguments[0]))


func _mount(_arguments: Array) -> void:
	_pilot.mount_when_near()


func _dismount(_arguments: Array) -> void:
	_pilot.tap(&"interact")


func _mood(arguments: Array) -> void:
	_pilot.set_mood(arguments[0])


func _look_up(arguments: Array) -> void:
	_pilot.look_up(float(arguments[0]))


func _shake(arguments: Array) -> void:
	_rig.shake(float(arguments[0]))


func _meteors(_arguments: Array) -> void:
	hub.start_meteor_shower()


func _read_wanted_shots() -> PackedStringArray:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with(SHOTS_ARGUMENT):
			return argument.trim_prefix(SHOTS_ARGUMENT).split(",")

	return PackedStringArray()
