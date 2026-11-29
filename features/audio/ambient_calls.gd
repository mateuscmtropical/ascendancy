class_name AmbientCalls
extends Node
## Cantos soltos em volta de quem ouve (pássaro de dia, coruja de noite): cada canto toca num ponto
## sorteado num anel em volta dele. A espera entre dois cantos anda mais depressa quanto maior a
## chance passada a advance (0 = nunca canta, 1 = no ritmo de gap_seconds).

@export var calls: Array[AudioStream] = []
## Espera entre dois cantos (s), raio do anel (m) e altura acima de quem ouve (m).
@export var gap_seconds: Vector2 = Vector2(3.0, 10.0)
@export var reach: Vector2 = Vector2(12.0, 40.0)
@export var height: float = 6.0
@export var volume_db: float = 0.0
@export var unit_size: float = 10.0
## O tom de cada canto varia em 1 ± pitch_spread.
@export var pitch_spread: float = 0.08

var listener: Node3D

var _wait: float = 0.0
var _player: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
var _random: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_player.bus = &"Ambient"
	_player.unit_size = unit_size
	_player.volume_db = volume_db
	_player.max_polyphony = 3
	add_child(_player)
	_random.randomize()
	_wait = _random.randf_range(gap_seconds.x, gap_seconds.y)


## Ponto no anel em volta de center: angle em radianos, distance no chão, height acima.
static func spot_around(center: Vector3, angle: float, distance: float, lift: float) -> Vector3:
	return center + Vector3(cos(angle) * distance, lift, sin(angle) * distance)


## Anda a espera; quando ela acaba, toca um canto e devolve true.
func advance(delta: float, chance: float) -> bool:
	var angle: float
	var distance: float

	_wait -= delta * chance

	if _wait > 0.0 or calls.is_empty() or listener == null:
		return false

	angle = _random.randf() * TAU
	distance = _random.randf_range(reach.x, reach.y)
	_wait = _random.randf_range(gap_seconds.x, gap_seconds.y)
	_player.global_position = spot_around(listener.global_position, angle, distance, height)
	_player.stream = calls[_random.randi() % calls.size()]
	_player.pitch_scale = _random.randf_range(1.0 - pitch_spread, 1.0 + pitch_spread)
	_player.play()

	return true
