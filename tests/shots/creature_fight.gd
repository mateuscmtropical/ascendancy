extends Node3D
## Luta de balanceamento contra um bando de uma espécie (--creature=boar|slime|wolf|goblin), num
## chão plano: um piloto simples joga pelo jogador com espada e escudo (vai até o bicho mais perto,
## corta, ergue o escudo quando um bicho avisa o golpe, rola para o lado se cansou) e no fim imprime
## o placar: quantos morreram, em quanto tempo, quanta vida o jogador perdeu e quantas vezes caiu.
## Grava com --write-movie; sem vídeo, roda headless e só imprime.

const OFFSCREEN_POSITION: Vector2i = Vector2i(-20000, -20000)
const CREATURE_ARGUMENT: String = "--creature="
const SPECIES_BY_NAME: Dictionary[String, Creature.Species] = {
	"boar": Creature.Species.BOAR,
	"slime": Creature.Species.SLIME,
	"wolf": Creature.Species.WOLF,
	"goblin": Creature.Species.GOBLIN,
}
const ARCHERS: int = 2
const GROUP_DISTANCE: float = 14.0
const GROUP_SPREAD: float = 3.0
const MAX_SECONDS: float = 75.0
const SLASH_EVERY_SECONDS: float = 0.4
## Ergue o escudo contra quem avisa o golpe a menos disto.
const THREAT_DISTANCE: float = 3.5
const SPRINT_DISTANCE: float = 8.0
const LOW_STAMINA: float = 25.0
const GROUND_STRETCH: float = 4.0
const END_HOLD_SECONDS: float = 2.0
const SLASH_ACTION: StringName = &"attack_punch"
const SHIELD_ACTION: StringName = &"attack_kick"

var _species: Creature.Species = Creature.Species.SLIME
var _creatures: Array[Creature] = []
var _seconds: float = 0.0
var _slash_wait: float = 0.0
var _kills: int = 0
var _falls: int = 0
var _health_lost: float = 0.0
var _is_over: bool = false

@onready var _player: PlayerController = $Player
@onready var _vitals: Vitals = $Player/Vitals
@onready var _combat: PlayerCombat = $Player/PlayerCombat
@onready var _dodge: PlayerDodge = $Player/PlayerDodge
@onready var _camera_yaw: Node3D = $Player/CameraYaw
@onready var _caption: Label = $Interface/Caption


func _ready() -> void:
	DisplayServer.window_set_position(OFFSCREEN_POSITION)
	($Ground as Node3D).scale = Vector3.ONE * GROUND_STRETCH
	_read_species()
	_player.make_camera_current()
	_combat.hurt.connect(_on_player_hurt)
	_vitals.died.connect(_on_player_fell)
	_press(&"toggle_weapon", true)
	_press(&"toggle_weapon", false)
	_spawn_group()


func _physics_process(delta: float) -> void:
	var target: Creature = _nearest_alive()

	_seconds += delta
	_slash_wait = maxf(_slash_wait - delta, 0.0)
	_caption.text = _score()

	if _is_over:
		return

	if target == null or _seconds >= MAX_SECONDS:
		_finish()

		return

	_fight(target)


func _fight(target: Creature) -> void:
	var to_target: Vector3 = target.global_position - _player.global_position
	var distance: float = Vector2(to_target.x, to_target.z).length()
	var reach: float = Creature.REACH_BY_SPECIES[_species] + 0.6

	_camera_yaw.global_rotation.y = atan2(-to_target.x, -to_target.z)

	if _is_threatened():
		_raise_shield()

		return

	_lower_shield()

	if _vitals.is_tired() and distance < THREAT_DISTANCE:
		_dodge.start(_camera_yaw.global_basis.x)

		return

	_walk(distance > reach, distance > SPRINT_DISTANCE)

	if distance <= reach and _slash_wait <= 0.0:
		_slash_wait = SLASH_EVERY_SECONDS
		_press(SLASH_ACTION, true)
		_press(SLASH_ACTION, false)


func _is_threatened() -> bool:
	for creature in _creatures:
		var is_close: bool = (
			creature.global_position.distance_to(_player.global_position) < THREAT_DISTANCE
		)

		if is_instance_valid(creature) and creature.is_winding_up() and is_close:
			return _vitals.value(Vitals.Pool.STAMINA) > LOW_STAMINA

	return false


func _raise_shield() -> void:
	_walk(false, false)

	if not Input.is_action_pressed(SHIELD_ACTION):
		_press(SHIELD_ACTION, true)


func _lower_shield() -> void:
	if Input.is_action_pressed(SHIELD_ACTION):
		_press(SHIELD_ACTION, false)


func _walk(is_going: bool, is_sprinting: bool) -> void:
	var held: Dictionary[StringName, bool] = {
		&"move_forward": is_going,
		&"sprint": is_going and is_sprinting,
	}

	for action in held:
		var toggle: Callable = Input.action_press if held[action] else Input.action_release

		toggle.call(action)


func _press(action: StringName, is_pressed: bool) -> void:
	var event: InputEventAction = InputEventAction.new()

	event.action = action
	event.pressed = is_pressed
	Input.parse_input_event(event)


func _read_species() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with(CREATURE_ARGUMENT):
			_species = SPECIES_BY_NAME[argument.trim_prefix(CREATURE_ARGUMENT)]


func _spawn_group() -> void:
	var size: int = CreatureRings.GROUP_BY_SPECIES[_species].y
	var center: Vector3 = Vector3(0.0, 0.0, -GROUP_DISTANCE)

	for index in size:
		var creature: Creature = Creature.new()
		var angle: float = TAU * index / size

		creature.species = _species
		creature.is_archer = _species == Creature.Species.GOBLIN and index < ARCHERS
		creature.prey = _player
		creature.position = center + Vector3(sin(angle), 0.0, cos(angle)) * GROUP_SPREAD
		creature.group = _creatures
		creature.died.connect(_on_creature_died)
		_creatures.append(creature)
		add_child(creature)


func _nearest_alive() -> Creature:
	var nearest: Creature = null
	var nearest_distance: float = INF

	for creature in _creatures:
		var distance: float = creature.global_position.distance_to(_player.global_position)

		if not creature.vitals.is_dead() and distance < nearest_distance:
			nearest = creature
			nearest_distance = distance

	return nearest


func _on_creature_died(creature: Creature) -> void:
	_kills += 1
	_creatures.erase(creature)


func _on_player_hurt(damage: float, _from_point: Vector3) -> void:
	_health_lost += damage


func _on_player_fell() -> void:
	_falls += 1


func _score() -> String:
	var total: int = CreatureRings.GROUP_BY_SPECIES[_species].y

	return (
		"%s  %d/%d  %.0f s  vida perdida %.0f  quedas %d"
		% [SPECIES_BY_NAME.find_key(_species), _kills, total, _seconds, _health_lost, _falls]
	)


func _finish() -> void:
	_is_over = true
	_walk(false, false)
	_lower_shield()
	print("LUTA ", _score())
	await get_tree().create_timer(END_HOLD_SECONDS).timeout
	get_tree().quit()
