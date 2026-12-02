class_name RainFall
extends Node3D
## Chuva em volta da câmera: riscos finos inclinados pelo vento. São um MultiMesh só, parado na
## origem, e quem os faz cair e os mantém em volta da câmera é o shader (art/shaders/rain.gdshader):
## cada um desce no próprio ritmo e reaparece em cima quando passa do fundo, sem nada por quadro na
## CPU.

const STREAKS: int = 12000
## Caixa em volta da câmera, em metros (largura, altura, largura).
const BOX: Vector3 = Vector3(40.0, 22.0, 40.0)
const MATERIAL: ShaderMaterial = preload("res://art/materials/rain.tres")
const SEED: int = 7
## O shader leva os riscos para onde a câmera estiver: o conjunto nunca sai de vista.
const EVERYWHERE: AABB = AABB(Vector3.ONE * -2.0e4, Vector3.ONE * 4.0e4)

var _streaks: MultiMeshInstance3D = MultiMeshInstance3D.new()


func _ready() -> void:
	var quad: QuadMesh = QuadMesh.new()
	var multimesh: MultiMesh = MultiMesh.new()
	var random: RandomNumberGenerator = RandomNumberGenerator.new()

	random.seed = SEED
	quad.size = Vector2.ONE
	quad.material = MATERIAL
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = quad
	multimesh.instance_count = STREAKS

	for index in STREAKS:
		var spot: Vector3 = Vector3(random.randf(), random.randf(), random.randf())

		multimesh.set_instance_transform(index, Transform3D(Basis.IDENTITY, spot * BOX))

	_streaks.multimesh = multimesh
	_streaks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_streaks.custom_aabb = EVERYWHERE
	_streaks.top_level = true
	_streaks.visible = false
	MATERIAL.set_shader_parameter(&"box", BOX)
	add_child(_streaks)


## Chove com share (0 a 1) dos riscos; 0 esconde tudo.
func fall(share: float) -> void:
	_streaks.visible = share > 0.0
	_streaks.multimesh.visible_instance_count = ceili(STREAKS * clampf(share, 0.0, 1.0))
