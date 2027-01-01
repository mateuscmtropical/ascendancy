class_name BodyOfLight
extends Node3D
## O corpo do herói feito de luz, para a magia que o leva (LightPassage): ela se fecha sobre ele a
## partir de um ponto, ele vira fios, e na volta os fios se juntam e a luz se apaga dele. O corpo de
## verdade fica escondido enquanto é só fios (o esqueleto, com o que pende dele: a visibilidade do
## modelo é do PlayerController, pela câmera), e tudo que se pôs por cima dele sai no fim.

const SKIN: Shader = preload("res://art/shaders/light_skin.gdshader")
const NOISE: Texture2D = preload("res://art/vfx/knight_power_noise.tres")
## Até onde a luz precisa chegar (m) para ter coberto o corpo inteiro, e a cabeça, de onde ela sai.
const WHOLE: float = 2.5
const HEAD: Vector3 = Vector3(0.0, 1.75, 0.0)

var _model: CharacterModel
var _skin: ShaderMaterial = ShaderMaterial.new()
var _threads: LightThreads = LightThreads.new()
var _worn: Array[GeometryInstance3D] = []


func _init() -> void:
	_skin.shader = SKIN
	_skin.set_shader_parameter(&"noise_texture", NOISE)
	add_child(_threads)


## O corpo que a magia pega, com o que ele leva nas mãos e nas costas.
func wear(model: CharacterModel) -> void:
	give_back()
	_model = model
	cover(0.0, model.global_position)

	for part: GeometryInstance3D in model.find_children("*", "GeometryInstance3D", true, false):
		if part is MeshInstance3D and part.material_overlay == null:
			part.material_overlay = _skin
			_worn.append(part)


## share: de 0 (ele mesmo) a 1 (todo luz), a partir de from, no mundo.
func cover(share: float, from: Vector3) -> void:
	_skin.set_shader_parameter(&"heart", from)
	_skin.set_shader_parameter(&"reached", lerpf(-0.4, WHOLE, share))


## O corpo, como está agora, passa a ser só fios.
func come_apart() -> void:
	_threads.take(_model.skeleton(), Vector3.ZERO)
	_model.skeleton().hide()


func draw_threads(share: float, mouth: Vector3) -> void:
	_threads.draw(share, mouth)


## Os fios se juntaram: o corpo está ali outra vez, ainda todo luz.
func come_together() -> void:
	_threads.hide()
	_model.skeleton().show()


func head() -> Vector3:
	return _model.global_position + HEAD


func give_back() -> void:
	for part in _worn:
		if is_instance_valid(part) and part.material_overlay == _skin:
			part.material_overlay = null

	_worn.clear()
	_threads.hide()

	if is_instance_valid(_model):
		_model.skeleton().show()
