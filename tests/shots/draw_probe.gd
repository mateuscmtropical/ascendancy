class_name DrawProbe
extends Node
## Sonda descartável: em que instante a thread de desenho passa por cada marca do quadro.

var _mutex: Mutex = Mutex.new()
## [marca, instante em que a principal pediu, instante em que a de desenho passou]
var _marks: Array = []
var _second: int = 0
var _is_first_tick: bool = true


func _ready() -> void:
	process_priority = -100000
	process_physics_priority = -100000
	var late: Late = Late.new()
	late.probe = self
	late.process_priority = 100000
	add_child(late)
	RenderingServer.frame_pre_draw.connect(mark.bind("pre_draw"))
	RenderingServer.frame_post_draw.connect(mark.bind("post_draw"))


func _physics_process(_delta: float) -> void:
	if _is_first_tick:
		mark("fisica")
	_is_first_tick = false


func _process(_delta: float) -> void:
	mark("process")
	_is_first_tick = true
	if Time.get_ticks_msec() / 1000 != _second:
		_second = Time.get_ticks_msec() / 1000
		_print_second()


func mark(title: String) -> void:
	RenderingServer.call_on_render_thread(_pass_by.bind(title, Time.get_ticks_usec()))


func _pass_by(title: String, asked: int) -> void:
	_mutex.lock()
	_marks.append([title, asked, Time.get_ticks_usec()])
	_mutex.unlock()


func _print_second() -> void:
	var spent: Dictionary = {}
	var waited: Dictionary = {}
	var frames: int = 0
	_mutex.lock()
	var marks: Array = _marks
	_marks = [marks[-1]] if not marks.is_empty() else []
	_mutex.unlock()
	for index in range(1, marks.size()):
		var leg: String = "%s>%s" % [marks[index - 1][0], marks[index][0]]
		# Só conta de quando a marca de agora já tinha sido pedida: antes disso a thread podia estar à toa.
		spent[leg] = spent.get(leg, 0) + marks[index][2] - marks[index - 1][2]
		waited[marks[index][0]] = waited.get(marks[index][0], 0) + marks[index][2] - marks[index][1]
		frames += int(marks[index][0] == "process")
	for key in spent:
		spent[key] = snappedf(spent[key] / 1000.0 / maxi(frames, 1), 0.1)
	for key in waited:
		waited[key] = snappedf(waited[key] / 1000.0 / maxi(frames, 1), 0.1)
	print("BENCH DESENHO %d quadros %d trecho_ms %s atraso_ms %s" % [_second, frames, spent, waited])


class Late:
	extends Node
	var probe: DrawProbe

	func _process(_delta: float) -> void:
		probe.mark("fim_process")
