extends Node3D
## Fotos da Tower Roc fazendo o que ela faz, na torre do meio e longe do mundo: o aviso, a briga e a
## carona. Argumentos (depois de --): --shot-out=<png> (vira <nome>_<foto>.png).

const LEDGER: String = "user://roc_shots.cfg"

var _out: String = ""
var _country: RocCountry

@onready var _camera: Camera3D = $Camera
@onready var _hero: PlayerController = $Player


func _ready() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--shot-out="):
			_out = argument.trim_prefix("--shot-out=").get_basename()

	BossLedger.path = LEDGER
	DirAccess.remove_absolute(LEDGER)

	for layer in _hero.find_children("*", "CanvasLayer", true, false):
		(layer as CanvasLayer).hide()

	_country = RocCountry.new(null, _hero)
	_country.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_country)
	_camera.make_current()
	_run.call_deferred()


func _run() -> void:
	var roc: TowerRoc = _country.roc
	var nest: Vector3 = _country.towers[1].nest()

	$Ground.position = _country.towers[1].position
	_hero.global_position = _country.towers[1].drop_spot() + Vector3.UP * 0.2
	await _shoot("warn", 1.5, nest, Vector3(9.0, 4.0, 9.0))
	_country._on_egg_used()
	await _until(RocQuarrel.Act.PECK)
	await _shoot("peck", 0.8, nest, Vector3(10.0, 3.0, 8.0))
	await _until(RocQuarrel.Act.BUFFET)
	await _shoot("gust", 0.95, nest, Vector3(12.0, 4.0, 9.0))
	await _until(RocQuarrel.Act.SHRIEK)
	await _shoot("shriek", 0.6, roc.global_position, Vector3(8.0, -4.0, 14.0))
	await _until(RocQuarrel.Act.DIVE)
	await _shoot("dive", 0.55, nest, Vector3(13.0, 5.0, 10.0))
	await _shoot("claws", 0.45, nest, Vector3(13.0, 5.0, 10.0))
	roc.quit_quarrel(1)

	while roc.state != TowerRoc.State.ROOST:
		await get_tree().physics_frame

	for meal in RocTrust.ENOUGH:
		RocTrust.feed()

	_country._on_meal_used()
	await _shoot("lift", 1.3, nest, Vector3(12.0, 2.0, 12.0))
	await _shoot("carry", 7.0, Vector3.INF, Vector3(9.0, 1.0, 12.0))
	await _shoot("under", 0.7, Vector3.INF, Vector3(-3.0, -7.0, 9.0))
	DirAccess.remove_absolute(LEDGER)
	get_tree().quit()


func _until(act: RocQuarrel.Act) -> void:
	while _country.roc.quarrel.act != act:
		(_hero.get_node(^"PlayerCombat") as PlayerCombat).vitals.refill()
		await get_tree().physics_frame


## Espera seconds de jogo e grava; middle INF: em volta dela.
func _shoot(shot: String, seconds: float, middle: Vector3, off: Vector3) -> void:
	var spot: Vector3

	await get_tree().create_timer(seconds, false, true).timeout
	spot = _country.roc.global_position + Vector3.UP if middle == Vector3.INF else middle
	_camera.look_at_from_position(spot + off, spot + Vector3.UP * 2.0)
	get_tree().paused = true

	for _frame in 8:
		await get_tree().process_frame

	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s_%s.png" % [_out, shot])
	print("SHOT ", shot)
	get_tree().paused = false
