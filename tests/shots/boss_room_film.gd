extends Node3D
## As três coisas que o dono pediu em 28/12, para gravar (Movie Maker), com o herói, a câmera e o
## lugar do jogo: "sala", a luta vai até a parede da sala do chefe; "degraus", tudo o que fica
## abaixo do joelho se passa andando; "vitoria", a queda do chefe. O herói anda pelas teclas e não
## morre. "luta": o cavaleiro luta como no jogo, e o herói leva a luta aos cantos do salão dele.
## "trono" e "trono_lado": o cavaleiro sentado, o herói chega e ele se levanta, visto de perto.
## Roda também na versão antiga, para o antes. [--cave=chefe] [--takes=nome,...]
## [--boss-asleep] o chefe não luta em "sala". Imprime "CUES nome primeiro_quadro último_quadro".

const LEDGER_PATH: String = "user://boss_room_film.cfg"
const SWORD: StringName = &"espada_longa"
const KEYS: Array[StringName] = [&"move_forward", &"move_right", &"sprint", &"attack_punch"]
const ARRIVES: float = 0.8
const GIVES_UP: float = 2.6
## Os blocos da fila de "degraus": a altura de cada um; o último passa do joelho.
const BLOCKS: Array[float] = [0.15, 0.24, 0.35, 0.45, 0.65]
const BLOCK_GAP: float = 2.2
## A volta pela sala da masmorra das armaduras, em (x, z) da planta.
const KEEP_WAY: Array[Vector2] = [
	Vector2(155, 315), Vector2(144.5, 296), Vector2(145, 288.5), Vector2(166, 288.5)
]

## "luta": os cantos do salão aonde o herói leva o chefe, quanto dura cada parada e os golpes dele.
const FIGHT_WAY: Array[Vector2] = [Vector2(156, 312), Vector2(143, 293), Vector2(168, 291)]
const STAND_SECONDS: float = 6.5
const HERO_REACH: float = 2.3
const HERO_COMBO: int = 3
const HERO_RESTS: float = 1.3
## "trono": de onde se vê o trono, a partir do meio dele no piso (à esquerda dele, acima, à
## frente), quanto ele fica sentado e quanto se vê depois de ele se levantar.
const THRONE_EYES: Dictionary[String, Vector3] = {
	"front": Vector3(-2.1, 1.7, 7.4), "side": Vector3(-5.6, 1.6, 2.6)
}
const THRONE_LOOK: Vector3 = Vector3(0.0, 1.45, 1.4)
const SITS_SECONDS: float = 2.6
const AFTER_SECONDS: float = 0.9

var _arguments: Dictionary[String, String] = {}
var _boss_id: StringName = &"boss_2"
var _place: Dungeon

@onready var _player: PlayerController = $Player
@onready var _camera: PlayerCamera = $Player/CameraYaw


func _ready() -> void:
	for argument in OS.get_cmdline_user_args():
		_arguments[argument.get_slice("=", 0)] = argument.get_slice("=", 1)

	_boss_id = StringName(_arguments.get("--cave", "boss_2"))
	BossLedger.path = LEDGER_PATH
	$Ground.hide()
	$Floor.position.y = -500.0
	_raise_place()
	_player.make_camera_current()
	(_player.get_node(^"Vitals") as Vitals).god_mode = true
	_arm()
	await get_tree().physics_frame

	for take: String in _arguments.get("--takes", "sala,degraus,vitoria").split(","):
		var first: int = Engine.get_process_frames()

		await call("_film_" + take)
		print("CUES %s %d %d" % [take, first, Engine.get_process_frames()])

	get_tree().quit()


func _raise_place() -> void:
	var places: Array[WildsPlace] = WildsPlace.all_of(FloorLayout.of_floor(1))
	var day: DayNightCycle = DayNightCycle.new()

	_place = Dungeon.make(
		places[places.find_custom(func(one: WildsPlace) -> bool: return one.boss_id == _boss_id)],
		DungeonCatalog.BY_BOSS[_boss_id]["plan"]
	)

	if _place is CaveDungeon:
		_place.position = Vector3.ZERO

	add_child(_place)
	day.sun = $Sun
	day.world_environment = $WorldEnvironment
	day.time_scale = 0.0
	add_child(day)
	_place.follow_sky(day)


func _arm() -> void:
	var bag: Inventory = _player.get_node(^"Inventory")

	bag.add_item(SWORD, 1)
	bag.equip(SWORD)
	_tap(&"toggle_weapon")


func _film_sala() -> void:
	var fight: BossFight = _station()
	var way: Array[Vector2] = KEEP_WAY.duplicate()
	var asleep: bool = _arguments.has("--boss-asleep")

	if _place is CaveDungeon:
		way = _round_the_cave()

	_put(way[0].lerp(way[1], 0.15) if _place is CaveDungeon else Vector2(154, 291), way[0])
	await _seconds(1.5)

	for spot in way:
		await _go(spot)

		if spot == way[0]:
			await _until_boss_is_up(fight, asleep)

	await _seconds(1.5)
	fight.free()
	await _seconds(0.3)


## Uma volta rente à rocha: a oito rumos do meio, a 16,6 m dele, quase sempre além do círculo.
func _round_the_cave() -> Array[Vector2]:
	var middle: Vector2 = _flat(_place._plan.ARENA_CENTER)
	var door: Vector2 = _flat(_place._plan.FOG_DOOR_SPOT)
	var spots: Array[Vector2] = [middle + (door - middle) * 0.55]
	var angle: float = (door - middle).angle()

	for step in range(1, 6):
		spots.append(middle + Vector2.from_angle(angle + step * 0.62) * 17.2)

	return spots


func _until_boss_is_up(fight: BossFight, asleep: bool) -> void:
	await _seconds(3.2)

	if asleep and fight.boss != null:
		fight.boss.set_physics_process(false)


func _film_luta() -> void:
	var fight: BossFight = _station()

	_put(Vector2(154, 291), FIGHT_WAY[0])
	await _seconds(0.8)
	await _go(FIGHT_WAY[0])
	await _until_boss_is_up(fight, false)

	for spot in FIGHT_WAY:
		if spot != FIGHT_WAY[0]:
			await _go(spot, 1.0)

		await _trade_blows(fight.boss, STAND_SECONDS)

	_release()
	await _seconds(0.6)
	fight.free()


func _film_trono() -> void:
	await _watch_him_rise(THRONE_EYES["front"])


func _film_trono_lado() -> void:
	await _watch_him_rise(THRONE_EYES["side"])


func _watch_him_rise(from: Vector3) -> void:
	var fight: BossFight = _station()
	var throne: Node3D = (_place as KeepDungeon).keep.regions["H"].get_node(^"Throne")
	var at: Transform3D = throne.global_transform.orthonormalized()
	var eye: Camera3D = Camera3D.new()

	add_child(eye)
	eye.fov = 40.0
	eye.look_at_from_position(at * from, at * THRONE_LOOK)
	eye.make_current()
	_player.set_physics_process(false)
	_player.global_position = at * Vector3(0.0, 1.0, 60.0)
	await _seconds(SITS_SECONDS)
	_player.set_physics_process(true)
	_put(FIGHT_WAY[0], FIGHT_WAY[0] + Vector2(0.0, 8.0))
	await _seconds(Boss.RISE_SECONDS + AFTER_SECONDS)
	eye.queue_free()
	_player.make_camera_current()
	fight.free()
	await _seconds(0.3)


## O herói encara o chefe com a mira presa nele: chega, dá uma sequência, sai de lado e espera.
func _trade_blows(boss: Boss, seconds: float) -> void:
	var clock: float = 0.0
	var next_blow: float = 0.5
	var given: int = 0

	while clock < seconds and is_instance_valid(boss):
		var away: Vector3 = (boss.global_position - _player.global_position) * Vector3(1, 0, 1)

		_camera.look_toward(
			_player.global_position + away.normalized() * 8.0 + Vector3.UP * 0.9,
			PlayerCamera.PITCH_MAX,
			PlayerCamera.PITCH_MIN,
			0.12
		)

		if clock > next_blow and away.length() > HERO_REACH and away.length() < HERO_REACH * 2.5:
			Input.action_press(&"move_forward")
		else:
			Input.action_release(&"move_forward")

		if clock > next_blow and away.length() <= HERO_REACH:
			_tap(&"attack_punch")
			given += 1
			next_blow = clock + 0.45

			if given % HERO_COMBO == 0:
				next_blow = clock + HERO_RESTS
				Input.action_press(&"move_right")
				_tap.call_deferred(&"dodge")

		if clock > next_blow - HERO_RESTS * 0.5:
			Input.action_release(&"move_right")

		await get_tree().physics_frame
		clock += get_physics_process_delta_time()


func _film_degraus() -> void:
	if _place is KeepDungeon:
		_put(Vector2(151, 325), Vector2(151, 335))
		await _seconds(1.0)
		await _go(Vector2(151, 334.5))
		await _seconds(0.8)
		await _go(Vector2(151, 325))
		await _seconds(0.5)

	await _walk_the_blocks()


## Uma fila de blocos de pedra na sala do lugar, do meio-fio ao que já pede pulo.
func _walk_the_blocks() -> void:
	var middle: Vector2 = _flat(_place._plan.ARENA_CENTER if _place._plan != null else Vector3.ZERO)
	var blocks: Array[Node3D] = []

	if _place is KeepDungeon:
		middle = Vector2(156, 306)

	for index in BLOCKS.size():
		blocks.append(_block(BLOCKS[index], middle + Vector2((index - 2) * BLOCK_GAP, 0.0)))

	for index in BLOCKS.size():
		var aside: float = (index - 2) * BLOCK_GAP

		_put(middle + Vector2(aside, 3.0), middle + Vector2(aside, -6.0))
		await _seconds(0.5)
		await _go(middle + Vector2(aside, -4.0), 1.2)

	for block in blocks:
		block.queue_free()


func _block(height: float, spot: Vector2) -> Node3D:
	var body: StaticBody3D = StaticBody3D.new()
	var shown: MeshInstance3D = MeshInstance3D.new()
	var solid: CollisionShape3D = CollisionShape3D.new()
	var box: BoxMesh = BoxMesh.new()
	var stone: StandardMaterial3D = StandardMaterial3D.new()
	var sign_board: Label3D = Label3D.new()

	box.size = Vector3(1.9, height, 2.4)
	stone.albedo_color = Color(0.62, 0.58, 0.5)
	shown.mesh = box
	shown.material_override = stone
	solid.shape = BoxShape3D.new()
	(solid.shape as BoxShape3D).size = box.size
	sign_board.text = "%d cm" % roundi(height * 100.0)
	sign_board.font_size = 96
	sign_board.outline_size = 24
	sign_board.pixel_size = 0.004
	sign_board.position = Vector3(0.0, 0.75, -1.4)
	sign_board.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	body.add_child(shown)
	body.add_child(solid)
	body.add_child(sign_board)
	add_child(body)
	body.global_position = _ground(spot) + Vector3.UP * height * 0.5

	return body


func _film_vitoria() -> void:
	var fight: BossFight = _station()
	var middle: Vector2 = Vector2(156, 316)
	var away: Vector3
	var body: Vector3

	if _place is CaveDungeon:
		middle = _flat(_place._plan.ARENA_CENTER)

	_put(middle + Vector2(0.0, -4.0 if _place is KeepDungeon else -5.0), middle)
	await _until_boss_is_up(fight, true)
	fight.boss.global_position = _ground(middle)
	away = _player.global_position - fight.boss.global_position
	fight.boss.global_rotation.y = atan2(away.x, away.z)

	for blow in 40:
		if fight.boss.phase >= BossCatalog.of(_boss_id)["phases"]:
			break

		BossVow.start(fight.boss)
		BossVow.finish(fight.boss)

	fight.boss.vitals.take_damage(fight.boss.vitals.maximum(Vitals.Pool.HEALTH) * 0.93)
	await _seconds(1.0)
	_player.global_position = (
		fight.boss.global_position + away.normalized() * (1.5 + fight.boss.body_size().x)
	)
	_camera.look_toward(fight.boss.global_position + Vector3.UP * 1.3)
	_tap(&"attack_punch")
	await _seconds(0.32)
	body = fight.boss.global_position

	for blow in 60:
		if not is_instance_valid(fight.boss) or fight.boss.vitals.is_dead():
			break

		fight.boss.vitals.take_damage(99999.0)

		if fight.boss.state() == Boss.State.VOW:
			BossVow.finish(fight.boss)

	await _watch(body)
	fight.free()


## O herói recua uns passos, olha o facho subir e volta os olhos para o que caiu dele.
func _watch(body: Vector3) -> void:
	var back: Vector3 = (_player.global_position - body) * Vector3(1, 0, 1)
	var goal: Vector3 = body + back.normalized() * 4.6
	var clock: float = 0.0

	while clock < 9.4:
		var lift: float = (
			1.3 + 5.4 * smoothstep(0.7, 1.4, clock) * (1.0 - smoothstep(1.9, 2.7, clock))
		)
		var is_backing: bool = (
			clock > 0.35 and _player.global_position.distance_to(body) < 4.4 and clock < 3.0
		)

		if is_backing:
			var step: Vector3 = goal - _player.global_position

			_player.velocity = step.normalized() * 2.6
			_player.global_position += step.normalized() * 2.6 * get_physics_process_delta_time()

		_camera.look_toward(body + Vector3.UP * lift, 0.7, PlayerCamera.PITCH_MIN, 0.03)
		await get_tree().physics_frame
		clock += get_physics_process_delta_time()


func _station() -> BossFight:
	DirAccess.remove_absolute(LEDGER_PATH)

	return _place.station_boss(_player)


func _put(spot: Vector2, facing: Vector2) -> void:
	var way: Vector3

	_release()
	_player.velocity = Vector3.ZERO
	_player.global_position = _ground(spot) + Vector3.UP * 0.1
	way = _ground(facing) - _player.global_position
	(_player.get_node(^"CharacterModel") as Node3D).global_rotation.y = atan2(way.x, way.z)
	_camera.look_toward(_player.global_position + way.normalized() * 8.0 + Vector3.UP * 0.6)


## Anda pela tecla até o ponto, olhando para ele; sem chegar mais perto por gives_up, desiste.
func _go(spot: Vector2, gives_up: float = GIVES_UP) -> void:
	var goal: Vector3 = _ground(spot)
	var best: float = INF
	var stalled: float = 0.0

	Input.action_press(&"move_forward")

	while stalled < gives_up:
		var away: Vector3 = (goal - _player.global_position) * Vector3(1, 0, 1)

		if away.length() < ARRIVES:
			break

		stalled = 0.0 if away.length() < best - 0.03 else stalled + get_physics_process_delta_time()
		best = minf(best, away.length())
		_camera.look_toward(
			_player.global_position + away.normalized() * 8.0 + Vector3.UP * 0.6,
			PlayerCamera.PITCH_MAX,
			PlayerCamera.PITCH_MIN,
			0.05
		)
		await get_tree().physics_frame

	_release()


## O chão do ponto da planta, no mundo.
func _ground(spot: Vector2) -> Vector3:
	var from: Vector3 = _place.to_global(Vector3(spot.x, 0.0, spot.y))
	var level: float = _place.arena_center().y
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		Vector3(from.x, level + 3.0, from.z), Vector3(from.x, level - 6.0, from.z), 1
	)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(ray)

	return hit.get("position", Vector3(from.x, level, from.z))


func _seconds(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _tap(action: StringName) -> void:
	for is_down: bool in [true, false]:
		var event: InputEventAction = InputEventAction.new()

		event.action = action
		event.pressed = is_down
		Input.parse_input_event(event)


func _release() -> void:
	for key in KEYS:
		Input.action_release(key)


static func _flat(point: Vector3) -> Vector2:
	return Vector2(point.x, point.z)
