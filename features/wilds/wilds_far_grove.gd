class_name WildsFarGrove
extends Node3D
## As plantas altas de um pedaço do mundo gerado, visto de longe: um desenho por malha para o pedaço
## inteiro, no lugar de um por célula (WildsFarGroves). As mesmas malhas, os mesmos materiais e as
## mesmas plantas, com os mesmos números: fica no canto do pedaço, como o conteúdo dele, e copia as
## transformações sem tocar nelas. O sorteio de cor e o vento de cada árvore saem da posição dela no
## mundo (foliage_canopy.gdshaderinc), e um bit a menos nessa conta já troca a cor da árvore.
## Enquanto junta (gather), o pedaço esconde os grupos dele; em release eles voltam.

const FLOATS: int = WildsChunk.TRANSFORM_FLOATS
## O motor escolhe o nível de detalhe do desenho inteiro pela distância da câmera até um canto da
## caixa dele. O canto da caixa do pedaço fica até uns 55 m além do canto da célula que ele junta
## (32 m em cada eixo do chão, mais o desnível), e o pedaço de longe começa a uns 124 m da câmera:
## com este tanto a mais de viés, nenhuma árvore fica com menos detalhe do que tinha na célula.
const DETAIL_MARGIN: float = (124.0 + 55.0) / 124.0

var _draw_by_mesh: Dictionary[Mesh, MultiMeshInstance3D] = {}
var _buffer_by_mesh: Dictionary[Mesh, PackedFloat32Array] = {}
var _groups: Array[MultiMeshInstance3D] = []


## Está desenhando as plantas do pedaço agora?
func is_holding() -> bool:
	return not _groups.is_empty()


## Quantos desenhos faz agora.
func draw_count() -> int:
	return _buffer_by_mesh.size() if is_holding() else 0


func meshes() -> Array[Mesh]:
	return _buffer_by_mesh.keys()


## Plantas da malha mesh como são desenhadas aqui (coordenadas do pedaço).
func plants_of(mesh: Mesh) -> PackedFloat32Array:
	return _buffer_by_mesh.get(mesh, PackedFloat32Array())


## Passa a desenhar as plantas de longe de content (far_draws), se com isso há menos desenhos.
func gather(content: WildsChunkContent) -> void:
	var draws: Dictionary[MultiMeshInstance3D, PackedFloat32Array] = content.far_draws()
	var models: Dictionary[Mesh, MultiMeshInstance3D] = {}

	release()
	_buffer_by_mesh.clear()

	for group in draws:
		var mesh: Mesh = group.multimesh.mesh
		var buffer: PackedFloat32Array = _buffer_by_mesh.get_or_add(mesh, PackedFloat32Array())

		buffer.append_array(draws[group])
		_buffer_by_mesh[mesh] = buffer
		models[mesh] = group

	# Cada malha num grupo só: juntar não poupa nenhum desenho.
	if _buffer_by_mesh.size() == draws.size():
		_buffer_by_mesh.clear()

		return

	for mesh: Mesh in _draw_by_mesh:
		_draw_by_mesh[mesh].visible = _buffer_by_mesh.has(mesh)

	for mesh in _buffer_by_mesh:
		_draw(mesh, models[mesh], content)

	_groups.assign(draws.keys())
	_show_groups(false)
	visible = true


## Devolve ao pedaço os desenhos dele.
func release() -> void:
	_show_groups(true)
	_groups.clear()
	visible = false


func _show_groups(is_shown: bool) -> void:
	for group in _groups:
		group.visible = is_shown


## O desenho da malha com o buffer dela; model é um grupo do pedaço com a mesma malha, de quem vêm
## a espécie (alcance) e o detalhe.
func _draw(mesh: Mesh, model: MultiMeshInstance3D, content: WildsChunkContent) -> void:
	var kind: WildsFlora.Kind = WildsFlora.kind_of(content.key_of(model))
	var draw: MultiMeshInstance3D = _draw_by_mesh.get(mesh)
	var buffer: PackedFloat32Array = _buffer_by_mesh[mesh]
	var window: Vector2 = WildsPlantFade.window_of(kind)

	if draw == null:
		draw = MultiMeshInstance3D.new()
		draw.multimesh = MultiMesh.new()
		draw.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		draw.multimesh.mesh = mesh
		draw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		draw.visibility_range_end = WildsPlantFade.end_in_cell(window, WildsChunk.SIZE)
		_draw_by_mesh[mesh] = draw
		add_child(draw)

	draw.lod_bias = model.lod_bias * DETAIL_MARGIN
	@warning_ignore("integer_division")
	draw.multimesh.instance_count = buffer.size() / FLOATS
	draw.multimesh.buffer = buffer
