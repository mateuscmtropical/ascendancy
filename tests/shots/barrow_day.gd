extends "res://tests/shots/action_bench.gd"
## A Old Barrow no jogo de verdade, com o herói de verdade. Argumentos (depois de --):
## --views=<nome:relógio,x,y,z,alvo x,alvo y,alvo z;...> --shot-out=<png>: fotos. O relógio vai em
## segundos desde o nascer do sol do primeiro dia; olho e alvo, no rumo dela, com a altura a partir
## do chão. [--hero=x,z[,altura]] põe o herói de pé ao lado dela, no mesmo rumo, para dar escala.
## --ride=<board,ramp,raid,pass>: o herói corre atrás e pula no cesto, sobe pela cauda na parada,
## luta com os goblins de noite, vê passar. Imprime RIDE com o lugar dele no tronco e CUE com os
## quadros de cada cena (gravar com --write-movie e cortar por eles).
## --measure: fps longe dela, na parada com e sem ela, ao lado dela andando e em cima dela.

const NOON_WALK: float = 500.0
const HOME_REST: float = 310.0
const NIGHT_WALK: float = 860.0
const STEP_LIMIT_SECONDS: float = 25.0
const NEAR: float = 0.45
const GROUND_FRAMES: int = 180
const GROUND_SLACK: float = 1.5
const FIGHT_REACH: float = 1.9
const FIGHT_SECONDS: float = 45.0
const DECK_WAY: Array[Vector2] = [
	Vector2(5.2, -15.8),
	Vector2(5.0, -13.2),
	Vector2(0.0, -12.8),
	Vector2(0.0, -5.6),
	Vector2(1.9, -3.0),
	Vector2(1.9, 5.0),
	Vector2(0.0, 6.3),
	Vector2(0.3, 9.0)
]
const TAIL_WAY: Array[Vector2] = [
	Vector2(0.0, -40.0), Vector2(0.0, -20.0), Vector2(0.0, -12.8), Vector2(0.0, -5.6)
]

var _barrow: OldBarrow
var _sky: DayNightCycle
var _eye: Camera3D = Camera3D.new()
var _scenes: Dictionary[String, Callable] = {
	"board": _board, "ramp": _climb_tail, "raid": _raid, "pass": _watch_pass
}


func _run_route() -> void:
	_barrow = (_hub.get_node("OpenWorld") as OpenWorld).barrow
	_sky = _hub.get_node("DayNight")
	_sky.time_scale = 0.0
	add_child(_eye)
	_eye.fov = 70.0
	_eye.far = OpenWorld.CAMERA_FAR

	for layer in _hub.find_children("*", "CanvasLayer", true, false):
		(layer as CanvasLayer).hide()

	# Bicho entre o herói e a câmera DELE fica transparente; a câmera da foto é outra.
	(_camera().find_children("*", "SightClearer", true, false)[0] as SightClearer)._left = INF

	for view in _arguments.get("--views", "").split(";", false):
		await _photograph(view.split(":")[0], view.split(":")[1].split_floats(","))

	for scene in _arguments.get("--ride", "").split(",", false):
		await _scenes[scene].call()

	if _arguments.has("--measure"):
		await _measure_barrow()


func _photograph(shot_name: String, numbers: PackedFloat64Array) -> void:
	var eye: Vector3

	_set_clock(numbers[0])
	_barrow.settle()
	_player.set_physics_process(false)
	_player.visible = _arguments.has("--hero")
	eye = _beside(Vector3(numbers[1], numbers[2], numbers[3]))
	_player.global_position = eye + Vector3.DOWN * 3.0

	if _player.visible:
		_player.global_position = _beside(_hero_spot())
		_player.set_physics_process(true)

	await _wait_until_settled()
	await get_tree().create_timer(2.0).timeout
	_eye.look_at_from_position(eye, _beside(Vector3(numbers[4], numbers[5], numbers[6])))
	_eye.make_current()

	for _frame in 4:
		await RenderingServer.frame_post_draw

	get_viewport().get_texture().get_image().save_png(
		"%s_%s.png" % [_arguments["--shot-out"].trim_suffix(".png"), shot_name]
	)
	print(
		(
			"SHOT %s desenhos=%d triangulos=%d"
			% [
				shot_name,
				RenderingServer.get_rendering_info(
					RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME
				),
				RenderingServer.get_rendering_info(
					RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME
				)
			]
		)
	)


func _hero_spot() -> Vector3:
	var spot: PackedFloat64Array = _arguments["--hero"].split_floats(",")

	return Vector3(spot[0], spot[2] if spot.size() > 2 else 0.3, spot[1])


func _board() -> void:
	await _start_scene(NOON_WALK, Vector3(6.4, 0.0, -36.0))
	await _go_until(_basket_spot, func() -> bool: return _barrow.basket.is_inside(_feet()), true)
	_report("no cesto")
	await _until(func() -> bool: return _barrow.basket.share >= 1.0)
	_report("em cima")
	await _follow_way(DECK_WAY, false)
	_report("ao lado da guardia")
	_look_ahead()
	await _stay(1.0)
	_report("parou")
	await _stay(8.0)
	_report("8 s parado")
	_end_scene("board")


func _climb_tail() -> void:
	await _start_scene(HOME_REST, Vector3(0.0, 0.0, -47.0))
	await _follow_way(TAIL_WAY, false)
	_report("subiu pela cauda")
	_end_scene("ramp")


func _watch_pass() -> void:
	await _start_scene(NOON_WALK, Vector3(17.0, 0.0, 30.0))
	_eye.make_current()

	var here: Vector3 = _beside(Vector3(19.0, 1.8, 26.0))
	var started: float = _clock()

	_player.hide()

	while _seconds_since(started) < 12.0:
		_eye.look_at_from_position(here, _beside(Vector3(0.0, 9.0, 4.0)))
		await get_tree().process_frame

	_player.show()
	_end_scene("pass")


func _raid() -> void:
	var started: float

	await _start_scene(NIGHT_WALK, Vector3(0.0, 17.2, -3.0))
	_tap(&"toggle_weapon")
	await _until(func() -> bool: return not _barrow.raid.raiders().is_empty())
	_report("goblins subiram: %d calmo=%.1f" % [_barrow.raid.raiders().size(), _barrow.raid._calm])
	started = _clock()

	while _seconds_since(started) < FIGHT_SECONDS and not _is_raid_over():
		_fight_nearest()
		await get_tree().physics_frame

	Input.action_release(&"move_forward")
	_report(
		(
			"sobraram %d goblins em %.0f s, vida %.0f"
			% [
				_barrow.raid.raiders().size(),
				_seconds_since(started),
				(_player.get_node("Vitals") as Vitals).value(Vitals.Pool.HEALTH)
			]
		)
	)
	await _stay(2.0)
	_end_scene("raid")


func _is_raid_over() -> bool:
	return _barrow.raid.raiders().is_empty() and _barrow.raid._to_come == 0


func _fight_nearest() -> void:
	var nearest: Vector3 = Vector3.INF

	for raider in _barrow.raid.raiders():
		if _feet().distance_to(raider.global_position) < _feet().distance_to(nearest):
			nearest = raider.global_position

	if nearest == Vector3.INF:
		Input.action_release(&"move_forward")
		return

	_camera().look_toward(nearest + Vector3.UP * 0.4)

	if _feet().distance_to(nearest) > FIGHT_REACH:
		Input.action_press(&"move_forward")
		return

	Input.action_release(&"move_forward")

	if Engine.get_physics_frames() % 24 == 0:
		_tap(&"attack_punch")


func _measure_barrow() -> void:
	await _start_scene(NOON_WALK, Vector3(400.0, 0.0, 0.0))
	await _record("longe_dela", 8.0, _look_around)
	await _start_scene(HOME_REST, Vector3(30.0, 0.0, 10.0))
	await _record("na_parada", 8.0, func(_share: float) -> void: _look_at_her())
	_barrow.hide()
	_barrow.process_mode = Node.PROCESS_MODE_DISABLED
	await _record("na_parada_sem_ela", 8.0, func(_share: float) -> void: _look_at_her())
	_barrow.show()
	_barrow.process_mode = Node.PROCESS_MODE_INHERIT
	await _start_scene(NOON_WALK, Vector3(22.0, 0.0, 10.0))
	await _record("ao_lado", 8.0, func(_share: float) -> void: _look_at_her())
	await _start_scene(NOON_WALK, Vector3(1.9, 17.2, -3.0))
	await _record("no_conves", 10.0, _look_around)
	await _start_scene(NIGHT_WALK, Vector3(1.9, 17.2, -3.0))
	await _record("no_conves_noite", 10.0, _look_around)
	_report("fim da medida")


func _start_scene(clock: float, at: Vector3) -> void:
	_sky.time_scale = 0.0
	_set_clock(clock)
	_barrow.settle()
	_player.set_physics_process(false)
	_player.show()
	# Fora dela enquanto o mundo carrega: a bordo de noite, os goblins já viriam.
	_player.global_position = _beside(Vector3(24.0, 1.0, 0.0))
	await _wait_until_settled()
	await get_tree().create_timer(1.0).timeout
	_player.global_position = _beside(at)

	if at.y < 1.0:
		await _stand_on_ground(Vector2(_player.global_position.x, _player.global_position.z))

	_player.velocity = Vector3.ZERO
	_player.set_physics_process(true)
	_look_at_her()
	(_camera().find_children("*", "Camera3D", true, false)[0] as Camera3D).make_current()
	_sky.time_scale = 1.0
	print("CUE inicio %d" % Engine.get_frames_drawn())


## Põe o herói de pé em spot. O pedaço de chão novo leva uns passos de física para ter colisão: sem
## esperar, o raio não achava nada, ele nascia debaixo da terra, caía e acordava na praça.
func _stand_on_ground(spot: Vector2) -> void:
	var height: float = _barrow.ground.call(spot.x, spot.y)

	for _frame in GROUND_FRAMES:
		await get_tree().physics_frame
		_place_player(spot)

		if absf(_player.global_position.y - height) < GROUND_SLACK:
			return

	_player.global_position = Vector3(spot.x, height + GROUND_SLACK, spot.y)


func _end_scene(scene: String) -> void:
	print("CUE fim %s %d" % [scene, Engine.get_frames_drawn()])


func _follow_way(way: Array[Vector2], is_running: bool) -> void:
	for stop in way:
		await _go_until(
			func() -> Vector3: return _on_her(stop),
			func() -> bool: return _flat_gap(_on_her(stop)) < NEAR,
			is_running
		)


## Anda para where (que se move com ela) até is_there.
func _go_until(where: Callable, is_there: Callable, is_running: bool) -> void:
	var started: float = _clock()

	Input.action_press(&"move_forward")

	if is_running:
		Input.action_press(&"sprint")

	while not is_there.call() and _seconds_since(started) < STEP_LIMIT_SECONDS:
		_camera().look_toward(where.call() + Vector3.UP * 0.6)
		await get_tree().physics_frame

	Input.action_release(&"move_forward")
	Input.action_release(&"sprint")

	if not is_there.call():
		_report("NAO CHEGOU")
		_print_bumps()


func _print_bumps() -> void:
	for index in _player.get_slide_collision_count():
		var hit: KinematicCollision3D = _player.get_slide_collision(index)

		print("RIDE bate em %s normal %s" % [hit.get_collider(), hit.get_normal()])


func _until(is_true: Callable) -> void:
	var started: float = _clock()

	while not is_true.call() and _seconds_since(started) < STEP_LIMIT_SECONDS * 2.0:
		await get_tree().physics_frame


func _stay(seconds: float) -> void:
	var started: float = _clock()

	while _seconds_since(started) < seconds:
		await get_tree().physics_frame


## Segundos do jogo: gravando, o relógio da máquina não serve.
func _seconds_since(started: float) -> float:
	return _clock() - started


func _report(what: String) -> void:
	var local: Vector3 = _barrow.body.hull.global_transform.affine_inverse() * _feet()

	print(
		(
			"RIDE %s: no tronco=%s cesto=%.2f a_bordo=%s relogio=%.0f"
			% [
				what,
				local.snappedf(0.01),
				_barrow.basket.share,
				_barrow.is_aboard(_feet()),
				_clock()
			]
		)
	)


func _feet() -> Vector3:
	return _player.global_position


func _basket_spot() -> Vector3:
	return _barrow.basket.global_position


func _on_her(stop: Vector2) -> Vector3:
	return (
		_barrow.body.hull.global_transform * Vector3(stop.x, BarrowHull.walk_height(stop.y), stop.y)
	)


func _flat_gap(target: Vector3) -> float:
	return Vector2(target.x - _feet().x, target.z - _feet().z).length()


func _look_at_her() -> void:
	_camera().look_toward(_beside(Vector3(0.0, 9.0, 0.0)))


func _look_ahead() -> void:
	_camera().look_toward(_barrow.body.hull.global_transform * Vector3(0.0, 15.0, 60.0))


## Ponto no rumo dela, com a altura a partir do chão debaixo dele.
func _beside(local: Vector3) -> Vector3:
	var hull: Transform3D = _barrow.body.hull.global_transform
	var turned: Vector3 = (
		hull.origin + Vector3(local.x, 0.0, local.z).rotated(Vector3.UP, hull.basis.get_euler().y)
	)

	turned.y = _barrow.ground.call(turned.x, turned.z) + local.y

	if absf(local.x) < 8.0 and absf(local.z) < 28.0 and local.y > 8.0:
		turned.y = (hull * local).y

	return turned


func _clock() -> float:
	return _barrow.clock.call()


func _set_clock(clock: float) -> void:
	_sky.game_seconds = clock - _sky.start_time_of_day * _sky.cycle_seconds()
	_barrow.settle()
