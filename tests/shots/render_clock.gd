class_name RenderClock
extends RefCounted
## Tempo de placa e de CPU do desenho (ms) de um viewport, para medir sem mexer no que se mede.
## Com o desenho em thread própria (project.godot, thread_model 2), ler isto da thread principal
## espera o quadro inteiro acabar: de 6 a 8 ms por leitura. Aqui quem lê é a thread de desenho, e o
## número é o do último quadro que ela acabou.

var gpu_ms: float = 0.0
var cpu_ms: float = 0.0

var _viewport: RID


func _init(viewport: RID) -> void:
	_viewport = viewport
	RenderingServer.viewport_set_measure_render_time(viewport, true)


## Pede a leitura (uma vez por quadro); gpu_ms e cpu_ms mudam quando a thread de desenho passar.
func tick() -> void:
	RenderingServer.call_on_render_thread(_read)


func _read() -> void:
	gpu_ms = RenderingServer.viewport_get_measured_render_time_gpu(_viewport)
	cpu_ms = RenderingServer.viewport_get_measured_render_time_cpu(_viewport)
