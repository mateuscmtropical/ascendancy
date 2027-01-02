class_name CarvedStone
extends Node3D
## Uma pedra com palavras: chega-se perto, lê-se, e o que está escrito fica no ar um tempo. Serve às
## pedras da rima nas paradas e às peanhas dos cavaleiros. Números do Claude.

signal read

const READ_IT: String = "Read the stone"
const REACH: float = 2.3
const SHOWN_SECONDS: float = 9.0
const COLOR: Color = Color(0.93, 0.89, 0.78)
const PIXEL: float = 0.0042

var give: DungeonSwitch
var words: Label3D = Label3D.new()

var _left: float = 0.0


## what: o que está escrito; height: onde as palavras aparecem.
func _init(what: String, height: float, prompt: String = READ_IT, reach: float = REACH) -> void:
	name = "CarvedStone"
	give = DungeonSwitch.make(prompt, reach, 1.1)
	give.used.connect(show_words)
	add_child(give)
	words.text = what
	words.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	words.font_size = 46
	words.outline_size = 12
	words.pixel_size = PIXEL
	words.modulate = COLOR
	words.no_depth_test = true
	words.position.y = height
	words.visible = false
	add_child(words)
	set_process(false)


func _process(delta: float) -> void:
	_left -= delta

	if _left <= 0.0:
		words.visible = false
		give.reset()
		set_process(false)


func show_words() -> void:
	words.visible = true
	_left = SHOWN_SECONDS
	set_process(true)
	read.emit()
