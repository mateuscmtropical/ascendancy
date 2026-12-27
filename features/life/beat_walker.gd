class_name BeatWalker
extends WalkingNpc
## Morador ou soldado dos lugares do mundo aberto (posto, vila), onde não há navmesh: parado no
## lugar dele ou andando em linha reta de ponto em ponto, por um caminho que a planta do lugar
## deixa livre, com a altura do chão do mundo. Cede a passagem a quem está na frente dele.

const ARRIVED: float = 0.3
const WALKER_SCENE: String = "res://features/hub/walking_npc.tscn"
const WALKER_PACKED: PackedScene = preload(WALKER_SCENE)
## Alguém a até tantos metros na frente: para e espera um pouco. Números do Claude.
const GIVE_WAY_DISTANCE: float = 1.3
const GIVE_WAY_SECONDS: float = 1.0
const STARING: StringName = &"ual1/Idle"

## Os pontos do caminho, em laço (vazio = parado no lugar).
var beat: PackedVector2Array = PackedVector2Array()
## Os pontos do caminho em que ele descansa (vazio = em todos).
var stops: PackedInt32Array = PackedInt32Array()
## Altura do chão em (x, z).
var ground: Callable = Callable()
## A quem cede a passagem (o jogador).
var gives_way_to: Node3D

var _corner: int = 0
var _rest_left: float = 0.0
## O que o fez parar e olhar (look_up_at): quanto falta para notar, quanto falta olhando, para
## onde, e o giro a que volta.
var _notices_in: float = 0.0
var _awed_left: float = 0.0
var _awe: Vector3 = Vector3.ZERO
var _own_turn: float = 0.0


## Um corpo da cena do morador com este roteiro (BeatWalker ou um filho dele).
static func new_walker(script: GDScript) -> BeatWalker:
	var walker: Node = WALKER_PACKED.instantiate()

	walker.set_script(script)

	return walker as BeatWalker


func _ready() -> void:
	activity = Activity.STAND
	super()
	set_physics_process(not beat.is_empty())
	_footsteps.set_physics_process(not beat.is_empty())

	if not beat.is_empty():
		_set_off()


func _physics_process(delta: float) -> void:
	var to_corner: Vector2

	if _awed_left > 0.0:
		_stare(delta)

		return

	if _rest_left > 0.0:
		_rest(delta)

		return

	to_corner = beat[_corner] - Vector2(global_position.x, global_position.z)

	if to_corner.length() < ARRIVED:
		_arrive()

		return

	if _is_blocked(to_corner.normalized()):
		_stand_for(GIVE_WAY_SECONDS)

		return

	velocity = Vector3(to_corner.x, 0.0, to_corner.y).normalized() * walk_speed
	rotation.y = lerp_angle(rotation.y, atan2(velocity.x, velocity.z), TURN_SPEED * delta)
	_step_to(global_position + velocity * delta)


## Larga o que está fazendo e olha para where por seconds, depois de late; então volta ao que era.
func look_up_at(where: Vector3, seconds: float, late: float = 0.0) -> void:
	if _awed_left <= 0.0:
		_own_turn = rotation.y

	_awe = where
	_notices_in = late
	_awed_left = seconds + late
	set_physics_process(true)


func is_staring() -> bool:
	return _awed_left > 0.0 and _notices_in <= 0.0


func model() -> CharacterModel:
	return _model


func _stare(delta: float) -> void:
	var was_waiting: bool = _notices_in > 0.0
	var way: Vector3 = _awe - global_position

	_notices_in -= delta
	_awed_left -= delta

	if _notices_in > 0.0:
		return

	if was_waiting or _model.current_animation() != STARING:
		velocity = Vector3.ZERO
		_model.play_animation(STARING)

	rotation.y = lerp_angle(rotation.y, atan2(way.x, way.z), TURN_SPEED * 0.5 * delta)

	if _awed_left > 0.0:
		return

	if beat.is_empty():
		rotation.y = _own_turn
		_model.play_animation(idle_animation)
		set_physics_process(false)
	else:
		_rest_left = 0.0
		_set_off()


func _is_blocked(way: Vector2) -> bool:
	var to_other: Vector3

	if gives_way_to == null:
		return false

	to_other = gives_way_to.global_position - global_position

	return to_other.length() < GIVE_WAY_DISTANCE and Vector2(to_other.x, to_other.z).dot(way) > 0.0


func _step_to(spot: Vector3) -> void:
	var height: float = ground.call(spot.x, spot.z)

	# O pedaço de chão debaixo dele ainda não carregou: segue na altura em que vinha.
	spot.y = spot.y if is_nan(height) else height
	global_position = spot


func _set_off() -> void:
	_model.play_animation(walk_animation)
	_pace_walk()


func _arrive() -> void:
	var is_stop: bool = stops.is_empty() or stops.has(_corner)

	_corner = next_route_index(_corner, beat.size())

	if is_stop:
		_stand_for(pause_seconds * _rng.randf_range(1.0 - PAUSE_SPREAD, 1.0 + PAUSE_SPREAD))


func _stand_for(seconds: float) -> void:
	_rest_left = seconds
	velocity = Vector3.ZERO
	_model.play_animation(idle_animation)


func _rest(delta: float) -> void:
	_rest_left -= delta

	if _rest_left <= 0.0:
		_set_off()
