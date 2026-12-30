class_name SightClearer
extends Node
## Bicho entre a câmera e o jogador fica translúcido, como em Monster Hunter: contra o slime grande
## a câmera entrava no corpo dele e a tela ficava toda verde (visto em vídeo, 20/12). Mora na
## PlayerCamera; nenhuma física: só a distância entre a linha câmera-peito e o eixo do bicho.

const LOOK_SECONDS: float = 0.1
const FADE_SECONDS: float = 0.15
## Quanto do bicho some e a folga em volta do corpo dele (os braços abertos). Números do Claude.
const SEE_THROUGH: float = 0.8
const MARGIN: float = 0.5
## Mais perto do peito que isto o bicho está no corpo a corpo com o jogador, não na frente da lente.
const CHEST_ROOM: float = 0.6
## Folga larga para descartar bichos longe da linha câmera-peito sem ler body_size nem segmentos.
const BROADPHASE_MARGIN: float = 16.0

var _left: float = 0.0
## Bicho -> as malhas dele, só dos que estão translúcidos.
var _faded: Dictionary[Creature, Array] = {}


## Chamado a cada quadro pela câmera: os olhos dela e o peito do jogador.
func look(delta: float, eye: Vector3, chest: Vector3) -> void:
	var mid: Vector3
	var max_dist: float
	var max_dist_sq: float

	_left -= delta

	if _left > 0.0:
		return

	_left = LOOK_SECONDS

	# O morto sai do grupo da trava: sem isto caía e sumia quase invisível.
	if not _faded.is_empty():
		for dead: Creature in _faded.keys().filter(_is_dead):
			_clear(dead)

	mid = (eye + chest) * 0.5
	max_dist = eye.distance_to(chest) * 0.5 + BROADPHASE_MARGIN
	max_dist_sq = max_dist * max_dist

	for body in get_tree().get_nodes_in_group(TargetLock.GROUP):
		var creature: Creature = body.get_parent() as Creature

		if creature == null:
			continue

		if not _faded.has(creature) and creature.global_position.distance_squared_to(mid) > max_dist_sq:
			continue

		_judge(creature, eye, chest)


func is_faded(creature: Creature) -> bool:
	return _faded.has(creature)


static func is_in_the_way(creature: Creature, eye: Vector3, chest: Vector3) -> bool:
	var size: Vector2 = creature.body_size()
	var feet: Vector3 = creature.global_position
	var lens: Vector3 = chest.move_toward(eye, CHEST_ROOM + size.x)
	var nearest: PackedVector3Array = Geometry3D.get_closest_points_between_segments(
		eye, lens, feet, feet + Vector3.UP * size.y
	)

	return nearest[0].distance_to(nearest[1]) < size.x + MARGIN


func _judge(creature: Creature, eye: Vector3, chest: Vector3) -> void:
	var is_blocking: bool = creature != null and is_in_the_way(creature, eye, chest)

	if creature == null or is_blocking == _faded.has(creature):
		return

	if not is_blocking:
		_clear(creature)

		return

	_faded[creature] = creature.find_children("*", "GeometryInstance3D", true, false)
	creature.tree_exiting.connect(_forget.bind(creature))
	_fade(_faded[creature], SEE_THROUGH)


func _clear(creature: Creature) -> void:
	_fade(_faded[creature], 0.0)
	_forget(creature)


func _forget(creature: Creature) -> void:
	creature.tree_exiting.disconnect(_forget)
	_faded.erase(creature)


func _is_dead(creature: Creature) -> bool:
	return creature.vitals.is_dead()


func _fade(meshes: Array, share: float) -> void:
	var tween: Tween = create_tween().set_parallel()

	for mesh: GeometryInstance3D in meshes.filter(is_instance_valid):
		tween.tween_property(mesh, "transparency", share, FADE_SECONDS)
