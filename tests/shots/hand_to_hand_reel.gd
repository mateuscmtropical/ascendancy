extends Node3D
## Mesmo chão, câmera e entradas nas duas revisões. O log marca cada contato no clipe
## individual, inclusive quando um alvo segurou o corpo por alguns quadros.
const PUNCH: StringName = &"attack_punch"
const KICK: StringName = &"attack_kick"
const FISTS: Array[StringName] = [PUNCH, PUNCH, PUNCH, PUNCH]
const FEET: Array[StringName] = [KICK, KICK, KICK]
const MIXED: Array[StringName] = [PUNCH, KICK, PUNCH, PUNCH]
const AHEAD := Vector3.BACK

var _player: PlayerController
var _home: Vector3
var _target: Creature
var _side := Camera3D.new()
var _fighter: UnarmedFighter
var _take: String
var _first: int
var _count: int
var _failed := false


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	seed(3012)
	var stage: Node3D = preload("res://tests/shots/creature_fight.tscn").instantiate()
	stage.set_script(null)
	var grass := StandardMaterial3D.new()
	grass.albedo_color = Color(0.2, 0.33, 0.13)
	stage.get_node("Ground").material_override = grass
	DuskGrove.plant(stage, true)
	add_child(stage)
	_player = stage.get_node("Player")
	add_child(_side)
	_player.make_camera_current()
	_home = _player.global_position
	_fighter = _player.get_node("UnarmedFighter")
	_fighter.strike_reached.connect(_contact)
	_player.get_node("BlowFeel").blow_felt.connect(_impact)
	var inventory: Inventory = _player.get_node("Inventory")
	for item in [&"espada_curta", &"broquel"]:
		inventory.unequip(item)
	await _wait(0.7)
	await _sequence("bare", FISTS)
	await _sequence("kicks", FEET)
	inventory.add_item(&"manoplas_ferro", 1)
	inventory.equip(&"manoplas_ferro")
	await _sequence("gauntlets", FISTS)
	await _sequence("contact", FISTS, true)
	inventory.add_item(&"botas_couro", 1)
	inventory.equip(&"botas_couro")
	await _sequence("boots", FEET)
	await _sequence("flying", FEET, false, true)
	await _sequence("mixed", MIXED, true)
	await _clear()
	print("REEL ", "FAILED" if _failed else "COMPLETE")
	get_tree().quit(1 if _failed else 0)


func _sequence(
	label: String, actions: Array[StringName], target: bool = false, running: bool = false
) -> void:
	_take = label
	_count = 0
	await _clear()
	_player.global_position = _home - AHEAD * (5.4 if running else 0.0)
	_player.velocity = Vector3.ZERO
	_player._model.rotation.y = 0.0
	_player.get_node("CameraYaw").rotation.y = PI
	if target:
		_player.make_camera_current()
		_rival()
	else:
		_side.make_current()
	await _wait(0.55)
	_first = _frame()
	if running:
		_send_action(&"move_forward", true)
	await _wait(0.32)
	for index in actions.size():
		await _tap(actions[index])
		if index + 1 < actions.size():
			await _until_link(index + 1)
	if running:
		await _wait(0.53)
		_send_action(&"move_forward", false)
	await _wait(1.05)
	print("CUES %s %d %d" % [label, _first, _frame()])
	if _count != actions.size():
		_failed = true
		push_error("Missing strikes in %s, got %d" % [label, _count])


## A entrada cai no buffer de 120 ms. A pausa real no acerto não come a próxima tecla.
func _until_link(expected: int) -> void:
	for tick in 90:
		var move := _fighter.current_move()
		var left := ComboRhythm.link_seconds(move) - _fighter.move_seconds()
		if _count >= expected and left <= 0.06 * _fighter.animation_speed_of(move):
			return
		await get_tree().physics_frame
	_failed = true


func _process(_delta: float) -> void:
	if _player == null or not _side.current:
		return
	var center := _player.global_position + AHEAD * 0.44
	_side.global_position = center + Vector3(-3.8, 1.24, 0.45)
	_side.look_at(center + Vector3.UP * 0.99)
	_side.fov = 37.0


func _contact(move: FighterMoves.Move) -> void:
	_count += 1
	var clip := _fighter.animation_of(move)
	print("STRIKE %s %s %d" % [_take, clip, _frame() - _first])


func _impact(stop: float, metres: float) -> void:
	print("IMPACT %s %d %.3f %.3f" % [_take, _frame() - _first, stop, metres])


func _frame() -> int:
	if DisplayServer.get_name() == "headless":
		return Engine.get_physics_frames()
	return Engine.get_frames_drawn()


func _rival() -> void:
	_target = Creature.new()
	_target.species = Creature.Species.BANDIT_CHIEF
	_target.prey = _player
	_target.ground = func(_x: float, _z: float) -> float: return 0.0
	_target.position = _home + AHEAD * 1.2
	_target.seed_random(40)
	add_child(_target)
	_target.look_at(_home)
	_target.group = [_target]
	_target._cooldown = 99.0
	_target.vitals.set_base_maximum(Vitals.Pool.HEALTH, 900.0)
	_target.vitals.refill()


func _clear() -> void:
	if is_instance_valid(_target):
		_target.queue_free()
	(_player.get_node("Vitals") as Vitals).refill()
	await _wait(0.4)


func _tap(action: StringName) -> void:
	_send_action(action, true)
	await _wait(0.05)
	_send_action(action, false)


func _send_action(action: StringName, down: bool) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = down
	Input.parse_input_event(event)


func _wait(seconds: float) -> void:
	for step in roundi(seconds * 60):
		await get_tree().physics_frame
