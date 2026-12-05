class_name SimPlayerBot
extends RefCounted
## O jogador da simulação: corre em linha reta entre pontos (sorteados pela semente) para o mundo
## carregar em volta e os bichos entrarem no alcance da câmera; de vez em quando vai até a toca do
## Boitatá, rodeia, bate de longe e foge, para exercitar a luta. Move o nó por posição (sem entrada
## de teclado nem mouse). O corpo do jogador fica sem física própria (o runner a desliga), senão
## colisão da praça o empurra de volta a cada passo.

enum Mode { TRAVEL, SKIRMISH }

const RUN_SPEED: float = 7.0
const ARRIVE_DISTANCE: float = 4.0
const SKIRMISH_SECONDS: float = 30.0
const SKIRMISH_RADIUS: float = 16.0
const HIT_GAP_SECONDS: float = 7.0
const HIT_ENERGY: float = 500.0
## Depois da briga foge para este tanto além da toca (passa do FORGET_DISTANCE do Boitatá).
const FLEE_DISTANCE: float = 110.0
## Chance de o próximo destino ser a toca ou um ponto de interesse em vez de um ponto qualquer.
const INTEREST_SHARE: float = 0.4

var player: Node3D
## (x, z) -> altura do chão; NAN onde não carregou.
var ground: Callable
## Devolve o Boitatá ativo (ou null).
var boitata_provider: Callable
var interest_points: Array[Vector3] = []
var roam_radius: float = 200.0
var traveled: float = 0.0
## Quantas brigas com o Boitatá o robô começou e quantos destinos alcançou (para o relatório).
var skirmishes: int = 0
var goals_reached: int = 0

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _mode: Mode = Mode.TRAVEL
var _goal: Vector3 = Vector3.ZERO
var _goal_is_interest: bool = false
var _mode_seconds: float = 0.0
var _seconds_to_hit: float = 0.0
var _orbit_angle: float = 0.0
var _steps: Dictionary[Mode, Callable] = {
	Mode.TRAVEL: _step_travel,
	Mode.SKIRMISH: _step_skirmish,
}


func _init(bot_seed: int) -> void:
	_rng.seed = bot_seed


func start(origin: Vector3) -> void:
	_goal = origin
	_pick_goal()


func step(delta: float) -> void:
	var mode_step: Callable = _steps[_mode]

	mode_step.call(delta)


## Uma linha para o log: onde o robô está, para onde vai e o que já fez.
func describe() -> String:
	var here: Vector3 = player.global_position

	return (
		"bot=(%d, %d) goal=(%d, %d) mode=%s goals=%d skirmishes=%d"
		% [here.x, here.z, _goal.x, _goal.z, Mode.keys()[_mode], goals_reached, skirmishes]
	)


func is_skirmishing() -> bool:
	return _mode == Mode.SKIRMISH


func _step_travel(delta: float) -> void:
	var boitata: Boitata = _current_boitata()

	_move_toward(_goal, delta)

	if _flat_distance(player.global_position, _goal) > ARRIVE_DISTANCE:
		return

	goals_reached += 1

	if _goal_is_interest and boitata != null:
		_mode = Mode.SKIRMISH
		skirmishes += 1
		_mode_seconds = 0.0
		_seconds_to_hit = HIT_GAP_SECONDS

		return

	_pick_goal()


func _step_skirmish(delta: float) -> void:
	var boitata: Boitata = _current_boitata()
	var chest: Vector3
	var orbit_point: Vector3

	_mode_seconds += delta
	_seconds_to_hit -= delta

	if boitata == null or _mode_seconds > SKIRMISH_SECONDS:
		_flee_from(boitata)

		return

	chest = boitata.chest_point()
	_orbit_angle += delta * RUN_SPEED / SKIRMISH_RADIUS
	orbit_point = chest + Vector3(cos(_orbit_angle), 0.0, sin(_orbit_angle)) * SKIRMISH_RADIUS
	_move_toward(orbit_point, delta)

	if _seconds_to_hit > 0.0:
		return

	_seconds_to_hit = HIT_GAP_SECONDS
	boitata.brain.take_hit(HIT_ENERGY, player.global_position)


func _flee_from(boitata: Boitata) -> void:
	var away: Vector3 = Vector3.FORWARD

	if boitata != null:
		away = (player.global_position - boitata.chest_point()) * Vector3(1.0, 0.0, 1.0)

	_goal = player.global_position + away.normalized() * FLEE_DISTANCE
	_goal_is_interest = false
	_mode = Mode.TRAVEL


func _pick_goal() -> void:
	var angle: float = _rng.randf() * TAU
	var radius: float = sqrt(_rng.randf()) * roam_radius
	var picks_interest: bool = not interest_points.is_empty() and _rng.randf() < INTEREST_SHARE

	_goal_is_interest = picks_interest

	if picks_interest:
		_goal = interest_points[_rng.randi() % interest_points.size()]

		return

	_goal = Vector3(cos(angle) * radius, 0.0, sin(angle) * radius)


func _move_toward(goal: Vector3, delta: float) -> void:
	var here: Vector3 = player.global_position
	var flat: Vector3 = Vector3(goal.x - here.x, 0.0, goal.z - here.z)
	var step_length: float = minf(RUN_SPEED * delta, flat.length())
	var next: Vector3 = here + flat.normalized() * step_length
	var height: float = ground.call(next.x, next.z) if ground.is_valid() else NAN

	traveled += step_length
	next.y = here.y if is_nan(height) else height + 0.1
	player.global_position = next


func _current_boitata() -> Boitata:
	if not boitata_provider.is_valid():
		return null

	return boitata_provider.call() as Boitata


static func _flat_distance(from: Vector3, to: Vector3) -> float:
	return Vector2(from.x - to.x, from.z - to.z).length()
