class_name RainFall
extends Node3D
## O que cai do céu em volta da câmera: a chuva, riscos finos inclinados pelo vento, ou o que
## material desenhar (o granizo, HailFall). São um MultiMesh só, parado na origem, e quem os faz
## cair e os mantém em volta da câmera é o shader (art/shaders/rain.gdshader): cada um desce no
## próprio ritmo e reaparece em cima quando passa do fundo, sem nada por quadro na CPU.

const RAIN_STREAKS: int = 12000
## Caixa em volta da câmera, em metros (largura, altura, largura).
const RAIN_BOX: Vector3 = Vector3(40.0, 22.0, 40.0)
const RAIN_MATERIAL: ShaderMaterial = preload("res://art/materials/rain.tres")
const SEED: int = 7
## O shader leva os riscos para onde a câmera estiver: o conjunto nunca sai de vista.
const EVERYWHERE: AABB = AABB(Vector3.ONE * -2.0e4, Vector3.ONE * 4.0e4)

var _count: int
var _box: Vector3
var _material: ShaderMaterial
var _streaks: MultiMeshInstance3D = MultiMeshInstance3D.new()


func _init(
	count: int = RAIN_STREAKS, box: Vector3 = RAIN_BOX, material: ShaderMaterial = RAIN_MATERIAL
) -> void:
	_count = count
	_box = box
	_material = material


func _ready() -> void:
	_fill(_streaks, _count)
	_streaks.visible = false
	_material.set_shader_parameter(&"box", _box)
	add_child(_streaks)


## Cai com share (0 a 1) dos riscos; 0 esconde tudo.
func fall(share: float) -> void:
	_streaks.visible = share > 0.0
	_streaks.multimesh.visible_instance_count = ceili(_count * clampf(share, 0.0, 1.0))


## Um risco só, desenhado do mesmo jeito, para aquecer (EffectPrewarm).
func sample() -> MultiMeshInstance3D:
	var streak: MultiMeshInstance3D = MultiMeshInstance3D.new()

	_fill(streak, 1)

	return streak


func _fill(streaks: MultiMeshInstance3D, count: int) -> void:
	var quad: QuadMesh = QuadMesh.new()
	var multimesh: MultiMesh = MultiMesh.new()
	var random: RandomNumberGenerator = RandomNumberGenerator.new()

	random.seed = SEED
	quad.size = Vector2.ONE
	quad.material = _material
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = quad
	multimesh.instance_count = count

	for index in count:
		var spot: Vector3 = Vector3(random.randf(), random.randf(), random.randf())

		multimesh.set_instance_transform(index, Transform3D(Basis.IDENTITY, spot * _box))

	streaks.multimesh = multimesh
	streaks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	streaks.custom_aabb = EVERYWHERE
	streaks.top_level = true
