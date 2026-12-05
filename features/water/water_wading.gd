class_name WaterWading
extends Node
## O jogador no raso: entrar na água dá uma batida (respingo) e andar nela deixa anéis e espirra,
## e a água segura o passo (move_speed_scale do jogador) quanto mais funda. Nadar é outra coisa
## (mecânica de jogo, ficha de game-design): aqui o jogador sempre anda pelo leito.

## Água acima do pé em que a caminhada chega à velocidade mínima.
const FULL_DRAG_DEPTH: float = 0.9
const MIN_SPEED_SCALE: float = 0.62
## Água mais rasa que isto (m) não conta.
const MIN_DEPTH: float = 0.04
## A cada quanto tempo (s) andar na água deixa um anel, e a partir de que velocidade (m/s).
const STEP_SECONDS: float = 0.32
const STEP_MIN_SPEED: float = 1.2
const STEP_STRENGTH: float = 0.4
const STEP_STRENGTH_PER_SPEED: float = 0.04
const ENTRY_BASE: float = 0.7
const ENTRY_PER_FALL_SPEED: float = 0.1

var water: WaterWorld
var player: PlayerController

var _crossing: WaterCrossing = WaterCrossing.new()
var _seconds_until_step: float = 0.0


func _physics_process(delta: float) -> void:
	if water == null or player == null:
		return

	_seconds_until_step -= delta
	player.move_speed_scale = step(
		player.get_instance_id(), player.global_position, player.velocity
	)


## Um passo de quem anda (corpo body_id, pés em feet, velocidade velocity): batida na entrada,
## anéis ao andar. Devolve a fração da velocidade de caminhada que a água deixa.
func step(body_id: int, feet: Vector3, velocity: Vector3) -> float:
	var level: float = water.level_at(feet)
	var depth: float = maxf(level - feet.y, 0.0) if level != WildsRivers.NO_WATER else 0.0
	var speed: float = Vector2(velocity.x, velocity.z).length()
	var surface: Vector3 = Vector3(feet.x, level, feet.z)

	if _crossing.update(body_id, feet.y, level):
		water.splash_at(surface, ENTRY_BASE + maxf(-velocity.y, 0.0) * ENTRY_PER_FALL_SPEED)
	elif depth > MIN_DEPTH and speed > STEP_MIN_SPEED and _seconds_until_step <= 0.0:
		_seconds_until_step = STEP_SECONDS
		water.splash_at(surface, STEP_STRENGTH + speed * STEP_STRENGTH_PER_SPEED)

	return speed_scale_for(depth)


## Quanto da velocidade de caminhada sobra com depth metros de água no pé.
static func speed_scale_for(depth: float) -> float:
	if depth <= MIN_DEPTH:
		return 1.0

	return lerpf(1.0, MIN_SPEED_SCALE, clampf(depth / FULL_DRAG_DEPTH, 0.0, 1.0))
