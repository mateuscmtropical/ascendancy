class_name LightThreads
extends DashEcho
## O corpo do herói, na pose de um instante, desfeito em fios de luz que vão para um lugar
## (light_threads.gdshader): a mesma cópia do corpo do dash, com outra tinta. Quem diz quanto dele
## já foi é o BodyOfLight.

const THREADS: Shader = preload("res://art/shaders/light_threads.gdshader")
## Os fios saem do corpo até a porta, ou descem do alto: a cópia não some por estar fora da vista.
const REACH: float = 9.0

static var _ink: ShaderMaterial


static func ink() -> ShaderMaterial:
	if _ink == null:
		_ink = ShaderMaterial.new()
		_ink.shader = THREADS

	return _ink


## share: 0 é o corpo inteiro, 1 é nada dele ali. mouth: para onde vão os fios, no mundo.
func draw(share: float, mouth: Vector3) -> void:
	visible = share < 1.0

	for part in _parts:
		part.set_instance_shader_parameter(&"age", share)
		part.set_instance_shader_parameter(&"way", mouth)


func _part_like(node: MeshInstance3D) -> MeshInstance3D:
	var part: MeshInstance3D = super(node)

	part.material_override = ink()
	part.extra_cull_margin = REACH

	return part
