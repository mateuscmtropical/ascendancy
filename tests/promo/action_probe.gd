extends Node
## Prova curta do HeroPilot + CineRig antes do vídeo: corrida, pulo, combo, bola de fogo,
## chamar a Mula, montar, galopar, levantar voo e turbo, tudo por entradas de verdade. Imprime
## onde a heroína está e quanto a lente ficou tapada. Gravar:
## env RECORD_FPS=60 bash tools_src/record.sh tests/promo/action_probe.tscn <saida.avi>

const OFFSCREEN_POSITION: Vector2i = Vector2i(-20000, -20000)
const START: Vector2 = Vector2(360.0, -36.0)
const GROUND_PROBE_TOP: float = 120.0
const GROUND_PROBE_BOTTOM: float = -40.0
const SETTLE_SECONDS: float = 2.0
const END_SECONDS: float = 42.0

@export var hub: Hub

var _player: PlayerController
var _pilot: HeroPilot = HeroPilot.new()
var _rig: CineRig = CineRig.new()
var _streamer: WildsStreamer
var _elapsed: float = 0.0
var _next_step: int = 0
var _origin: Vector3 = Vector3.ZERO
var _steps: Array[Array] = []


func _ready() -> void:
	DisplayServer.window_set_position(OFFSCREEN_POSITION)
	hub.show_scenery()
	hub.preview_choice(CharacterSelect.Choice.FEMALE)
	hub.set_time_of_day(0.35)
	_player = hub.get_node("Player") as PlayerController
	_streamer = hub.get_node("WildsStreamer") as WildsStreamer
	_streamer.focus = _player
	_pilot.setup(_player)
	add_child(_pilot)
	_rig.far = OpenWorld.CAMERA_FAR
	hub.add_child(_rig)
	_rig.make_current()
	_rig.exclude_from_occlusion([_player.get_rid()])
	_rig.ground_height = _ground_height_at
	_place_player()
	_steps = _build_steps()


func _physics_process(delta: float) -> void:
	_elapsed += delta

	if _elapsed < SETTLE_SECONDS:
		_place_player()

		return

	while _next_step < _steps.size() and _elapsed >= float(_steps[_next_step][0]):
		(_steps[_next_step][1] as Callable).call()
		_next_step += 1

	_pilot.advance(delta)
	_rig.advance(delta)

	if Engine.get_physics_frames() % 60 == 0:
		print(
			(
				"PROBE t=%.1f pos=%s fly=%s ride=%s occluded=%.2f"
				% [
					_elapsed,
					_player.global_position.snapped(Vector3.ONE * 0.1),
					_player.is_flying,
					_player.is_riding(),
					_rig.occluded_seconds,
				]
			)
		)

	if _elapsed >= END_SECONDS:
		get_tree().quit()


func _place_player() -> void:
	var ground: float = _ground_height_at(START.x, START.y)

	if not is_finite(ground):
		return

	_origin = Vector3(START.x, ground, START.y)
	_player.global_position = _origin + Vector3.UP * 0.1
	_player.velocity = Vector3.ZERO
	_rig.play({"mode": "chase", "distance": 5.0, "height": 2.0}, _player, PI)


func _ground_height_at(world_x: float, world_z: float) -> float:
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		Vector3(world_x, GROUND_PROBE_TOP, world_z),
		Vector3(world_x, GROUND_PROBE_BOTTOM, world_z),
		Destruction.WORLD_LAYER
	)
	var hit: Dictionary = _player.get_world_3d().direct_space_state.intersect_ray(query)

	if hit.has("position"):
		return (hit["position"] as Vector3).y

	return _streamer.terrain.height_at(world_x, world_z)


func _at(offset: Vector3) -> Vector3:
	return _origin + offset


func _build_steps() -> Array[Array]:
	return [
		[2.0, _pilot.go_to.bind([_at(Vector3(0, 0, -30)), _at(Vector3(15, 0, -55))], "run")],
		[
			2.0,
			_rig.play.bind({"mode": "side", "side": 6.0, "height": 1.2, "lag": 0.25}, _player, PI)
		],
		[5.0, _pilot.tap.bind(&"jump")],
		[
			8.0,
			_rig.play.bind(
				{"mode": "lead", "distance": 6.0, "height": 1.0, "lag": 0.2}, _player, PI
			)
		],
		[11.0, _pilot.stop],
		[11.2, _pilot.tap.bind(&"attack_punch")],
		[11.6, _pilot.tap.bind(&"attack_punch")],
		[12.0, _pilot.tap.bind(&"attack_kick")],
		[
			11.0,
			_rig.play.bind(
				{"mode": "orbit", "distance": 4.0, "height": 1.5, "deg_per_second": 35.0},
				_player,
				PI
			)
		],
		[13.5, _pilot.cast.bind(2, _at(Vector3(20, 2, -70)), 1.2)],
		[
			13.5,
			_rig.play.bind(
				{
					"mode": "crane",
					"from": Vector3(1.2, 1.6, -3.0),
					"to": Vector3(2.5, 3.5, -7.0),
					"seconds": 4.0
				},
				_player,
				PI
			)
		],
		[18.0, _pilot.tap.bind(&"summon_mount")],
		[18.0, _rig.play.bind({"mode": "chase", "distance": 7.0, "height": 3.0}, _player, PI)],
		[19.0, _pilot.mount_when_near],
		[25.0, _pilot.go_to.bind([_at(Vector3(-20, 0, -40)), _at(Vector3(-40, 0, -90))], "run")],
		[25.0, _rig.play.bind({"mode": "side", "side": -8.0, "height": 2.0}, _player, PI)],
		[29.0, _pilot.double_tap.bind(&"jump")],
		[29.5, _pilot.go_to.bind([_at(Vector3(-60, 40, -160)), _at(Vector3(0, 70, -260))], "trot")],
		[29.5, _rig.play.bind({"mode": "chase", "distance": 12.0, "height": 5.0}, _player, PI)],
		[33.0, _pilot.double_tap.bind(&"sprint")],
	]
