class_name FireballPath
extends RefCounted
## O primeiro obstáculo no passo de voo da bola de fogo, com a grossura dela (pedido do dono: o
## que tem vida ou quebra no caminho estoura a bola, não só o que cruza o centro dela).
## Pelo centro (raio fino): o chão e tudo do mundo. Com o raio da bola: os bichos (Creature não tem
## corpo de física, só a cápsula de CreatureShape), o que quebra e os bichos de física (boitatá,
## animais), e o que é parede no mundo (troncos, pedras, muros). O chão e a grama só estouram pelo
## centro: a bola grande voa baixa, e a grossura dela no chão a estouraria logo depois da mão.

## Curva atrás do alvo travado: leve (referência: as magias de Elden Ring e o Magic Missile de
## Diablo/Skyrim curvam pouco; míssil teleguiado de verdade tira a mira do jogo).
const HOMING_DEGREES_PER_SECOND: float = 60.0
const HOMING_GIVE_UP_DEGREES: float = 80.0
const HOMING_AIM_HEIGHT: float = 0.6
const LIVING_LAYER: int = 1 << 2
const BODY_MASK: int = Destruction.BREAKABLE_LAYER | LIVING_LAYER

static var _sphere: SphereShape3D = SphereShape3D.new()


## {position, normal, collider} do primeiro toque de from a to, ou vazio. exclude: quem arremessou.
static func first_hit(
	space: PhysicsDirectSpaceState3D,
	tree: SceneTree,
	from: Vector3,
	to: Vector3,
	radius: float,
	exclude: Node3D
) -> Dictionary:
	var hits: Array[Dictionary] = [
		_ray_hit(space, from, to),
		_sphere_hit(space, from, to, radius, BODY_MASK, exclude, false),
		_sphere_hit(space, from, to, radius, Fireball.HIT_MASK, exclude, true),
	]
	var found: Array[Dictionary] = []

	hits.append_array(_creature_hits(tree, from, to, radius, exclude))
	found.assign(hits.filter(func(hit: Dictionary) -> bool: return not hit.is_empty()))

	if found.is_empty():
		return {}

	found.sort_custom(_nearer_to.bind(from))

	return found[0]


static func _ray_hit(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3) -> Dictionary:
	return space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, Fireball.HIT_MASK))


## A esfera da bola varrida de from a to; walls_only larga o que é chão (normal de pé).
static func _sphere_hit(
	space: PhysicsDirectSpaceState3D,
	from: Vector3,
	to: Vector3,
	radius: float,
	mask: int,
	exclude: Node3D,
	walls_only: bool
) -> Dictionary:
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	var fractions: PackedFloat32Array

	_sphere.radius = radius
	query.shape = _sphere
	query.transform = Transform3D(Basis.IDENTITY, from)
	query.motion = to - from
	query.collision_mask = mask
	query.exclude = _excluded(exclude)
	fractions = space.cast_motion(query)

	if fractions.is_empty() or fractions[1] >= 1.0:
		return {}

	query.transform.origin = from + query.motion * fractions[1]
	query.motion = Vector3.ZERO

	var rest: Dictionary = space.get_rest_info(query)

	if rest.is_empty() or (walls_only and rest.normal.y > CreatureShape.WALKABLE_NORMAL_Y):
		return {}

	return {
		"position": rest.point,
		"normal": rest.normal,
		"collider": instance_from_id(rest.collider_id),
	}


## Os bichos vivos cuja cápsula a bola encosta no passo (vazio onde não encosta).
static func _creature_hits(
	tree: SceneTree, from: Vector3, to: Vector3, radius: float, exclude: Node3D
) -> Array[Dictionary]:
	var hits: Array[Dictionary] = []

	for creature: Creature in _creatures(tree, exclude):
		hits.append(CreatureShape.swept_hit(creature, from, to, radius))

	return hits


static func _creatures(tree: SceneTree, exclude: Node3D) -> Array[Creature]:
	var alive: Array[Creature] = []

	alive.assign(
		tree.get_nodes_in_group(Destruction.WORLD_IMPACT_GROUP).filter(_is_living.bind(exclude))
	)

	return alive


## Ordem do sort_custom: o toque mais perto de from primeiro.
static func _nearer_to(a: Dictionary, b: Dictionary, from: Vector3) -> bool:
	return from.distance_squared_to(a.position) < from.distance_squared_to(b.position)


static func _is_living(node: Node, exclude: Node3D) -> bool:
	return node is Creature and node != exclude and not (node as Creature).vitals.is_dead()


static func _excluded(exclude: Node3D) -> Array[RID]:
	var rids: Array[RID] = []

	if exclude is CollisionObject3D:
		rids.append((exclude as CollisionObject3D).get_rid())

	return rids


## Vira direction até target, no máximo degrees_per_second; alvo atrás (já passou), colado ou morto
## devolve direction sem mudar.
static func curved_toward(
	from: Vector3,
	direction: Vector3,
	target: Variant,
	delta: float,
	degrees_per_second: float = HOMING_DEGREES_PER_SECOND
) -> Vector3:
	var target_node: Node3D
	var to_target: Vector3
	var angle: float

	if not is_instance_valid(target) or not (target is Node3D):
		return direction

	target_node = target as Node3D

	if not target_node.is_inside_tree():
		return direction

	to_target = target_node.global_position + Vector3.UP * HOMING_AIM_HEIGHT - from
	angle = direction.angle_to(to_target)

	if (
		to_target.is_zero_approx()
		or is_zero_approx(angle)
		or angle > deg_to_rad(HOMING_GIVE_UP_DEGREES)
	):
		return direction

	return direction.slerp(
		to_target.normalized(), minf(deg_to_rad(degrees_per_second) * delta / angle, 1.0)
	)
