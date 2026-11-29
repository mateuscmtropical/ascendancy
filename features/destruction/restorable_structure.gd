class_name RestorableStructure
extends Node3D
## Estrutura destrutível que se recompõe sozinha REGROW_SECONDS depois do último golpe.
## Cada pedaço solto some no próprio tempo (BreakablePiece.LOOSE_SECONDS); ao se recompor, a
## estrutura nasce inteira no lugar original com um crescimento curto nas malhas. Se o jogador
## estiver dentro da caixa da estrutura, espera retry_seconds e tenta de novo.

const DEFAULT_RETRY_SECONDS: float = 3.0
const DEFAULT_APPEAR_SECONDS: float = 0.45
const APPEAR_START_SCALE: float = 0.01
## Folga em volta da estrutura para não reconstruir encostado no jogador.
const BOUNDS_MARGIN: float = 0.25
const PLAYER_GROUP: StringName = &"player"
const PLAYER_RADIUS: float = 0.35
const PLAYER_HEIGHT: float = 1.8

@export var regrow_seconds: float = Destruction.REGROW_SECONDS
@export var retry_seconds: float = DEFAULT_RETRY_SECONDS
@export var appear_seconds: float = DEFAULT_APPEAR_SECONDS

var _is_damaged: bool = false
var _is_building: bool = false
var _seconds_until_regrow: float = 0.0
var _local_bounds: AABB = AABB()
var _has_bounds: bool = false
var _built_nodes: Array[Node] = []
var _appear_tween: Tween
var _appear_entries: Array[Dictionary] = []


func _ready() -> void:
	add_to_group(Destruction.RESTORABLE_GROUP)
	set_physics_process(false)
	_build_and_track()


func _physics_process(delta: float) -> void:
	_seconds_until_regrow -= delta

	if _seconds_until_regrow > 0.0:
		return

	if _is_player_inside_bounds():
		_seconds_until_regrow = retry_seconds

		return

	_rebuild(true)


func is_damaged() -> bool:
	return _is_damaged


func local_bounds() -> AABB:
	return _local_bounds


## Restaura a estrutura inteira na hora, sem esperar o tempo nem a animação.
func restore() -> void:
	_snap_appear_visuals()

	if not _is_damaged:
		return

	_rebuild(false)


## Sobrescrito por cada estrutura para montar os próprios pedaços ou malhas.
func _build_structure() -> void:
	pass


func _rebuild(animate: bool) -> void:
	_snap_appear_visuals()
	_is_damaged = false
	_seconds_until_regrow = 0.0
	set_physics_process(false)
	_clear_built_nodes()
	_build_and_track()

	if animate and appear_seconds > 0.0:
		_play_appear_animation()


func _build_and_track() -> void:
	var existing_children: Dictionary[Node, bool] = {}

	for child in get_children():
		existing_children[child] = true

	_is_building = true
	_build_structure()
	_is_building = false

	for child in get_children():
		if not existing_children.has(child):
			_built_nodes.append(child)

	_track_pieces()


func _clear_built_nodes() -> void:
	var leftover_pieces: Array[Node]

	for node in _built_nodes:
		if not is_instance_valid(node):
			continue

		node.queue_free()

		if node.get_parent() == self:
			remove_child(node)

	_built_nodes.clear()
	leftover_pieces = find_children("*", "BreakablePiece", true, false)

	for node in leftover_pieces:
		if not is_instance_valid(node):
			continue

		node.queue_free()

		if node.get_parent() != null:
			node.get_parent().remove_child(node)


func _track_pieces() -> void:
	var pieces: Array[Node] = find_children("*", "BreakablePiece", true, false)
	var inverse_root: Transform3D = global_transform.affine_inverse()
	var should_measure: bool = not _has_bounds
	var watched_holders: Dictionary[Node, bool] = {}

	for node in pieces:
		var piece: BreakablePiece = node as BreakablePiece
		var holder: Node

		if piece == null:
			continue

		_connect_piece(piece)
		holder = piece.get_parent()

		if holder != null and not watched_holders.has(holder):
			watched_holders[holder] = true
			_watch_holder(holder)

		if should_measure:
			_include_piece_bounds(piece, inverse_root)


func _connect_piece(piece: BreakablePiece) -> void:
	if not piece.broke_free.is_connected(_on_piece_damaged):
		piece.broke_free.connect(_on_piece_damaged)

	if not piece.scorched.is_connected(_on_piece_damaged):
		piece.scorched.connect(_on_piece_damaged)

	if not piece.struck.is_connected(_on_piece_struck):
		piece.struck.connect(_on_piece_struck)


func _watch_holder(holder: Node) -> void:
	if not holder.child_entered_tree.is_connected(_on_holder_child_entered):
		holder.child_entered_tree.connect(_on_holder_child_entered)


## Peças criadas em tempo de execução (ex.: corte partindo um bloco em dois) também entram na
## contagem e são limpas ao reconstruir.
func _on_holder_child_entered(node: Node) -> void:
	var piece: BreakablePiece = node as BreakablePiece

	if _is_building or piece == null:
		return

	_connect_piece(piece)

	if piece.get_parent() == self:
		_built_nodes.append(piece)

	_on_piece_damaged(piece)


func _include_piece_bounds(piece: BreakablePiece, inverse_root: Transform3D) -> void:
	var relative_transform: Transform3D = inverse_root * piece.global_transform
	var piece_box: AABB = relative_transform * piece.local_bounds()

	if not _has_bounds:
		_local_bounds = piece_box
		_has_bounds = true

		return

	_local_bounds = _local_bounds.merge(piece_box)


func _on_piece_damaged(_piece: BreakablePiece) -> void:
	_snap_appear_visuals()
	_is_damaged = true
	_restart_regrow_countdown()


func _on_piece_struck(_piece: BreakablePiece) -> void:
	if not _is_damaged:
		return

	_restart_regrow_countdown()


func _restart_regrow_countdown() -> void:
	_seconds_until_regrow = regrow_seconds
	set_physics_process(true)


func _is_player_inside_bounds() -> bool:
	if not _has_bounds or not is_inside_tree():
		return false

	if _has_player_node_in_bounds():
		return true

	return _has_player_in_physics_bounds()


func _has_player_in_physics_bounds() -> bool:
	var world: World3D = get_world_3d()
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	var probe: BoxShape3D = BoxShape3D.new()
	var expanded: AABB = _local_bounds.grow(BOUNDS_MARGIN)

	if world == null:
		return false

	probe.size = expanded.size
	query.shape = probe
	query.transform = (
		global_transform.orthonormalized() * Transform3D(Basis.IDENTITY, expanded.get_center())
	)
	query.collision_mask = Destruction.PLAYER_LAYER
	query.collide_with_bodies = true

	return not world.direct_space_state.intersect_shape(query, 8).is_empty()


func _has_player_node_in_bounds() -> bool:
	var players: Array[Node] = _find_player_nodes()
	var expanded: AABB = _local_bounds.grow(BOUNDS_MARGIN)
	var inverse_root: Transform3D = global_transform.affine_inverse()

	for node in players:
		var player_node: Node3D = node as Node3D

		if player_node != null and _is_node_inside_bounds(player_node, expanded, inverse_root):
			return true

	return false


## Usa o grupo `"player"` quando presente (O(1)); senão procura nós PlayerController na árvore.
func _find_player_nodes() -> Array[Node]:
	var grouped: Array[Node] = get_tree().get_nodes_in_group(PLAYER_GROUP)

	if not grouped.is_empty():
		return grouped

	return get_tree().root.find_children("*", "PlayerController", true, false)


func _is_node_inside_bounds(player_node: Node3D, expanded: AABB, inverse_root: Transform3D) -> bool:
	var player_size: Vector3 = Vector3(PLAYER_RADIUS * 2.0, PLAYER_HEIGHT, PLAYER_RADIUS * 2.0)
	var world_origin: Vector3 = (
		player_node.global_position - Vector3(PLAYER_RADIUS, 0.0, PLAYER_RADIUS)
	)
	var local_box: AABB = inverse_root * AABB(world_origin, player_size)

	return expanded.intersects(local_box)


## Só as malhas visíveis crescem: forma de colisão com escala baixa é inválida no Jolt.
func _play_appear_animation() -> void:
	var visuals: Array[Node] = find_children("*", "VisualInstance3D", true, false)

	_appear_entries.clear()
	_appear_tween = create_tween()
	_appear_tween.set_parallel(true)

	for node in visuals:
		var visual: VisualInstance3D = node as VisualInstance3D

		if visual != null and visual.visible:
			_tween_visual_in(visual)

	if _appear_entries.is_empty():
		_appear_tween.kill()
		_appear_tween = null

		return

	_appear_tween.chain().tween_callback(_clear_appear_state)


func _tween_visual_in(visual: VisualInstance3D) -> void:
	var target_scale: Vector3 = visual.scale

	_appear_entries.append({"visual": visual, "scale": target_scale})
	visual.scale = target_scale * APPEAR_START_SCALE
	(
		_appear_tween
		. tween_property(visual, "scale", target_scale, appear_seconds)
		. set_trans(Tween.TRANS_BACK)
		. set_ease(Tween.EASE_OUT)
	)


func _snap_appear_visuals() -> void:
	if _appear_tween != null and _appear_tween.is_valid():
		_appear_tween.kill()

	_appear_tween = null

	for entry in _appear_entries:
		var visual: VisualInstance3D = entry.visual as VisualInstance3D

		if is_instance_valid(visual):
			visual.scale = entry.scale

	_appear_entries.clear()


func _clear_appear_state() -> void:
	_appear_tween = null
	_appear_entries.clear()
