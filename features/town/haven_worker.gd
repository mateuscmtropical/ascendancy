class_name HavenWorker
extends BeatWalker
## Quem trabalha num quintal de Glasshaven: repete os gestos do ofício (clipes que acabam), com um
## respiro de pé entre um e outro. Tempos: números do Claude.

const BREATHER_SECONDS: Vector2 = Vector2(0.8, 2.6)
## Quantas vezes seguidas faz o mesmo gesto antes de respirar.
const MOST_REPEATS: int = 3

var tasks: Array[StringName] = []

var _repeats_left: int = 0
var _task: StringName = &""


func _ready() -> void:
	if manner == &"market":
		manner = &"worker"
	super()
	_rest_left = _rng.randf_range(0.0, BREATHER_SECONDS.y)
	set_physics_process(not tasks.is_empty())


func _physics_process(delta: float) -> void:
	_rest_left -= delta

	if _rest_left <= 0.0:
		_next_move()


func is_working() -> bool:
	return _task != &""


func _next_move() -> void:
	if is_working() and _repeats_left <= 0:
		_task = &""
		_rest_left = _rng.randf_range(BREATHER_SECONDS.x, BREATHER_SECONDS.y)
		_model.play_animation(idle_animation)

		return

	if not is_working():
		_task = tasks[_rng.randi() % tasks.size()]
		_repeats_left = _rng.randi_range(1, MOST_REPEATS)

	_repeats_left -= 1
	_rest_left = _model.animation_length(_task)
	_model.settle_into(_task, 0.2, 0.0)
