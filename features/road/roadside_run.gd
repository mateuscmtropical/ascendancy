class_name RoadsideRun
extends Node3D
## Um trecho de cerca, muro ou corrente ao lado da estrada: os vãos em lote (MultiMesh), a prumo e
## inclinados com o chão, perto com todas as pedras e longe com a malha simples, e uma caixa de
## colisão por vão. Vão estragado e porteira saem do número do vão: sempre os mesmos.

const NEAR: float = 40.0
const GONE_MARGIN: float = 12.0
const SHADE_SEEN: float = 90.0
const WORN: String = "%s_worn"
const END: String = "%s_end"
const GATE: String = "field_gate"
## Altura e grossura da caixa de cada tipo; vão estragado que não está aqui passa-se por cima.
const SOLIDS: Dictionary[String, Vector2] = {
	"rail": Vector2(1.1, 0.18),
	"drystone": Vector2(1.2, 0.5),
	"drystone_worn": Vector2(0.45, 0.5),
	"chain": Vector2(0.75, 0.14),
}
## Um vão estragado a cada tantos, e uma porteira nas cercas a cada tantos trechos.
const WORN_EVERY: Dictionary[String, int] = {"rail": 7, "drystone": 6}
const GATE_EVERY: int = 3

static var _meshes: Dictionary[String, Mesh] = {}

var _ground: Callable
var _kind: String


func _init(run: RoadsidePlan.Run, ground: Callable, seen: float) -> void:
	var placed: Dictionary[String, Array] = {}
	var body: StaticBody3D = StaticBody3D.new()
	var next_foot: Vector3
	var span: Transform3D

	_ground = ground
	_kind = String(run.kind)
	name = "Run%d" % run.number
	position = _foot(run.feet[0])
	next_foot = position
	body.collision_layer = RoadGoods.WORLD_LAYER
	body.collision_mask = 0
	body.add_to_group(CreatureShape.LOW_FENCE)

	for index in run.feet.size() - 1:
		var piece: String = piece_at(_kind, run.number, index, run.feet.size() - 1)
		var start: Vector3 = next_foot

		# O fim deste vão já é o começo do seguinte. O relevo só precisa ser lido uma vez por pé.
		next_foot = _foot(run.feet[index + 1])
		span = _span(start, next_foot)

		placed.get_or_add(piece, []).append(span)

		if SOLIDS.has(piece):
			body.add_child(_box(span, SOLIDS[piece]))

	placed[END % _kind] = [_last_post(span, next_foot)]
	add_child(body)

	for piece in placed:
		_show(piece, placed[piece], run.reach, seen)


## Que peça vai no vão index de count do trecho número number.
static func piece_at(kind: String, number: int, index: int, count: int) -> String:
	var is_inner: bool = index > 0 and index < count - 1

	@warning_ignore("integer_division")
	if kind == "rail" and is_inner and number % GATE_EVERY == 0 and index == count / 2:
		return GATE

	if WORN_EVERY.has(kind) and is_inner:
		if posmod(hash(Vector2i(number, index)), WORN_EVERY[kind]) == 0:
			return WORN % kind

	return kind


static func mesh_of(piece: String) -> Mesh:
	if not _meshes.has(piece):
		var model: Node = (load(WaysideRecipes.OWN % piece) as PackedScene).instantiate()

		_meshes[piece] = (
			(model.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
		)
		model.free()

	return _meshes[piece]


func _foot(spot: Vector2) -> Vector3:
	return Vector3(spot.x, float(_ground.call(spot.x, spot.y)), spot.y)


## De um pé ao outro: o x vai com o chão, o prumo fica.
func _span(from: Vector3, to: Vector3) -> Transform3D:
	var along: Vector3 = (to - from) / RoadsidePlan.SPAN
	var front: Vector3 = Vector3(along.x, 0.0, along.z).normalized().cross(Vector3.UP)

	return Transform3D(Basis(along, Vector3.UP, front), from - position)


func _last_post(before: Transform3D, end: Vector3) -> Transform3D:
	return Transform3D(
		Basis(Vector3.UP.cross(before.basis.z), Vector3.UP, before.basis.z),
		end - position
	)


func _box(span: Transform3D, size: Vector2) -> CollisionShape3D:
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	var end: Vector3 = span * Vector3(RoadsidePlan.SPAN, 0.0, 0.0)
	var along: Vector3 = span.origin.direction_to(end)
	var front: Vector3 = span.basis.z

	box.size = Vector3(span.origin.distance_to(end), size.x, size.y)
	shape.shape = box
	shape.transform = Transform3D(
		Basis(along, front.cross(along), front),
		(span.origin + end) * 0.5 + Vector3.UP * size.x * 0.5
	)

	return shape


func _show(piece: String, spans: Array, reach: float, seen: float) -> void:
	var far: Mesh = mesh_of(piece + BuiltPiece.FAR_SUFFIX)
	var close_up: MultiMeshInstance3D = _batch(mesh_of(piece), spans)
	var distant: MultiMeshInstance3D = _batch(far, spans)
	var shade: MultiMeshInstance3D = _batch(SingleShadow.joined_mesh_of(far), spans)

	BuiltPiece.pair_lods(close_up, distant, NEAR + reach)
	distant.visibility_range_end = seen + reach
	distant.visibility_range_end_margin = GONE_MARGIN
	shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	shade.visibility_range_end = SHADE_SEEN + reach


func _batch(mesh: Mesh, spans: Array) -> MultiMeshInstance3D:
	var batch: MultiMeshInstance3D = MultiMeshInstance3D.new()
	var multi: MultiMesh = MultiMesh.new()

	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = mesh
	multi.instance_count = spans.size()

	for index in spans.size():
		multi.set_instance_transform(index, spans[index])

	batch.multimesh = multi
	batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(batch)

	return batch
