extends Node3D
## Prints do Cavaleiro renegado na masmorra dele, no mundo de verdade: cada cena de SCENES põe a
## luta num instante exato (chefe e corpo andam à mão, 1/60 s por passo: serve em máquina sem
## placa) e tira uma foto. O herói fica escondido na porta; o alvo é um ponto na frente do chefe.
## Argumentos (depois de --): --shot-out=<png> (vira <nome>_<cena>.png), [--only=cena,cena],
## [--time-of-day=0.4].

const BOSS_ID: StringName = &"boss_2"
const STEP: float = 1.0 / 60.0
const SETTLE_FRAMES: int = 4
const SETTLE_LIMIT_SECONDS: float = 240.0
const LEDGER_PATH: String = "user://knight_shots_progress.cfg"
## Cena -> fase, golpe (vazio: o que faz a fase começar), segundos dele, onde o alvo está e onde
## fica a câmera (direita dele, altura, frente dele), em metros.
const SCENES: Dictionary[String, Array] = {
	"1_costas": [1, &"", 0.3, 4.0, Vector3(1.9, 1.9, -3.0)],
	"2_adagas": [1, &"twin_fangs", 0.74, 2.2, Vector3(-0.9, 1.5, 3.4)],
	"3_troca": [2, &"vow", 1.2, 5.0, Vector3(-1.8, 1.6, 3.2)],
	"4_espada": [2, &"cross_cuts", 0.88, 2.6, Vector3(1.6, 1.5, 3.6)],
	"5_alto": [2, &"held_overhead", 1.2, 2.6, Vector3(-3.4, 1.4, 1.8)],
	"6_grito": [3, &"vow", 1.75, 5.0, Vector3(-2.4, 1.7, 6.5)],
	"7_grito_longe": [3, &"vow", 1.75, 9.0, Vector3(-2.0, 2.4, 11.0)],
	"8_saque_adagas": [3, &"drawn_fangs", 0.87, 2.0, Vector3(1.0, 1.5, 3.2)],
	"9_salto": [3, &"drawn_judgement", 0.95, 6.0, Vector3(-4.2, 1.5, 3.4)],
	"10_folego": [3, &"winded", 0.7, 3.0, Vector3(-2.8, 1.4, 2.6)],
	"11_estocada": [2, &"lunging_thrust", 0.75, 5.0, Vector3(3.4, 1.5, 1.6)],
	"12_twin_costas": [1, &"twin_fangs", 1.0, 2.2, Vector3(1.9, 1.35, -3.0)],
	"13_flurry_costas": [1, &"fang_flurry", 1.55, 2.2, Vector3(2.2, 1.3, -2.8)],
}
const SHARES: Dictionary[int, float] = {1: 0.86, 2: 0.6, 3: 0.33}

var _arguments: Dictionary[String, String] = {}
var _target: Node3D = Node3D.new()

@onready var _wilds: Wilds = $Wilds
@onready var _camera: Camera3D = $Camera


func _ready() -> void:
	for argument in OS.get_cmdline_user_args():
		_arguments[argument.get_slice("=", 0)] = argument.substr(argument.find("=") + 1)

	add_child(_target)
	_wilds.show_scenery()
	_camera.far = OpenWorld.CAMERA_FAR
	_camera.make_current()
	_wilds.streamer.focus = _camera
	_wilds.set_time_of_day(_arguments.get("--time-of-day", "0.4").to_float())
	_run.call_deferred()


func _run() -> void:
	var dungeons: Array[Dungeon] = _wilds.open_world().dungeons
	var dungeon: Dungeon = dungeons[dungeons.find_custom(
		func(one: Dungeon) -> bool: return one.boss_id == BOSS_ID
	)]
	var fight: BossFight = dungeon.get_node("BossFight")
	var hero: Node3D = _wilds.open_world().player

	hero.visible = false
	hero.set_physics_process(false)
	fight.set_physics_process(false)
	BossLedger.path = LEDGER_PATH
	_camera.global_position = fight.global_position + Vector3.UP * 2.0
	await _settle()

	for scene: String in SCENES:
		if _arguments.has("--only") and not scene in _arguments["--only"].split(","):
			continue

		await _shoot(scene, fight)

	print("SHOT fim")
	get_tree().quit()


func _settle() -> void:
	var limit: int = Time.get_ticks_msec() + int(SETTLE_LIMIT_SECONDS * 1000.0)

	while not _wilds.is_settled() and Time.get_ticks_msec() < limit:
		await get_tree().process_frame


func _shoot(scene: String, fight: BossFight) -> void:
	var how: Array = SCENES[scene]
	var boss: Boss = _fresh_boss(fight, how)
	var side: Vector3 = how[4]

	_camera.global_position = (
		boss.global_position
		+ boss.global_basis.x * side.x
		+ Vector3.UP * side.y
		+ boss.global_basis.z * side.z
	)
	_camera.look_at(boss.global_position + Vector3.UP * 1.35)

	for frame in SETTLE_FRAMES:
		await get_tree().process_frame

	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(
		_arguments["--shot-out"].get_basename() + "_" + scene + ".png"
	)
	print("SHOT %s weapon=%s state=%d" % [scene, boss._weapon, boss.state()])


## Um chefe novo, de pé, na fase e no instante da cena; daí em diante só anda à mão.
func _fresh_boss(fight: BossFight, how: Array) -> Boss:
	fight.restore()

	var boss: Boss = fight.boss
	var pool: Vitals.Pool = Vitals.Pool.HEALTH

	_target.global_position = boss.global_position + boss.global_basis.z * how[3]
	boss.prey = _target
	boss.set_physics_process(false)
	boss.rouse()
	_advance(boss, Boss.RISE_SECONDS + 0.2)

	if how[1] != &"vow" and how[0] > 1:
		boss.phase = how[0]
		BossVow.finish(boss)

		if how[0] == 3:
			boss._boss_body().kindle()

	_begin(boss, how)
	boss.vitals._set_value(pool, boss.vitals.maximum(pool) * SHARES[how[0]])
	_advance(boss, how[2])
	boss._boss_body().process_mode = Node.PROCESS_MODE_ALWAYS

	return boss


func _begin(boss: Boss, how: Array) -> void:
	match how[1]:
		&"":
			pass
		&"vow":
			boss.phase = how[0] - 1
			boss._weapon = BossCatalog.of(BOSS_ID)["arms"][boss.phase]
			boss._boss_body().arm(boss._weapon)
			BossVow.start(boss)
		&"winded":
			boss._lose_breath(BossCatalog.rage_of(BOSS_ID, how[0]))
		_:
			boss._start_move(how[1])


func _advance(boss: Boss, seconds: float) -> void:
	var player: AnimationPlayer = boss._boss_body()._animation_player
	var models: Array[Node] = boss.find_children("*", "KnightModel", true, false)

	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL

	for tick in ceili(seconds / STEP):
		boss._physics_process(STEP)
		player.advance(STEP)
		models[0]._process(STEP)
