extends Node3D
## A masmorra fechada das armaduras vivas (KeepHalls) por dentro, sem o mundo em volta, para olhar e
## gravar (Movie Maker, --fixed-fps 30). Tomadas ([--takes=nome,...]; sem isso, as de TAKES):
##   fotos: uma foto por vista de VIEWS (ou só as de --views=<nome,...>) em --out=<pasta>, com o que
##   ela custa em desenhos e memória;
##   passeio: a câmera anda pelos salões, com as armaduras dormindo;
##   oaths, crypt, gallery, stars: o herói luta em cada salão (HallPilot), com a câmera do jogo;
##   bola: a bola de fogo sozinha, no chão, na parede, no pedestal e à queima-roupa (só se pedida),
##   com o que o pior quadro dela custa à placa;
##   fall: cai na cripta e acorda no fogo da entrada;
##   throne: chega ao Aldric pelo caminho do rei e luta (BossPilot) por THRONE_SECONDS ou
##   [--throne=<segundos>], ou até ele cair.
## Cada tomada imprime "CUES nome primeiro_quadro último_quadro", para cortar o resto fora.

const TAKES: Array[String] = ["passeio", "oaths", "crypt", "gallery", "stars", "fall", "throne"]
const LEDGER: String = "user://keep_halls_film_progress.cfg"
const READY_SECONDS: float = 1.5
## [nome, de onde, para onde], em metros da planta.
const VIEWS: Array[Array] = [
	["entrada", Vector3(0.0, 5.3, 14.6), Vector3(0.0, 6.0, 0.0)],
	["fogo", Vector3(5.4, 5.6, 3.4), Vector3(-3.6, 4.4, 10.0)],
	["juramentos", Vector3(25.6, 2.6, 12.0), Vector3(60.0, 5.4, 12.0)],
	["juramentos_volta", Vector3(58.6, 3.2, 19.8), Vector3(28.0, 5.4, 6.0)],
	["cripta", Vector3(60.0, -0.6, 41.4), Vector3(60.0, 0.6, 78.0)],
	["cripta_volta", Vector3(52.4, -0.4, 77.4), Vector3(66.0, 1.2, 46.0)],
	["galeria", Vector3(92.0, -0.6, 70.6), Vector3(92.0, 2.4, 10.0)],
	["galeria_alto", Vector3(92.0, 2.4, 10.4), Vector3(91.0, -1.0, 56.0)],
	["patamar", Vector3(87.0, 1.7, 21.5), Vector3(92.4, 5.6, 8.0)],
	["estrelas", Vector3(92.4, 5.8, -6.4), Vector3(70.0, 6.6, -28.0)],
	["estrelas_volta", Vector3(57.4, 5.6, -20.0), Vector3(90.0, 7.0, -20.0)],
	["trono", Vector3(42.6, 5.6, -20.0), Vector3(-9.0, 8.6, -20.0)],
	["trono_perto", Vector3(12.0, 5.4, -10.0), Vector3(-9.0, 7.0, -20.6)],
	["grade", Vector3(0.6, 5.2, 4.4), Vector3(-3.0, 5.6, -20.0)],
	["morto_tumulo", Vector3(54.5, -2.1, 45.5), Vector3(52.6, -2.8, 44.1)],
	["morto_galeria", Vector3(95.1, -1.8, 51.9), Vector3(93.2, -3.15, 49.8)],
	["morto_rei", Vector3(52.0, 4.5, -21.2), Vector3(53.9, 3.6, -23.5)],
	["ossos", Vector3(64.8, -2.3, 48.6), Vector3(66.2, -3.1, 49.8)],
	["fogueira", Vector3(-0.9, 5.7, 6.9), Vector3(-3.6, 5.3, 9.2)],
	["braseiro", Vector3(51.9, 2.5, 14.9), Vector3(54.6, 1.7, 17.4)],
	["braseiro_dentro", Vector3(53.7, 3.0, 16.0), Vector3(54.6, 1.5, 17.4)],
	["braseiro_longe", Vector3(45.0, 2.4, 13.4), Vector3(54.6, 2.2, 17.4)],
	["tocha", Vector3(42.9, 3.7, 22.0), Vector3(44.0, 3.75, 23.6)],
	["velas", Vector3(-4.5, 5.5, -25.0), Vector3(-6.7, 4.75, -23.6)],
	["colosso", Vector3(55.4, 2.6, 8.8), Vector3(60.2, 3.6, 12.0)],
	["colosso_frente", Vector3(49.8, 1.9, 12.6), Vector3(60.2, 3.5, 12.0)],
	["armeiro", Vector3(38.4, 1.7, 20.4), Vector3(36.6, 0.9, 22.7)],
	["escudos", Vector3(36.6, 4.4, 20.3), Vector3(36.0, 5.0, 23.8)],
	["escudos_portao", Vector3(-5.0, 5.4, 9.5), Vector3(7.8, 8.2, 4.0)],
	["tumulo", Vector3(53.6, -1.5, 49.8), Vector3(50.7, -2.7, 52.0)],
	["figura", Vector3(52.3, -1.2, 50.9), Vector3(50.5, -2.1, 52.1)],
	["tumulo_aberto", Vector3(55.6, -1.3, 57.3), Vector3(52.6, -2.7, 60.0)],
	["parapeito", Vector3(84.0, -1.4, 24.4), Vector3(86.0, -2.4, 20.0)],
	["mureta", Vector3(91.6, -1.7, 60.9), Vector3(89.0, -2.7, 58.5)],
	["trono_peca", Vector3(-4.4, 6.5, -17.6), Vector3(-9.0, 6.4, -20.0)],
	["bau", Vector3(61.7, -1.9, 76.4), Vector3(60.0, -2.9, 78.6)],
	["astrolabio", Vector3(71.3, 5.8, -15.6), Vector3(76.0, 5.4, -20.0)],
	["lustre", Vector3(32.8, 9.8, 8.6), Vector3(36.0, 11.6, 12.0)],
	["estatua", Vector3(34.3, 1.9, 4.5), Vector3(32.0, 1.5, 1.9)],
	["porta", Vector3(2.2, 5.1, 10.8), Vector3(0.0, 5.4, 16.6)],
]
const PHOTO_FRAMES: int = 24
## O passeio: [de onde, para onde, olha para (de), olha para (até), segundos].
const TOUR: Array[Array] = [
	[
		Vector3(0.0, 5.0, 14.4),
		Vector3(0.0, 5.4, 4.0),
		Vector3(0.0, 6.4, -4.0),
		Vector3(-4.0, 6.4, -20.0),
		4.5
	],
	[
		Vector3(27.0, 1.9, 13.5),
		Vector3(44.0, 2.6, 15.0),
		Vector3(60.0, 5.0, 12.0),
		Vector3(60.0, 6.0, 11.0),
		5.0
	],
	[
		Vector3(60.0, -0.8, 42.6),
		Vector3(60.0, -1.2, 62.0),
		Vector3(60.0, 0.4, 78.0),
		Vector3(60.0, -1.8, 74.4),
		5.0
	],
	[
		Vector3(89.0, -1.2, 69.0),
		Vector3(94.0, 0.4, 40.0),
		Vector3(92.0, 2.0, 12.0),
		Vector3(92.0, 1.6, 10.0),
		5.5
	],
	[
		Vector3(91.0, 5.4, -7.0),
		Vector3(66.0, 6.6, -10.0),
		Vector3(76.0, 6.6, -20.0),
		Vector3(76.0, 6.4, -21.0),
		5.0
	],
	[
		Vector3(43.0, 5.2, -21.5),
		Vector3(12.0, 5.8, -20.0),
		Vector3(-9.0, 8.4, -20.0),
		Vector3(-9.0, 6.6, -20.0),
		6.0
	],
]
## A luta de cada salão: de onde o herói parte, para onde olha, por quantos segundos, as magias que
## ele solta ([a partir de que segundo, índice na roda, segundos de carga]) e, onde há dois pisos, o
## pé e o alto da escada.
const FIGHTS: Dictionary[String, Dictionary] = {
	"oaths":
	{
		"room": "Hall of oaths",
		"from": Vector3(27.0, 0.05, 12.0),
		"look": Vector3(60.0, 3.0, 12.0),
		"seconds": 22.0,
		"spells": [[9.0, 2, 1.1]],
	},
	"crypt":
	{
		"room": "Crypt",
		"from": Vector3(60.0, -3.15, 45.0),
		"look": Vector3(60.0, -1.0, 78.0),
		"seconds": 22.0,
		"spells": [[12.0, 6, 0.8]],
	},
	"gallery":
	{
		"room": "Long gallery",
		"from": Vector3(84.0, -3.15, 66.0),
		"look": Vector3(92.0, 0.0, 12.0),
		"seconds": 34.0,
		"spells": [[9.0, 2, 1.6]],
		"stair": [Vector3(92.0, -3.15, 27.5), Vector3(92.0, 0.05, 17.0)],
	},
	"stars":
	{
		"room": "Star chamber",
		"from": Vector3(91.0, 3.25, -9.0),
		"look": Vector3(70.0, 5.0, -26.0),
		"seconds": 30.0,
		"spells": [[6.0, 0, 3.6], [18.0, 2, 1.0]],
	},
}
## A bola de fogo sozinha: [pés do herói, para onde ela vai até bater, segundos de carga].
const BURSTS: Array[Array] = [
	[Vector3(32.0, 0.05, 12.0), Vector3(43.0, 0.0, 12.0), 1.1],
	[Vector3(38.0, 0.05, 17.0), Vector3(38.0, 1.4, 26.0), 1.1],
	[Vector3(82.0, 3.25, -17.0), Vector3(76.0, 4.0, -20.0), 1.1],
	[Vector3(32.0, 0.05, 12.0), Vector3(35.0, 0.0, 12.0), 2.0],
]
const BURST_SECONDS: float = 3.4
const THRONE_FROM: Vector3 = Vector3(50.0, 3.25, -20.0)
const THRONE_LOOK: Vector3 = Vector3(-9.0, 5.4, -20.0)
const THRONE_SECONDS: float = 40.0
## Vencido, o quanto ainda se vê dele e do prêmio.
const TRIUMPH_SECONDS: float = 6.0
const FALL_FROM: Vector3 = Vector3(58.0, -3.15, 50.0)
const FALL_SECONDS: float = 13.0
const HEALTH: Vitals.Pool = Vitals.Pool.HEALTH
## Daqui para baixo ele não morre: o filme é da luta inteira.
const SPARED_BELOW: float = 0.3

var _arguments: Dictionary[String, String] = {}
var _halls: KeepHalls
var _pilot: HallPilot
var _boss_pilot: BossPilot

@onready var _player: PlayerController = $Player
@onready var _combat: PlayerCombat = $Player/PlayerCombat
@onready var _lens: Camera3D = $Lens


func _ready() -> void:
	for argument in OS.get_cmdline_user_args():
		_arguments[argument.get_slice("=", 0)] = argument.substr(argument.find("=") + 1)

	BossLedger.path = LEDGER
	DirAccess.remove_absolute(LEDGER)
	KeepVisit.outfit(_combat, _player.get_node(^"Inventory") as Inventory)
	_raise_halls()
	_run.call_deferred()


func _raise_halls() -> void:
	var began: int = Time.get_ticks_msec()

	_halls = KeepHalls.raise()
	print("HALLS montados em %d ms" % (Time.get_ticks_msec() - began))
	add_child(_halls)
	began = Time.get_ticks_msec()
	_halls.take_in(_player, $DayNight)
	_halls.let_in()
	print("HALLS recebem o herói em %d ms" % (Time.get_ticks_msec() - began))


func _run() -> void:
	var chosen: PackedStringArray = _arguments.get("--takes", ",".join(TAKES)).split(",", false)

	await get_tree().create_timer(READY_SECONDS).timeout

	if "fotos" in chosen:
		await _take_photos()

	if "passeio" in chosen:
		await _film_tour()

	if "bola" in chosen:
		await _film_bursts()

	for take in FIGHTS:
		if take in chosen:
			await _film_fight(take, FIGHTS[take])

	if "fall" in chosen:
		await _film_fall()

	if "throne" in chosen:
		await _film_throne()

	get_tree().quit()


func _take_photos() -> void:
	var wanted: PackedStringArray = _arguments.get("--views", "").split(",", false)

	_show_words(false)
	_lens.make_current()

	for view in VIEWS.filter(
		func(one: Array) -> bool: return wanted.is_empty() or one[0] in wanted
	):
		_player.global_position = view[1] + Vector3.DOWN * 1.6
		_player.hide()
		_player.set_physics_process(false)
		_lens.look_at_from_position(view[1], view[2])

		for _frame in PHOTO_FRAMES:
			await get_tree().process_frame

		get_viewport().get_texture().get_image().save_jpg(
			"%s/%s.jpg" % [_arguments["--out"], view[0]], 0.92
		)
		print("FOTO %s %s" % [view[0], _cost()])

	_player.show()
	_player.set_physics_process(true)
	_show_words(true)


static func _cost() -> String:
	return (
		"desenhos=%d triangulos=%d video=%d MB"
		% [
			RenderingServer.get_rendering_info(
				RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME
			),
			RenderingServer.get_rendering_info(
				RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME
			),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) >> 20,
		]
	)


func _film_tour() -> void:
	var first: int

	_show_words(false)
	_lens.make_current()
	_player.is_input_enabled = false
	_player.hide()
	_player.set_physics_process(false)
	_aim_tour(TOUR[0], 0.0)
	await get_tree().create_timer(READY_SECONDS).timeout
	first = Engine.get_process_frames()

	for leg in TOUR:
		var gone: float = 0.0

		while gone < leg[4]:
			_aim_tour(leg, gone / float(leg[4]))
			await get_tree().process_frame
			gone += get_process_delta_time()

	_cut("passeio", first)
	_player.show()
	_player.set_physics_process(true)
	_show_words(true)


func _aim_tour(leg: Array, share: float) -> void:
	var eased: float = smoothstep(0.0, 1.0, share) * 0.4 + share * 0.6

	_lens.look_at_from_position(leg[0].lerp(leg[1], eased), leg[2].lerp(leg[3], eased))
	# Os guardas dormem: o herói acompanha a câmera só para os salões aparecerem.
	_player.global_position = _lens.global_position + Vector3.UP * 3.0


func _film_fight(take: String, fight: Dictionary) -> void:
	var band: HallGuards = _halls.guards[fight["room"]]
	var spells: Array = fight["spells"].duplicate()
	var first: int
	var gone: float = 0.0

	await _begin(fight["from"], fight["look"])
	_pilot = HallPilot.new(_player, hash(take))
	_pilot.stair.assign(fight.get("stair", []).map(_halls.to_global))
	first = Engine.get_process_frames()

	while gone < fight["seconds"] and band.left() > 0:
		var delta: float = get_physics_process_delta_time()

		gone += delta
		_spare_hero()

		if not spells.is_empty() and gone >= spells[0][0] and _pilot.sees(band.band()):
			var spell: Array = spells.pop_front()

			print("MAGIA %d aos %.1f s, com %d de pé" % [spell[1], gone, band.left()])
			_pilot.cast(spell[1], spell[2])

		_pilot.play(band.band(), delta)
		await get_tree().physics_frame

	_pilot.let_go()
	print("LUTA %s %.1f s, sobraram %d, vida %.2f" % [take, gone, band.left(), _health()])
	await get_tree().create_timer(3.4 if band.left() == 0 else 0.4).timeout
	_cut(take, first)


func _film_bursts() -> void:
	var first: int = Engine.get_process_frames()

	# Só a bola: os guardas não acordam com ela.
	for band: HallGuards in _halls.guards.values():
		for guard in band.band():
			guard.process_mode = Node.PROCESS_MODE_DISABLED

	for burst in BURSTS:
		var calm: float

		await _begin(burst[0], burst[1])
		calm = await _worst_frame(0.4)
		await get_tree().physics_frame
		_burst(burst[0] + Vector3.UP * 1.4, burst[1], burst[2])
		print(
			(
				"PLACA %.1f ms antes, %.1f ms no pior quadro"
				% [calm, await _worst_frame(BURST_SECONDS)]
			)
		)

	_cut("bola", first)


## O quadro mais caro da placa (ms) nestes segundos.
func _worst_frame(seconds: float) -> float:
	var screen: RID = get_viewport().get_viewport_rid()
	var worst: float = 0.0
	var gone: float = 0.0

	RenderingServer.viewport_set_measure_render_time(screen, true)

	while gone < seconds:
		await get_tree().process_frame
		gone += get_process_delta_time()
		worst = maxf(worst, RenderingServer.viewport_get_measured_render_time_gpu(screen))

	return worst


## Como a lançada pelo herói dali: estoura no que houver no caminho.
func _burst(from: Vector3, toward: Vector3, seconds: float) -> void:
	var start: Vector3 = _halls.to_global(from)
	var end: Vector3 = _halls.to_global(from + (toward - from) * 2.0)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(start, end, Destruction.WORLD_LAYER)
	)
	var ball: Fireball = (load(FireballSpell.BALL_PATH) as PackedScene).instantiate()

	ball.is_indoors = true
	ball.caster = _player
	ball.energy = FireballSpell.energy_for(seconds)
	add_child(ball)
	ball.global_position = hit["position"]
	ball.explode(hit["position"], hit["normal"], hit["collider"])
	print("BOLA a %.1f m, virada para %s" % [start.distance_to(hit["position"]), hit["normal"]])


func _film_fall() -> void:
	var first: int

	_halls.restore()
	await _begin(FALL_FROM, HallsDressing.WAKING + Vector3(60.0, -6.0, 70.0))
	_combat.vitals.god_mode = false
	_combat.vitals.take_damage(_combat.vitals.value(HEALTH) - 1.0)
	_halls.guards["Crypt"].band().map(func(guard: Creature) -> void: guard.alert())
	first = Engine.get_process_frames()
	await get_tree().create_timer(FALL_SECONDS).timeout
	print("QUEDA acordou em %s (%s)" % [_halls.to_local(_player.global_position), _halls.here()])
	_cut("fall", first)


func _film_throne() -> void:
	var most: float = float(_arguments.get("--throne", str(THRONE_SECONDS)))
	var gone: float = 0.0
	var first: int

	await _begin(THRONE_FROM, THRONE_LOOK)
	_boss_pilot = BossPilot.new(_player, BossArena.Tactic.ROLL, 5)
	first = Engine.get_process_frames()

	while gone < most and not _is_throne_won():
		gone += get_physics_process_delta_time()
		_spare_hero()

		if _halls.fight.boss != null:
			_boss_pilot.play(_halls.fight.boss, get_physics_process_delta_time())

		await get_tree().physics_frame

	_boss_pilot.let_go()
	print(
		(
			"TRONO %.1f s, vida %.2f, Aldric %.2f"
			% [gone, _health(), 0.0 if _is_throne_won() else _halls.fight.boss.vitals.share(HEALTH)]
		)
	)
	await get_tree().create_timer(TRIUMPH_SECONDS if _is_throne_won() else 0.1).timeout
	_cut("throne", first)


func _is_throne_won() -> bool:
	return _halls.fight.boss == null or _halls.fight.boss.vitals.is_dead()


## O herói em pé ali, com a vida cheia e a câmera do jogo.
func _begin(from: Vector3, look: Vector3) -> void:
	_combat.let_go_of_the_fight()
	_combat.vitals.refill()
	_combat.vitals.god_mode = false
	_player.velocity = Vector3.ZERO
	_player.global_position = _halls.to_global(from)
	_player.reset_physics_interpolation()
	_player.is_input_enabled = true
	_player.make_camera_current()
	(_player.get_node(^"WeaponHands") as WeaponHands).set_armed(true)
	_combat.model.global_rotation.y = atan2(look.x - from.x, look.z - from.z)
	_combat.camera.look_toward(_halls.to_global(look), -0.1, -0.3)
	await get_tree().create_timer(0.8).timeout


func _spare_hero() -> void:
	if _health() < SPARED_BELOW:
		_combat.vitals.god_mode = true

	_combat.vitals.restore(Vitals.Pool.STAMINA, 1.0)


func _health() -> float:
	return _combat.vitals.share(HEALTH)


## As barras, os avisos e os nomes.
func _show_words(is_shown: bool) -> void:
	for layer: CanvasLayer in find_children("*", "CanvasLayer", true, false):
		layer.offset = Vector2.ZERO if is_shown else Vector2.ONE * 9999.0


func _cut(take: String, first: int) -> void:
	print("CUES %s %d %d" % [take, first, Engine.get_process_frames()])
