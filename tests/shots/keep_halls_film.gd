extends Node3D
## A masmorra fechada das armaduras vivas (KeepHalls) por dentro, sem o mundo em volta, para olhar e
## gravar (Movie Maker, --fixed-fps 30). Tomadas ([--takes=nome,...]; sem isso, as de TAKES):
##   fotos: uma foto por vista de HallViews (ou só as de --views=<nome,...>) em --out=<pasta>, com
##   o que ela custa em desenhos, memória e tempo da placa (o quadro do meio dos últimos);
##   passeio, museu: a câmera anda pelos salões ou só pelo museu, com as armaduras dormindo;
##   oaths, crypt, gallery, stars: o herói luta em cada salão (HallPilot), com a câmera do jogo;
##   [--seed=N]: outra luta; [--care=0.8]: só se esquiva desta parte dos golpes, e leva o resto;
##   bola: a bola de fogo sozinha, no chão, na parede, no pedestal, à queima-roupa e com o herói
##   dentro dela (só se pedida), com o que o pior quadro dela custa à placa;
##   cinza: uma armadura de cada classe, mortas no fogo e depois a ferro (só se pedida);
##   espera: a primeira entrada, com o nome no escuro enquanto os salões se erguem (só se pedida);
##   throne: chega ao Aldric pelo caminho do rei e luta (BossPilot) por THRONE_SECONDS ou
##   [--throne=<segundos>], ou até ele cair.
## Cair aqui dentro e sair pela porta de luz pedem o mundo lá fora: são tomadas do KeepDemoFilm.
## Cada tomada imprime "CUES nome primeiro_quadro último_quadro", para cortar o resto fora. Com
## --watch, sem gravar, diz que efeito ainda faz a placa compilar no meio da luta (CompileWatch);
## com --strays, qual nasce fora dos salões (StrayWatch).

const TAKES: Array[String] = ["passeio", "oaths", "crypt", "gallery", "stars", "throne"]
const LEDGER: String = "user://keep_halls_film_progress.cfg"
const COMPILE_WATCH: GDScript = preload("res://tests/shots/compile_watch.gd")
const STRAY_WATCH: GDScript = preload("res://tests/shots/stray_watch.gd")
const SOUNDS: PackedScene = preload("res://features/audio/world_audio.tscn")
## A porta onde o jogo a põe (ArmorKeepPlan), com os salões KeepDoor.DEPTH abaixo: filmados na
## origem do mundo, escondiam o tiro que nascia no lugar errado.
const DOOR: Vector3 = Vector3(-3898.0, 29.6, 4315.5)
const READY_SECONDS: float = 1.5
## Depois de aparecer lá dentro, até o nome do lugar sair.
const ARRIVAL_SECONDS: float = 6.0
## Parada em cada vista, para a placa acabar de compilar o que ela mostra.
const PHOTO_SECONDS: float = 2.0
const RAISE_FRAMES: int = 30
## A luta de cada salão: de onde o herói parte, para onde olha, até quantos segundos, as magias que
## ele solta ([a partir de que segundo, índice na roda, segundos de carga]) e, onde há dois pisos, o
## pé e o alto da escada.
const FIGHTS: Dictionary[String, Dictionary] = {
	"oaths":
	{
		"room": "Hall of oaths",
		"from": Vector3(22.8, 0.05, 12.0),
		"look": Vector3(60.0, 3.0, 12.0),
		"seconds": 150.0,
		"spells": [[14.0, 2, 1.1], [34.0, 2, 1.1]],
	},
	"crypt":
	{
		"room": "Crypt",
		"from": Vector3(60.0, -3.15, 45.0),
		"look": Vector3(60.0, -1.0, 78.0),
		"seconds": 150.0,
		"spells": [[12.0, 6, 0.8]],
	},
	"gallery":
	{
		"room": "Long gallery",
		"from": Vector3(86.2, -3.15, 66.0),
		"look": Vector3(92.0, 0.0, 12.0),
		"seconds": 180.0,
		"spells": [[9.0, 2, 1.6]],
		"stair": [Vector3(92.0, -3.15, 27.5), Vector3(92.0, 0.05, 17.0)],
	},
	"stars":
	{
		"room": "Star chamber",
		"from": Vector3(91.0, 3.25, -9.0),
		"look": Vector3(70.0, 5.0, -26.0),
		"seconds": 180.0,
		"spells": [[6.0, 0, 3.6], [18.0, 2, 1.0]],
	},
}
## A bola de fogo sozinha: [pés do herói, para onde ela vai até bater, segundos de carga].
const BURSTS: Array[Array] = [
	[Vector3(32.0, 0.05, 12.0), Vector3(43.0, 0.0, 12.0), 1.1],
	[Vector3(38.0, 0.05, 17.0), Vector3(38.0, 1.4, 26.0), 1.1],
	[Vector3(82.0, 3.25, -17.0), Vector3(76.0, 4.0, -20.0), 1.1],
	[Vector3(32.0, 0.05, 12.0), Vector3(35.0, 0.0, 12.0), 2.0],
	[Vector3(32.0, 0.05, 12.0), Vector3(33.4, 0.0, 12.0), 2.0],
]
const BURST_SECONDS: float = 3.4
const THRONE_FROM: Vector3 = Vector3(50.0, 3.25, -20.0)
const THRONE_LOOK: Vector3 = Vector3(-9.0, 5.4, -20.0)
const THRONE_SECONDS: float = 40.0
## Vencido, o quanto ainda se vê dele e do prêmio.
const TRIUMPH_SECONDS: float = 6.0
const HEALTH: Vitals.Pool = Vitals.Pool.HEALTH
## Daqui para baixo ele não morre: o filme é da luta inteira.
const SPARED_BELOW: float = 0.3

var _arguments: Dictionary[String, String] = {}
var _halls: KeepHalls
var _step_ticks: int = 0
var _pilot: HallPilot
## Os golpes que ele levou na luta de agora, o dano deles e a menor parte da vida a que chegou.
var _hurts: int = 0
var _hurt_damage: float = 0.0
var _least: float = 1.0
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
	_open_audio()

	if _arguments.has("--watch"):
		add_child(COMPILE_WATCH.new())

	_run.call_deferred()


## A música e o vento que o jogo toca lá dentro (OpenWorld.open_audio): sem eles o passeio era mudo.
func _open_audio() -> void:
	var sounds: Node = SOUNDS.instantiate()
	var soundscape: Soundscape = sounds.get_node(^"Soundscape")

	add_child(sounds)
	soundscape.listener = _player
	soundscape.day_night = $DayNight
	soundscape.combat = _combat
	soundscape.listen_to_spells(_player.get_node(^"SpellCaster") as SpellCaster)


## Pela porta do jogo (KeepDoor). Como na demo, tudo pronto e ensaiado antes de entrar; is_waiting:
## como no resto do jogo, atrás do nome do lugar.
func _enter_halls(is_waiting: bool) -> void:
	var door: KeepDoor = KeepDoor.make()

	door.position = DOOR
	door.hero = _player
	door.day_night = $DayNight
	add_child(door)
	(_player.get_node(^"LootToast") as LootToast).prepare_icons()
	_step_ticks = Time.get_ticks_msec()
	# Ainda não há chão debaixo dele.
	_player.set_physics_process(false)

	if is_waiting:
		door.enter()
		await door.entered
	else:
		await door.make_ready(_tell_step)
		door._go_in()

	_player.set_physics_process(true)
	_halls = door.halls

	if _arguments.has("--strays"):
		var watch: Node = STRAY_WATCH.new()

		watch.hero = _player
		add_child(watch)


## Quanto cada passo da obra segurou o quadro: a linha da espera fica parada esse tempo.
func _tell_step(share: float) -> void:
	var now: int = Time.get_ticks_msec()

	print("OBRA %.2f %d ms" % [share, now - _step_ticks])
	_step_ticks = now


func _run() -> void:
	var chosen: PackedStringArray = _arguments.get("--takes", ",".join(TAKES)).split(",", false)
	var began: int = Time.get_ticks_msec()

	await _enter_halls("espera" in chosen)
	print("HALLS prontos em %d ms" % (Time.get_ticks_msec() - began))

	if "espera" in chosen:
		await get_tree().create_timer(ARRIVAL_SECONDS).timeout
		_cut("espera", 1)

	await get_tree().create_timer(READY_SECONDS).timeout
	print("MARCA entrada %d" % Engine.get_process_frames())

	if "fotos" in chosen:
		await _take_photos()

	for tour in HallViews.TOURS:
		if tour in chosen:
			await _film_tour(tour)

	if "bola" in chosen:
		await _film_bursts()

	if "cinza" in chosen:
		await _film_ashes()

	for take in FIGHTS:
		if take in chosen:
			await _film_fight(take, FIGHTS[take])

	if "throne" in chosen:
		await _film_throne()

	get_tree().quit()


func _take_photos() -> void:
	var wanted: PackedStringArray = _arguments.get("--views", "").split(",", false)

	_show_words(false)
	_lens.make_current()
	await _hold_guards(true)

	for view in HallViews.ALL.filter(
		func(one: Array) -> bool: return wanted.is_empty() or one[0] in wanted
	):
		_player.global_position = _halls.to_global(view[1] + Vector3.DOWN * 1.6)
		_player.hide()
		_player.set_physics_process(false)
		_look(view[1], view[2])

		var costs: Array[float] = await _card_times(PHOTO_SECONDS)

		# Os primeiros quadros são os da placa compilando.
		costs = costs.slice(costs.size() >> 1)
		costs.sort()

		get_viewport().get_texture().get_image().save_jpg(
			"%s/%s.jpg" % [_arguments["--out"], view[0]], 0.92
		)
		print("FOTO %s %s placa=%.2f ms" % [view[0], HallViews.cost(), costs[costs.size() >> 1]])

	await _hold_guards(false)
	_player.show()
	_player.set_physics_process(true)
	_show_words(true)


## Os de todos os salões, parados na pose em que esperam: acordados, matavam o herói e a magia deles
## entrava na conta. Os de longe só nascem com ele perto, e por isso correm um instante antes.
func _hold_guards(is_held: bool) -> void:
	var bands: Array = _halls.guards.values()

	for band: HallGuards in bands:
		band.process_mode = PROCESS_MODE_ALWAYS if is_held else PROCESS_MODE_INHERIT

	for _frame in RAISE_FRAMES if is_held else 0:
		await get_tree().process_frame

	for band: HallGuards in bands:
		band.process_mode = PROCESS_MODE_INHERIT

		for guard in band.band():
			guard.process_mode = PROCESS_MODE_DISABLED if is_held else PROCESS_MODE_INHERIT


func _film_tour(take: String) -> void:
	var tour: Array = HallViews.TOURS[take]
	var first: int

	_show_words(false)
	_lens.make_current()
	_player.is_input_enabled = false
	_player.hide()
	_player.set_physics_process(false)
	_aim_tour(tour[0], 0.0)
	await _hold_guards(true)
	await get_tree().create_timer(READY_SECONDS).timeout
	first = Engine.get_process_frames()

	for leg: Array in tour:
		var gone: float = 0.0

		while gone < leg[4]:
			_aim_tour(leg, gone / float(leg[4]))
			await get_tree().process_frame
			gone += get_process_delta_time()

	_cut(take, first)
	await _hold_guards(false)
	_player.show()
	_player.set_physics_process(true)
	_show_words(true)


func _aim_tour(leg: Array, share: float) -> void:
	var eased: float = smoothstep(0.0, 1.0, share) * 0.4 + share * 0.6

	_look(leg[0].lerp(leg[1], eased), leg[2].lerp(leg[3], eased))
	# Os guardas dormem: o herói acompanha a câmera só para os salões aparecerem.
	_player.global_position = _lens.global_position + Vector3.UP * 3.0


## De onde e para onde a câmera olha, em metros da planta.
func _look(from: Vector3, at: Vector3) -> void:
	_lens.look_at_from_position(_halls.to_global(from), _halls.to_global(at))


func _film_fight(take: String, fight: Dictionary) -> void:
	var band: HallGuards = _halls.guards[fight["room"]]
	var spells: Array = fight["spells"].duplicate()
	var first: int
	var gone: float = 0.0

	await _begin(fight["from"], fight["look"])
	_pilot = HallPilot.new(_player, hash(take) + int(_arguments.get("--seed", "0")))
	_pilot.stair.assign(fight.get("stair", []).map(_halls.to_global))
	_pilot.care = float(_arguments.get("--care", "1"))
	_hurts = 0
	_hurt_damage = 0.0
	_least = 1.0
	_combat.hurt.connect(_on_hero_hurt)
	first = Engine.get_process_frames()

	while gone < fight["seconds"] and band.left() > 0:
		var delta: float = get_physics_process_delta_time()

		gone += delta
		_spare_hero()

		if (
			not spells.is_empty()
			and gone >= spells[0][0]
			and not _pilot.is_casting()
			and _pilot.sees(band.band())
		):
			var spell: Array = spells.pop_front()

			print("MAGIA %d aos %.1f s, com %d de pé" % [spell[1], gone, band.left()])
			_pilot.cast(spell[1], spell[2])

		_pilot.play(band.band(), delta)
		await get_tree().physics_frame

	_pilot.let_go()
	_combat.hurt.disconnect(_on_hero_hurt)
	print("LUTA %s %.1f s, sobraram %d, vida %.2f" % [take, gone, band.left(), _health()])
	print("LEVOU %d golpes, %.0f de dano, menor vida %.2f" % [_hurts, _hurt_damage, _least])
	await get_tree().create_timer(3.4 if band.left() == 0 else 0.4).timeout
	_cut(take, first)


func _film_bursts() -> void:
	var first: int = Engine.get_process_frames()

	# Só a bola: os guardas não acordam com ela.
	await _hold_guards(true)

	for burst in BURSTS:
		var calm: float

		await _begin(burst[0], burst[1])
		calm = (await _card_times(0.4)).max()
		await get_tree().physics_frame
		_burst(burst[0] + Vector3.UP * 1.4, burst[1], burst[2])
		print(
			(
				"PLACA %.1f ms antes, %.1f ms no pior quadro"
				% [calm, (await _card_times(BURST_SECONDS)).max()]
			)
		)

	_cut("bola", first)


func _film_ashes() -> void:
	var first: int = Engine.get_process_frames()

	await _begin(HallDeaths.HERO, HallDeaths.MIDDLE)
	_show_words(false)
	_lens.make_current()
	_look(HallDeaths.SEEN_FROM, HallDeaths.MIDDLE + Vector3.UP * 0.7)

	for is_fire: bool in [true, false]:
		var doomed: Array[Creature] = HallDeaths.line_up(_halls)

		await get_tree().create_timer(HallDeaths.WAKE_SECONDS).timeout
		HallDeaths.load_dice(doomed)

		if is_fire:
			_burst(HallDeaths.MIDDLE + Vector3(-4.0, 1.4, 0.0), HallDeaths.MIDDLE, 1.1)
		else:
			doomed.map(HallDeaths.cut_down.bind(_player))

		await get_tree().create_timer(HallDeaths.SECONDS).timeout

	_cut("cinza", first)
	_show_words(true)
	_player.make_camera_current()


## O tempo da placa (ms) em cada quadro destes segundos.
func _card_times(seconds: float) -> Array[float]:
	var screen: RID = get_viewport().get_viewport_rid()
	var costs: Array[float] = []
	var gone: float = 0.0

	RenderingServer.viewport_set_measure_render_time(screen, true)

	while gone < seconds:
		await get_tree().process_frame
		gone += get_process_delta_time()
		costs.append(RenderingServer.viewport_get_measured_render_time_gpu(screen))

	return costs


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


func _on_hero_hurt(damage: float, _from: Vector3) -> void:
	_hurts += 1
	_hurt_damage += damage
	_least = minf(_least, _health())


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
