class_name PlaceTalk
extends Node3D
## O que alguém, ou uma coisa, tem a dizer a quem chega perto e pede: uma frase por vez, escrita por
## cima, na ordem, sem acabar. Sem voz gravada. Tempos e distâncias: números do Claude.

signal told

const SECONDS: float = 7.0

var give: DungeonSwitch
var words: Label3D = Label3D.new()
var lines: Array

var _next: int = 0
var _left: float = 0.0


## prompt: o que o herói faz; high: a altura das palavras.
func _init(prompt: String, says: Array, reach: float, high: float) -> void:
	name = "Talk"
	lines = says
	give = DungeonSwitch.make(prompt, reach, high)
	give.used.connect(tell)
	add_child(give)
	words.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	words.font_size = 46
	words.outline_size = 12
	words.pixel_size = CarvedStone.PIXEL
	words.modulate = CarvedStone.COLOR
	words.position.y = high
	words.visible = false
	add_child(words)
	set_process(false)


func _process(delta: float) -> void:
	_left -= delta

	if _left <= 0.0:
		hush()


func tell() -> void:
	words.text = lines[_next % lines.size()]
	words.visible = true
	_next += 1
	_left = SECONDS
	set_process(true)
	told.emit()


func hush() -> void:
	words.visible = false
	give.reset()
	set_process(false)
