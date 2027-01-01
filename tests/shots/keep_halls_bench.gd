extends "res://tests/shots/standard_bench.gd"
## fps da masmorra fechada no jogo de verdade, com o mundo em volta carregado: diante do portão,
## em cada salão (da porta por onde se entra, dando a volta com a câmera; e no meio dele, com os
## guardas de lá em cima do herói), uma explosão de carga cheia lá dentro e a luta com o Aldric.
## Rodar com --keep, sem gravar: o ritmo da gravação não é o do jogo. Cada etapa sai na linha de
## standard_bench.gd e noutra com desenhos, triângulos, memória de vídeo, scripts e física.
## [--only=nome,...] só os salões (e "portao", "explosao", "aldric") da lista; [--world=240] quantos
## segundos esperar o mundo assentar: medir com ele ainda carregando é medir o carregamento.

const WILDS: PackedScene = preload("res://features/wilds/wilds.tscn")
const OWNER_GRAPHICS: Dictionary = preload("res://tests/shots/action_bench.gd").OWNER_GRAPHICS
const NEAR_RINGS: int = 3
const WORLD_LIMIT_SECONDS: String = "240"
const LOOK_SECONDS: float = 8.0
const FIGHT_SECONDS: float = 12.0
const SETTLE_SECONDS: float = 3.0
## Por salão, na planta: onde ele entra, para onde olha de lá, e o meio, onde se luta.
const SPOTS: Dictionary[String, Array] = {
	"Threshold": [Vector3(0.0, 3.25, 13.0), Vector3(0.0, 4.5, 0.0)],
	"Hall of oaths":
	[Vector3(27.5, 0.05, 12.0), Vector3(60.0, 2.0, 12.0), Vector3(45.0, 0.05, 12.0)],
	"Crypt": [Vector3(60.0, -3.15, 42.5), Vector3(60.0, -1.0, 78.0), Vector3(60.0, -3.15, 60.0)],
	"Long gallery":
	[Vector3(84.0, -3.15, 68.5), Vector3(92.0, 0.0, 10.0), Vector3(91.0, -3.15, 40.0)],
	"Star chamber":
	[Vector3(92.0, 3.25, -7.0), Vector3(74.0, 5.0, -22.0), Vector3(77.5, 3.25, -12.0)],
	"Throne hall": [Vector3(40.5, 3.25, -20.0), Vector3(-8.0, 6.0, -20.0)],
}
const BLAST_ROOM: String = "Star chamber"
const FIGHT_FROM: Vector3 = Vector3(5.0, 0.05, 1.0)
const WAKE_LIMIT_SECONDS: float = 20.0
const MEGABYTE: float = 1048576.0
const MILLION: float = 1.0e6

var _wilds: Wilds
var _door: KeepDoor


func _run() -> void:
	var chosen: PackedStringArray = _arguments.get("--only", "").split(",", false)
	var steps: Dictionary[String, Callable] = {"portao": _measure_gate}

	for title in SPOTS:
		steps[title] = _measure_hall.bind(title)

	steps["explosao"] = _measure_blast
	steps["aldric"] = _measure_aldric
	await _start_keep()

	for step in steps:
		if chosen.is_empty() or step in chosen:
			await steps[step].call()

	get_tree().quit()


func _start_keep() -> void:
	var limit: float = float(_arguments.get("--world", WORLD_LIMIT_SECONDS))
	var began: int = Time.get_ticks_msec()

	_wilds = WILDS.instantiate()
	add_child(_wilds)

	for setting: GameSettings.Setting in OWNER_GRAPHICS:
		GameSettings.choose(setting, OWNER_GRAPHICS[setting])

	_player = _wilds.open_world().player
	_door = KeepVisit.castle_of(_wilds.open_world()).door

	while not (_wilds.is_settled() or _wilds.streamer.complete_rings() >= NEAR_RINGS):
		await get_tree().process_frame

		if Time.get_ticks_msec() - began > limit * MILLISECONDS_PER_SECOND:
			break

	# Como a demo, atrás da tela de carregamento dela.
	await KeepVisit.prepare(_wilds.open_world())
	(_player.get_node(^"PlayerCombat") as PlayerCombat).vitals.god_mode = true
	_player.make_camera_current()
	print(
		(
			"BENCH mundo em %.0f s, assentado=%s, aneis=%d"
			% [
				(Time.get_ticks_msec() - began) / MILLISECONDS_PER_SECOND,
				_wilds.is_settled(),
				_wilds.streamer.complete_rings(),
			]
		)
	)
	await get_tree().create_timer(SETTLE_SECONDS).timeout


func _measure_gate() -> void:
	await _weigh("portao", LOOK_SECONDS, _look_around)


func _measure_hall(title: String) -> void:
	var spots: Array = SPOTS[title]
	var step: String = title.to_snake_case()

	await _stand_in(spots[0], spots[1])
	await _weigh(step, LOOK_SECONDS, _look_around)

	if spots.size() > 2:
		await _stand_in(spots[2], spots[1])
		await _weigh(step + "_luta", FIGHT_SECONDS, _sweep_running)


## A magia mais pesada do jogo, no salão mais largo.
func _measure_blast() -> void:
	var spots: Array = SPOTS[BLAST_ROOM]

	await _stand_in(spots[0], spots[1])
	_cast(_player.get_node(^"ExplosionSpell"), ExplosionSpell.FULL_CHARGE_SECONDS)
	await _weigh("explosao_carga", ExplosionSpell.FULL_CHARGE_SECONDS)
	await _weigh("explosao_estouro", BLAST_SECONDS)


func _measure_aldric() -> void:
	var middle: Vector3 = HallsDressing.ARENA_CENTER
	var gone: float = 0.0
	var boss: Boss

	await _stand_in(middle + FIGHT_FROM, middle)
	boss = _door.halls.fight.boss

	while boss.state() != Boss.State.CHASE and gone < WAKE_LIMIT_SECONDS:
		gone += get_physics_process_delta_time()
		await get_tree().physics_frame

	await _weigh("aldric", FIGHT_SECONDS)


## O herói dentro da masmorra, em from, olhando para look (na planta dos salões).
func _stand_in(from: Vector3, look: Vector3) -> void:
	if _door.halls == null or not _door.halls.is_inside(_player.global_position):
		_door.give.use()
		await _door.entered
		await get_tree().create_timer(SETTLE_SECONDS).timeout

	_player.velocity = Vector3.ZERO
	_player.global_position = _door.halls.to_global(from)
	_player.reset_physics_interpolation()
	_camera().look_toward(_door.halls.to_global(look), -0.1, -0.3)
	await get_tree().create_timer(SETTLE_SECONDS).timeout


func _weigh(step: String, seconds: float, turn: Callable = Callable()) -> void:
	await _record(step, seconds, turn)
	print(
		(
			"BENCH custo %s desenhos=%d triangulos=%.2fM video=%.0fMB scripts_ms=%.1f fisica_ms=%.1f"
			% [
				step,
				_counted(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
				_counted(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / MILLION,
				_counted(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / MEGABYTE,
				Performance.get_monitor(Performance.TIME_PROCESS) * MILLISECONDS_PER_SECOND,
				Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * MILLISECONDS_PER_SECOND,
			]
		)
	)


static func _counted(what: RenderingServer.RenderingInfo) -> float:
	return RenderingServer.get_rendering_info(what)
