extends Node3D
## A abertura da demo da masmorra fechada (KeepVisit) no mundo de verdade, para gravar (Movie Maker,
## --fixed-fps 30). Rodar com --keep entre os argumentos do jogo, que é o que põe o herói diante do
## portão. Tomadas ([--takes=nome,...]; sem isso, todas):
##   fachada: a câmera chega ao castelo pela estrada;
##   patio: o herói derruba as armaduras fracas que se levantam diante do portão (HallPilot, com
##   [--seed=N]);
##   entrada: o herói anda até o portão, escolhe entrar e aparece ao pé do fogo (a primeira espera
##   os salões se erguerem, a não ser com --ready, que os ergue antes, como a tela de carregamento);
##   saida: sai pela mesma porta e volta ao degrau do portão;
##   queda: cai na cripta e acorda do lado de fora, no degrau do portão;
##   portal: o último golpe no Aldric, a porta de luz que se abre, e o herói que sai por ela;
##   foto: uma foto da fachada em --out=<pasta>, de cada ponto de STILLS.
## Cada tomada imprime "CUES nome primeiro_quadro último_quadro".

const NEAR_RINGS: int = 3
const SETTLE_LIMIT_SECONDS: float = 240.0
const EXTRA_SECONDS: float = 3.0
## A chegada, no espaço do portão (a frente é +z): de onde, para onde, olhando de e para, segundos.
const FLIGHT: Array = [
	Vector3(-17.0, 3.0, 58.0),
	Vector3(-1.5, 3.4, 21.0),
	Vector3(-2.0, 11.0, 0.0),
	Vector3(-0.6, 7.6, 0.0),
	8.0
]
## [de onde, para onde], no espaço do portão.
const STILLS: Array[Array] = [
	[Vector3(-1.0, 2.2, 34.0), Vector3(-1.0, 10.0, 0.0)],
	[Vector3(-16.0, 4.0, 52.0), Vector3(2.0, 11.0, 0.0)],
	[Vector3(1.0, 1.9, 15.0), Vector3(0.0, 6.4, 0.0)],
	[Vector3(34.0, 22.0, 60.0), Vector3(0.0, 8.0, 0.0)],
	[Vector3(10.5, 1.5, 23.0), Vector3(-4.0, 1.4, 5.0)],
	[Vector3(-11.0, 1.5, 24.0), Vector3(4.0, 1.0, 8.0)],
	[Vector3(2.0, 9.0, 32.0), Vector3(0.0, 0.0, 13.0)],
]
const STILL_FRAMES: int = 40
## A luta do pátio: até quando, e até onde do portão vai a tropa dele.
const YARD_SECONDS: float = 80.0
const YARD_REACH: float = 40.0
const WALK_LIMIT_SECONDS: float = 14.0
const CHOICE_SECONDS: float = 1.4
## Depois de ele aparecer lá dentro: no filme, e quando a tomada é de outra coisa.
const INSIDE_SECONDS: float = 7.5
const SETTLE_SECONDS: float = 3.5
const OUTSIDE_SECONDS: float = 4.5
const HEALTH: Vitals.Pool = Vitals.Pool.HEALTH
## Onde ele cai, na planta dos salões, para onde olha, e o que se vê depois de acordar.
const FALL_FROM: Vector3 = Vector3(58.0, -3.15, 50.0)
const FALL_LOOK: Vector3 = Vector3(60.0, -2.0, 78.0)
const FALL_LIMIT_SECONDS: float = 14.0
## Do meio do salão do trono: onde a luta começa, e de onde ele vê a porta de luz se abrir.
const FIGHT_FROM: Vector3 = Vector3(5.0, 0.05, 1.0)
const WATCH_FROM: Vector3 = Vector3(7.2, 0.05, 2.4)
## O que resta do Aldric quando a tomada começa, e de quanto em quanto se tira o que ele tinha.
const NEARLY_FALLEN: float = 0.05
const CHIP: float = 0.01
const FIGHT_LIMIT_SECONDS: float = 20.0
const PORTAL_LIMIT_SECONDS: float = 12.0
## A porta aberta diante dele, antes de ele ir.
const ADMIRE_SECONDS: float = 1.6
const NEAR_METRES: float = 0.7
const TURN_SPEED: float = 3.2
const EYES: Vector3 = Vector3(0.0, 1.5, 0.0)

var _arguments: Dictionary[String, String] = {}
var _lens: Camera3D = Camera3D.new()
var _player: PlayerController
var _combat: PlayerCombat
var _door: KeepDoor

@onready var _wilds: Wilds = $Wilds


func _ready() -> void:
	for argument in OS.get_cmdline_user_args():
		_arguments[argument.get_slice("=", 0)] = argument.substr(argument.find("=") + 1)

	_player = _wilds.open_world().player
	_combat = _player.get_node(^"PlayerCombat")
	_door = KeepVisit.castle_of(_wilds.open_world()).door
	# Gravando, o contador marca o ritmo da gravação, e não o do jogo.
	for counter: CanvasLayer in _wilds.find_children("*", "FpsCounter", true, false):
		counter.hide()

	_lens.fov = 62.0
	_lens.far = OpenWorld.CAMERA_FAR
	add_child(_lens)
	_run.call_deferred()


func _run() -> void:
	var chosen: PackedStringArray = _arguments.get("--takes", "fachada,entrada,saida").split(
		",", false
	)
	var began: int = Time.get_ticks_msec()

	while not (_wilds.is_settled() or _wilds.streamer.complete_rings() >= NEAR_RINGS):
		await get_tree().process_frame

		if Time.get_ticks_msec() - began > SETTLE_LIMIT_SECONDS * 1000.0:
			break

	print("DEMO mundo em %.1f s" % ((Time.get_ticks_msec() - began) / 1000.0))

	if _arguments.has("--ready"):
		await KeepVisit.prepare(_wilds.open_world())

	await get_tree().create_timer(EXTRA_SECONDS).timeout

	for take in chosen:
		await call(&"_film_" + take)

	get_tree().quit()


func _film_foto() -> void:
	_show_words(false)
	_lens.make_current()

	for index in STILLS.size():
		_aim(STILLS[index][0], STILLS[index][1])

		for _frame in STILL_FRAMES:
			await get_tree().process_frame

		get_viewport().get_texture().get_image().save_jpg(
			"%s/fachada_%d.jpg" % [_arguments["--out"], index], 0.92
		)
		print("FOTO fachada_%d" % index)


func _film_fachada() -> void:
	var first: int
	var gone: float = 0.0

	_show_words(false)
	_player.hide()
	_lens.make_current()
	_aim(FLIGHT[0], FLIGHT[2])
	await get_tree().create_timer(EXTRA_SECONDS).timeout
	first = Engine.get_process_frames()

	while gone < FLIGHT[4]:
		var share: float = smoothstep(0.0, 1.0, gone / float(FLIGHT[4]))

		_aim(FLIGHT[0].lerp(FLIGHT[1], share), FLIGHT[2].lerp(FLIGHT[3], share))
		await get_tree().process_frame
		gone += get_process_delta_time()

	_cut("fachada", first)
	_player.show()
	_show_words(true)


func _film_patio() -> void:
	var pilot: HallPilot = HallPilot.new(_player, int(_arguments.get("--seed", "0")))
	var band: Array = _wilds.find_children("*", "Creature", true, false).filter(_guards_the_yard)
	var step: float = get_physics_process_delta_time()
	var first: int = Engine.get_process_frames()

	_player.make_camera_current()
	(_player.get_node(^"WeaponHands") as WeaponHands).set_armed(true)
	await _until(
		func() -> bool:
			pilot.play(band.filter(is_instance_valid), step)
			_combat.vitals.restore(Vitals.Pool.STAMINA, 1.0)

			return not band.any(_still_stands),
		YARD_SECONDS
	)
	pilot.let_go()
	print(
		(
			"DEMO pátio: %d armaduras, de pé %d, vida %.2f"
			% [band.size(), band.filter(_still_stands).size(), _combat.vitals.share(HEALTH)]
		)
	)
	await get_tree().create_timer(EXTRA_SECONDS).timeout
	_cut("patio", first)


func _guards_the_yard(one: Creature) -> bool:
	return (
		one.species == Creature.Species.LIVING_ARMOR
		and one.global_position.distance_to(_door.global_position) < YARD_REACH
	)


static func _still_stands(one: Variant) -> bool:
	return is_instance_valid(one) and not (one as Creature).vitals.is_dead()


func _film_entrada() -> void:
	var first: int
	var gone: float = 0.0

	_player.make_camera_current()
	await get_tree().create_timer(0.6).timeout
	first = Engine.get_process_frames()
	Input.action_press(&"move_forward")

	while _away() > KeepDoor.DOORSTEP * 1.6 and gone < WALK_LIMIT_SECONDS:
		gone += get_physics_process_delta_time()
		_turn_camera(_door.global_position, get_physics_process_delta_time())
		await get_tree().physics_frame

	Input.action_release(&"move_forward")
	print("DEMO chegou a %.1f m em %.1f s, avisa=%s" % [_away(), gone, _door.give.is_in_reach()])
	await get_tree().create_timer(CHOICE_SECONDS).timeout
	_door.give.use()
	await _door.entered
	await get_tree().create_timer(INSIDE_SECONDS).timeout
	print("DEMO dentro: %s" % [_door.halls.here() if _door.halls != null else "não"])
	_cut("entrada", first)


func _film_saida() -> void:
	var first: int = Engine.get_process_frames()

	if _door.halls == null:
		return

	_door.halls.way_out.use()
	await get_tree().create_timer(OUTSIDE_SECONDS).timeout
	print("DEMO fora, a %.1f m do portão" % _away())
	_cut("saida", first)


func _film_queda() -> void:
	var halls: KeepHalls = await _stand_in(FALL_FROM, FALL_LOOK)
	var first: int

	_combat.vitals.god_mode = false
	_combat.vitals.take_damage(_combat.vitals.value(HEALTH) - 1.0)
	first = Engine.get_process_frames()
	await _until(
		func() -> bool: return not halls.is_inside(_player.global_position), FALL_LIMIT_SECONDS
	)
	print("DEMO acordou a %.1f m do portão" % _away())
	await get_tree().create_timer(OUTSIDE_SECONDS).timeout
	_cut("queda", first)


func _film_portal() -> void:
	var middle: Vector3 = HallsDressing.ARENA_CENTER
	var halls: KeepHalls = await _stand_in(middle + FIGHT_FROM, middle)
	var boss: Boss = halls.fight.boss
	var first: int

	_combat.vitals.god_mode = true
	await _until(func() -> bool: return boss.state() == Boss.State.CHASE, FIGHT_LIMIT_SECONDS)
	_wear_out(boss)
	first = Engine.get_process_frames()
	await _strike_down(boss)
	await _walk_to(halls.to_global(middle + WATCH_FROM), halls)
	await _until(
		func() -> bool: return _watch(halls) and halls.portal.is_open, PORTAL_LIMIT_SECONDS
	)
	print("DEMO a porta de luz abriu: %s" % halls.portal.is_open)
	await get_tree().create_timer(ADMIRE_SECONDS).timeout
	await _walk_to(halls.portal_position(), halls)
	await get_tree().create_timer(OUTSIDE_SECONDS).timeout
	print("DEMO saiu por ela, a %.1f m do portão" % _away())
	_cut("portal", first)


## O herói lá dentro, em from, olhando para look (na planta dos salões).
func _stand_in(from: Vector3, look: Vector3) -> KeepHalls:
	if _door.halls == null or not _door.halls.is_inside(_player.global_position):
		_door.give.use()
		await _door.entered
		await get_tree().create_timer(SETTLE_SECONDS).timeout

	_player.make_camera_current()
	_player.velocity = Vector3.ZERO
	_player.global_position = _door.halls.to_global(from)
	_player.reset_physics_interpolation()
	_combat.vitals.refill()
	_combat.camera.look_toward(_door.halls.to_global(look), -0.1, -0.3)
	_combat.model.global_rotation.y = atan2(look.x - from.x, look.z - from.z)
	await get_tree().create_timer(0.6).timeout

	return _door.halls


## Aldric já na última fase e por um fio: o filme é só do último golpe.
func _wear_out(boss: Boss) -> void:
	while boss.phase < BossCatalog.of(boss.boss_id)["phases"]:
		boss.vitals.take_damage(boss.vitals.maximum(HEALTH) * CHIP)

		if boss.state() == Boss.State.VOW:
			BossVow.finish(boss)

	while boss.vitals.share(HEALTH) > NEARLY_FALLEN:
		boss.vitals.take_damage(boss.vitals.maximum(HEALTH) * CHIP)


func _strike_down(boss: Boss) -> void:
	var pilot: BossPilot = BossPilot.new(_player, BossArena.Tactic.ROLL, 5)
	var step: float = get_physics_process_delta_time()

	await _until(
		func() -> bool:
			if not boss.vitals.is_dead():
				pilot.play(boss, step)

			return boss.vitals.is_dead(),
		FIGHT_LIMIT_SECONDS
	)
	pilot.let_go()
	print("DEMO Aldric caiu: %s" % boss.vitals.is_dead())


## Anda até spot, com a câmera virando para lá como a de quem joga, ou até sair dos salões.
func _walk_to(spot: Vector3, halls: KeepHalls) -> void:
	var step: float = get_physics_process_delta_time()

	Input.action_press(&"move_forward")
	await _until(
		func() -> bool:
			_turn_camera(spot, step)

			return (
				_player.global_position.distance_to(spot) < NEAR_METRES
				or not halls.is_inside(_player.global_position)
			),
		WALK_LIMIT_SECONDS
	)
	Input.action_release(&"move_forward")


## Vira a câmera para o lugar da porta de luz; sempre verdade, para caber numa espera.
func _watch(halls: KeepHalls) -> bool:
	_turn_camera(halls.portal_position(), get_physics_process_delta_time())

	return true


func _turn_camera(spot: Vector3, step: float) -> void:
	_combat.camera.look_toward(spot + EYES, 0.0, -0.25, TURN_SPEED * step)


func _until(is_time: Callable, limit_seconds: float) -> void:
	var gone: float = 0.0

	while not is_time.call() and gone < limit_seconds:
		gone += get_physics_process_delta_time()
		await get_tree().physics_frame


func _aim(from: Vector3, to: Vector3) -> void:
	_lens.look_at_from_position(_door.to_global(from), _door.to_global(to))


func _away() -> float:
	return _player.global_position.distance_to(_door.global_position)


func _show_words(is_shown: bool) -> void:
	for layer: CanvasLayer in find_children("*", "CanvasLayer", true, false):
		layer.offset = Vector2.ZERO if is_shown else Vector2.ONE * 9999.0


func _cut(take: String, first: int) -> void:
	print("CUES %s %d %d" % [take, first, Engine.get_process_frames()])
