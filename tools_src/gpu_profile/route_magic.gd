extends "res://tests/shots/standard_bench.gd"
## Só a família escolhida é carregada; a janela permanece na tela virtual da sonda.
const GPU_RECORDER = preload("res://tools_src/gpu_profile/route_recorder.gd")


func _ready() -> void:
	_read_arguments()
	_run()


func _record(step: String, seconds: float, turn: Callable = Callable()) -> void:
	if _arguments.has("--visual-dir"):
		await GPU_RECORDER.capture(self, step, seconds, turn)
	else:
		await GPU_RECORDER.sample(self, _player, step, seconds, turn)
