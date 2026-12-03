class_name CleaveFrame
extends ImpactFrame
## Quadro de impacto do corte desenhado: quando a lâmina de um risco forte sai, o mundo para em dois
## tons com a linha riscada atravessando a tela (art/shaders/cleave_frame.gdshader), no mesmo ritmo
## do quadro da explosão. Toque rápido, sem risco, não ganha quadro (CleaveSpell.is_decisive).

const CLEAVE_SHADER: Shader = preload("res://art/shaders/cleave_frame.gdshader")

@export var cleave_spell: CleaveSpell


func _ready() -> void:
	super()
	cleave_spell.slashed.connect(_on_slashed)


func _frame_shader() -> Shader:
	return CLEAVE_SHADER


## Este lê a tela pronta: aquecido na carga da fase, o jogo parado ficou 0,2 ms de placa mais lento.
func _prewarm() -> void:
	pass


func _on_slashed(blade: Impact) -> void:
	if not cleave_spell.is_decisive(blade.energy):
		return

	_material.set_shader_parameter(&"blade_angle", -blade.roll)
	start(blade.origin)


## A linha passa onde o jogador riscou, não onde a lâmina sai do corpo.
func _impact_center() -> Vector2:
	var screen: Vector2 = get_viewport().get_visible_rect().size
	var middle: Vector2 = cleave_spell.stroke.middle()

	return Vector2(0.5 + middle.x * screen.y / screen.x, 0.5 + middle.y)
