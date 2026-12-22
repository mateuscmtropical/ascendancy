class_name ArchesView
extends Node3D
## Os Arcos Longos na cena: as peças do aqueduto (tools_src/haven_arches.py) repetidas em lote ao
## longo da linha (LongArches), em grupos de GROUP vãos para as de longe trocarem de malha por
## grupo. Os pilares descem até o chão em pedaços; onde a garganta é funda há um segundo andar de
## arcos. Anda-se no canal da boca da nascente até a ponta quebrada, de frente para Glasshaven.
## Alcances: números do Claude.

const MODEL_PATH: String = "res://art/glasshaven/%s.gltf"
const GROUP: int = 4
const NEAR: float = 48.0
const NEAR_MARGIN: float = 6.0
const SHADOW_REACH: float = 170.0
## Do canal para baixo: o topo do pilar de baixo e o pé dos arcos de baixo.
const LOW_DECK: float = -7.8
const LOW_SPRING: float = -11.1
const SPRING: float = -4.3
const STACK: float = 6.0
const PIER_SIZE: Vector2 = Vector2(1.9, 3.5)
const WALL_SIZE: Vector3 = Vector3(LongArches.BAY + 0.1, 2.0, 0.45)
const WALL_ACROSS: float = 1.33
const FLOOR_SIZE: Vector3 = Vector3(LongArches.BAY + 0.1, 0.8, 3.1)
## O vão quebrado e o chão da boca, a partir do pilar deles.
const STUB: float = 6.4
const MOUTH_FLOOR: float = 3.1
const OVERGROWN_EVERY: int = 3
const MOUTH_GAP: float = 2.4

var piers: PackedVector2Array
var channel: float

var _ground: Callable
var _body: StaticBody3D = StaticBody3D.new()
## Grupo -> peça -> transformações.
var _placed: Dictionary[int, Dictionary] = {}


## ground: (x, z) -> chão do mundo; gate_height: o do portão da cidade.
func _init(ground: Callable, gate_height: float) -> void:
	name = "LongArches"
	_ground = ground
	channel = gate_height + LongArches.CHANNEL
	piers = LongArches.standing(ground, channel)
	_body.name = "Solid"
	add_child(_body)

	for index in piers.size() - 1:
		_put_bay(index)

	for index in piers.size():
		_put_pier(index)

	_put_ends()

	for group in _placed:
		_draw_group(group)


## O fundo do canal no pilar index.
func deck_of(index: int) -> Vector3:
	return Vector3(piers[index].x, channel, piers[index].y)


func _put_bay(index: int) -> void:
	var stand: Transform3D = _stand(index)
	var middle: Vector3 = Vector3(LongArches.BAY * 0.5, 0.0, 0.0)
	var bay: String = "arches_bay_overgrown" if index % OVERGROWN_EVERY == 1 else "arches_bay"

	_put(index, bay, stand)
	_block(stand.translated_local(middle + Vector3.DOWN * FLOOR_SIZE.y * 0.5), FLOOR_SIZE)

	for side: float in [-WALL_ACROSS, WALL_ACROSS]:
		_block(stand.translated_local(middle + Vector3(0.0, 0.05, side)), WALL_SIZE)

	if _has_low_tier(index) and _has_low_tier(index + 1):
		_put(index, "arches_low", stand)
		_block(
			stand.translated_local(middle + Vector3.UP * (LOW_DECK - 0.4)),
			Vector3(LongArches.BAY, 0.8, FLOOR_SIZE.z)
		)


func _put_pier(index: int) -> void:
	var stand: Transform3D = _stand(index)
	var foot: float = _foot_of(index) - channel
	var top: float = LOW_DECK

	if foot > SPRING:
		return

	_put(index, "arches_head", stand)

	while top > foot:
		_put(index, "arches_stack", stand.translated_local(Vector3.UP * top))
		top -= STACK

	_block(
		stand.translated_local(Vector3.UP * (foot + SPRING) * 0.5),
		Vector3(PIER_SIZE.x, SPRING - foot, PIER_SIZE.y)
	)


func _put_ends() -> void:
	var last: int = piers.size() - 1
	var torn: Transform3D = _stand(0).rotated_local(Vector3.UP, PI)
	var mouth: Transform3D = _stand(last).translated_local(Vector3.RIGHT * MOUTH_GAP)

	_put(0, "arches_broken", torn)
	_block(
		torn.translated_local(Vector3(STUB * 0.5, -FLOOR_SIZE.y * 0.5, 0.0)),
		Vector3(STUB, FLOOR_SIZE.y, FLOOR_SIZE.z)
	)

	for side: float in [-WALL_ACROSS, WALL_ACROSS]:
		_block(
			torn.translated_local(Vector3(STUB * 0.5, 0.05, side)),
			Vector3(STUB, WALL_SIZE.y, WALL_SIZE.z)
		)

	_put(last, "arches_mouth", mouth)
	_block(mouth.translated_local(Vector3(-0.85, -0.4, 0.0)), Vector3(MOUTH_FLOOR, 0.8, 3.1))
	_block(mouth.translated_local(Vector3(1.2, 0.0, 0.0)), Vector3(0.6, 8.0, 7.2))

	for side: float in [-1.0, 1.0]:
		var slope: Transform3D = mouth.translated_local(Vector3(-1.35, -0.72, side * 2.2))

		_block(slope.rotated_local(Vector3.RIGHT, side * 0.69), Vector3(1.9, 0.3, 2.0))


## A peça no pilar index: x ao longo da linha, o fundo do canal em zero.
func _stand(index: int) -> Transform3D:
	var from: Vector2 = piers[mini(index, piers.size() - 2)]
	var way: Vector2 = piers[mini(index, piers.size() - 2) + 1] - from

	return Transform3D(Basis(Vector3.UP, atan2(-way.y, way.x)), deck_of(index))


## O chão mais baixo debaixo do pé do pilar.
func _foot_of(index: int) -> float:
	var stand: Transform3D = _stand(index)
	var lowest: float = INF

	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var spot: Vector3 = stand * Vector3(corner.x * 1.0, 0.0, corner.y * 1.8)

		lowest = minf(lowest, _ground.call(spot.x, spot.z))

	return lowest


## O chão fica fundo o bastante para um segundo andar de arcos.
func _has_low_tier(index: int) -> bool:
	return _foot_of(index) - channel < LOW_SPRING - 2.0


func _put(index: int, piece: String, where: Transform3D) -> void:
	@warning_ignore("integer_division")
	var group: Dictionary = _placed.get_or_add(index / GROUP, {})

	group.get_or_add(piece, []).append(where)


func _block(where: Transform3D, size: Vector3) -> void:
	var box: BoxShape3D = BoxShape3D.new()
	var holder: int = _body.create_shape_owner(_body)

	box.size = size
	_body.shape_owner_set_transform(holder, where)
	_body.shape_owner_add_shape(holder, box)


func _draw_group(group: int) -> void:
	for piece: String in _placed[group]:
		var spots: Array = _placed[group][piece]
		var near: MultiMeshInstance3D = _batch(piece, spots)
		var far: MultiMeshInstance3D = _batch(piece + Glasshaven.FAR_SUFFIX, spots)
		var shade: MultiMeshInstance3D = _batch(piece + Glasshaven.FAR_SUFFIX, spots)
		var reach: float = NEAR + GROUP * LongArches.BAY * 0.5

		near.visibility_range_end = reach
		near.visibility_range_end_margin = NEAR_MARGIN
		far.visibility_range_begin = reach
		far.visibility_range_begin_margin = NEAR_MARGIN
		shade.multimesh.mesh = SingleShadow.joined_mesh_of(shade.multimesh.mesh)
		shade.visibility_range_end = SHADOW_REACH + reach
		shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY


func _batch(piece: String, spots: Array) -> MultiMeshInstance3D:
	var shown: MultiMeshInstance3D = MultiMeshInstance3D.new()
	var batch: MultiMesh = MultiMesh.new()
	var model: Node = (load(MODEL_PATH % piece) as PackedScene).instantiate()

	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = (model.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
	batch.instance_count = spots.size()

	for index in spots.size():
		batch.set_instance_transform(index, spots[index])

	model.free()
	shown.multimesh = batch
	shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shown)

	return shown
