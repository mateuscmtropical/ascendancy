extends "res://tests/shots/place_bench.gd"
## One blow of the forsworn knight filmed in his own hall with sound (Movie Maker): he runs from
## RUN_FROM metres at a hero who stands still and gives the blow asked for, once for each camera.
## The same run in any version of him: what a change did to the blow is seen side by side.
## Arguments: --blow=<move> [--then=<move>,...: what runs into it], [--takes=side,close,hero,miss],
## [--from=2.8: metres at which the blow starts], [--phase=2: that phase, the sword in his hands].
## Prints "CUES take first_frame last_frame" and "MARK what frame" for every blow that lands.

const RUN_FROM: float = 13.0
const TAKE_SECONDS: float = 5.5
## Seconds of standing before he comes, and the pause that keeps him from choosing a blow himself.
const STILL_SECONDS: float = 0.4
const NEVER: int = 1000
const HERO_SPOT: Vector3 = Vector3(156, 0, 298)
## The eye beside the way of the run: metres to the side and up, and how fast it goes after him.
const EYES_BY_TAKE: Dictionary[String, Vector3] = {
	"side": Vector3(6.6, 1.5, 48.0),
	"miss": Vector3(6.6, 1.5, 48.0),
	"close": Vector3(3.6, 1.3, 52.0),
}
const EYE_EASE: float = 7.0

var _boss: Boss
var _lens: Camera3D = Camera3D.new()
var _take: String = ""
var _way: Vector3
var _blow: StringName
var _next: PackedStringArray = []
var _is_coming: bool = false


func _run_route() -> void:
	var takes: PackedStringArray = _arguments.get("--takes", "side,close,hero").split(",")

	(_player.find_children("*", "Vitals", true, false)[0] as Vitals).god_mode = true
	add_child(_lens)
	AudioServer.set_bus_mute(AudioServer.get_bus_index(&"Music"), true)

	for layer: CanvasLayer in _hub.find_children("*", "CanvasLayer", true, false):
		layer.visible = false

	await _wake_him()

	for take in takes:
		await _film(take)


## He sits until the hero is inside; then he rises, and from then on he only does what he is told.
func _wake_him() -> void:
	var keep: Node3D = _keep()

	_player.is_input_enabled = false
	await _stand(keep.to_global(HERO_SPOT))
	_player.set_physics_process(true)
	_boss = (keep.get_node("BossFight") as BossFight).boss
	_way = (_boss.arena_center - _player.global_position).normalized() * Vector3(1.0, 0.0, 1.0)
	_boss.landed.connect(_mark)

	while _boss.state() != Boss.State.CHASE:
		_player.global_position = _boss.arena_center - _way * RUN_FROM * 0.5
		await get_tree().physics_frame

	if _arguments.get("--phase", "1") != "1":
		_boss.phase = int(_arguments["--phase"])
		_boss._weapon = KnightArms.SWORD
		_boss._boss_body().arm(KnightArms.SWORD)


func _film(take: String) -> void:
	var first: int

	_is_coming = false
	_boss._enter(Boss.State.CHASE)
	_boss._boss_body().settle()
	_boss._pause = NEVER
	_boss.global_position = _boss.arena_center + _way * RUN_FROM * 0.5
	_boss.global_rotation.y = atan2(-_way.x, -_way.z)
	_player.global_position = _boss.arena_center - _way * RUN_FROM * 0.5
	_player.get_node("CharacterModel").global_rotation.y = atan2(_way.x, _way.z)
	_blow = StringName(_arguments["--blow"])
	_next = _arguments.get("--then", "").split(",", false)
	_take = take
	_boss.set_physics_process(false)

	if take == "hero":
		_camera().look_toward(_boss.global_position + Vector3.UP * 1.4)
		_camera().make_current()
	else:
		_place_eye(1.0)
		_lens.make_current()

	await get_tree().create_timer(1.2).timeout
	first = Engine.get_process_frames()
	await get_tree().create_timer(STILL_SECONDS).timeout
	_boss.set_physics_process(true)
	_is_coming = true
	await get_tree().create_timer(TAKE_SECONDS).timeout
	print("CUES %s %d %d" % [take, first, Engine.get_process_frames()])


func _physics_process(_delta: float) -> void:
	if not _is_coming:
		return

	if _boss.state() == Boss.State.CHASE:
		_boss._pause = NEVER

		if _blow != &"" and _gap() <= _arguments.get("--from", "2.8").to_float():
			print("MARK %s starts %d" % [_blow, Engine.get_process_frames()])
			_boss._start_move(_blow)
			_blow = &""

			# he strikes the air: the hero is no longer there
			if _take == "miss":
				_player.global_position += _way.cross(Vector3.UP) * 4.0

		return

	if _boss.state() == Boss.State.MOVE and _boss._strikes_done >= _boss._move["strikes"].size():
		_go_on()


## Out of the blow into the next one asked for, when its own time comes; with none, he stops.
func _go_on() -> void:
	var stop: float = _boss._move["strikes"][-1].x + _boss._move.get("carry", Boss.CUT_SPAN.y)

	# no chain of his own choosing
	_boss._chain = NEVER

	if (
		not _next.is_empty()
		and _boss.move_seconds() >= stop - 1.5 / Engine.physics_ticks_per_second
	):
		_boss._start_move(StringName(_next[0]), true)
		_next.remove_at(0)


func _process(delta: float) -> void:
	if _take in EYES_BY_TAKE:
		_place_eye(minf(EYE_EASE * delta, 1.0))


func _place_eye(share: float) -> void:
	var eye: Vector3 = EYES_BY_TAKE[_take]
	var seen: Vector3 = _boss.global_position - _way * 0.7
	var spot: Vector3 = seen + _way.cross(Vector3.UP) * eye.x + Vector3.UP * eye.y

	_lens.fov = eye.z
	_lens.global_position = _lens.global_position.lerp(spot, share)
	_lens.look_at(_lens.global_position - _way.cross(Vector3.UP) * eye.x + Vector3.DOWN * 0.35)


func _gap() -> float:
	return _boss.global_position.distance_to(_player.global_position)


func _mark(_strike: Vector4) -> void:
	print("MARK lands %d" % Engine.get_process_frames())
