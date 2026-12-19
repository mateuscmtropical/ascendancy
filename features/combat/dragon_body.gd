class_name DragonBody
extends Node3D
## O corpo do dragão da magia, montado com as peças de dragon.glb (tools_src/build_dragon.py): a
## cabeça e os bigodes, o mesmo trecho de tronco repetido até dar o comprimento, o rabo e dois pares
## de pernas. As peças são retas, focinho em z = 0 e corpo para -Z; quem dobra é
## dragon_path.gdshaderinc, e cada uma diz onde começa no corpo (piece_start).

const MODEL: PackedScene = preload("res://art/vfx/dragon/dragon.glb")
const SHADER: Shader = preload("res://art/shaders/dragon_body.gdshader")
const AURA_SHADER: Shader = preload("res://art/shaders/dragon_aura.gdshader")
const HALO_SHADER: Shader = preload("res://art/shaders/dragon_halo.gdshader")
const SOLID_SHADER: Shader = preload("res://art/shaders/dragon_solid.gdshader")
## As linhas de luz de cada pintura do modelo, pelo nome do material dela.
const HEAD_MATERIAL: String = "M_DragonHead"
const HEAD_LIGHT: Texture2D = preload("res://art/vfx/dragon/dragon_light_head.png")
const BODY_LIGHT: Texture2D = preload("res://art/vfx/dragon/dragon_light_body.png")
const RADIUS: float = 2.8
## A cabeça é dura: vai inteira pelo ponto do caminho que está isto atrás do focinho.
const HEAD_METRES: float = 11.0
const TRUNK_METRES: float = 12.0
const TAIL_METRES: float = 24.0
## Onde as pernas nascem: as da frente contadas do focinho, as de trás da ponta do rabo.
const FRONT_LEGS_AT: float = 22.0
const BACK_LEGS_BEFORE_END: float = 40.0
## A dobradiça da mandíbula (altura e z) e quanto ela desce escancarada, medidas no modelo.
const JAW_HINGE: Vector2 = Vector2(-0.415, -8.12)
const JAW_ANGLE: float = 0.75
## Folga em volta do caminho para a câmera nunca esconder o corpo dobrado no vértice.
const BOX_MARGIN: float = 16.0

## O comprimento do dragão, do focinho à ponta do rabo: os troncos se repetem até dar (build
## arredonda para cima, em passos de TRUNK_METRES). Tem de passar do caminho (DragonPath.length),
## para o rabo ainda sair do círculo quando a cara bate.
var body_metres: float = 165.0

## De carne, escama e ouro (o bicho guardado para ser lendário) em vez de energia (a magia). Antes
## de build.
var is_solid: bool = false

## Um material por pintura do modelo (cabeça e corpo).
var _skins: Dictionary[Material, ShaderMaterial] = {}
## O dos rastros e o do clarão em volta: vêm depois do corpo, que tampa a parte de trás deles.
var _aura: ShaderMaterial = _glow_of(AURA_SHADER)
var _halo: ShaderMaterial = _glow_of(HALO_SHADER)


## Quantas vezes o corpo é mais comprido que grosso.
func slenderness() -> float:
	return body_metres / (RADIUS * 2.0)


## Monta as peças para correrem por path.
func build(path: DragonPath) -> void:
	var model: Node = MODEL.instantiate()
	var box: AABB = path.bounds().grow(BOX_MARGIN)
	var trunk_count: int = ceili((body_metres - HEAD_METRES - TAIL_METRES) / TRUNK_METRES)

	body_metres = HEAD_METRES + TRUNK_METRES * trunk_count + TAIL_METRES
	_add_piece(model, ^"Head", 0.0, box)
	_add_piece(model, ^"Whiskers", 0.0, box).set_instance_shader_parameter(&"sway", 1.0)
	_add_piece(model, ^"Spikes", 0.0, box)

	for index in trunk_count:
		_light_up(_add_piece(model, ^"Trunk", HEAD_METRES + TRUNK_METRES * index, box))

		if not is_solid:
			_add_aura(model, HEAD_METRES + TRUNK_METRES * index, box)

	_light_up(_add_piece(model, ^"Tail", body_metres - TAIL_METRES, box))
	_add_piece(model, ^"LegsFront", FRONT_LEGS_AT, box)
	_add_piece(model, ^"LegsBack", body_metres - BACK_LEGS_BEFORE_END, box)
	model.free()

	paint(&"path_texture", path.texture)
	paint(&"path_step", path.step)
	paint(&"path_length", path.length)
	paint(&"jaw_hinge", JAW_HINGE)
	paint(&"jaw_angle", JAW_ANGLE)


## Muda um valor do shader no corpo inteiro.
func paint(parameter: StringName, value: Variant) -> void:
	for skin: ShaderMaterial in _skins.values() + [_aura, _halo]:
		skin.set_shader_parameter(parameter, value)


func _add_piece(model: Node, part: NodePath, start: float, box: AABB) -> MeshInstance3D:
	var piece: MeshInstance3D = MeshInstance3D.new()

	piece.mesh = (model.get_node(part) as MeshInstance3D).mesh
	piece.material_override = _skin_of(piece.mesh.surface_get_material(0))
	piece.custom_aabb = box
	# O círculo e a sombra pintados no chão não pintam o dragão.
	piece.layers = CharacterModel.BODY_LAYER

	if not is_solid:
		piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	add_child(piece)
	piece.name = String(part) + str(get_child_count())
	piece.set_instance_shader_parameter(&"piece_start", start)

	return piece


## O clarão em volta: só no tronco e no rabo, que na cabeça e nas pernas as cascas se somavam e
## lavavam o desenho.
func _light_up(piece: MeshInstance3D) -> void:
	piece.material_overlay = null if is_solid else _halo


func _add_aura(model: Node, start: float, box: AABB) -> void:
	_add_piece(model, ^"Aura", start, box).material_override = _aura


static func _glow_of(shader: Shader) -> ShaderMaterial:
	var glow: ShaderMaterial = ShaderMaterial.new()

	glow.shader = shader
	glow.render_priority = 1

	return glow


func _skin_of(original: BaseMaterial3D) -> ShaderMaterial:
	if not _skins.has(original):
		var skin: ShaderMaterial = ShaderMaterial.new()

		skin.shader = SOLID_SHADER if is_solid else SHADER
		skin.set_shader_parameter(&"skin_texture", original.albedo_texture)
		skin.set_shader_parameter(&"skin_normal", original.normal_texture)
		skin.set_shader_parameter(
			&"light_texture", HEAD_LIGHT if original.resource_name == HEAD_MATERIAL else BODY_LIGHT
		)
		_skins[original] = skin

	return _skins[original]
