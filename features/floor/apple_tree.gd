class_name AppleTree
extends Node3D
## Uma macieira do pomar do aqueduto: um golpe a sacode, e as maçãs que caem chamam os javalis em
## volta (AppleBait), que comem de costas para o herói. Depois ela descansa um tempo. Referência: a
## isca de comida do Breath of the Wild. Números do Claude.

signal shaken(apples: int)

const PIECE: String = "apple_tree"
const TRUNK: Vector3 = Vector3(0.0, 1.3, 0.0)
const TRUNK_REACH: float = 0.9
const LEAST_ENERGY: float = 8.0
const APPLES: int = 4
const SPREAD: Vector2 = Vector2(1.5, 2.6)
const REST_SECONDS: float = 25.0
const SHAKE_DEGREES: float = 3.2
const SHAKE_SECONDS: float = 0.11
const SHAKES: int = 5

var prey: Node3D
## (x, z) -> altura do chão no mundo.
var ground: Callable

var _apple: Mesh
var _tree: MeshInstance3D = MeshInstance3D.new()
var _rest: float = 0.0


static func make(kit: DungeonKit, floor_at: Callable) -> AppleTree:
	var tree: AppleTree = AppleTree.new()
	var solid: StaticBody3D = StaticBody3D.new()

	tree.name = "AppleTree"
	tree.ground = floor_at
	tree._tree.mesh = kit.mesh_of(PIECE)
	tree._apple = kit.mesh_of(AppleBait.PIECE)
	DungeonGate.add_solids(solid, kit.shapes_of(PIECE))
	tree.add_child(tree._tree)
	tree.add_child(solid)

	return tree


func _ready() -> void:
	add_to_group(Destruction.WORLD_IMPACT_GROUP)
	add_to_group(Destruction.RESTORABLE_GROUP)


func _physics_process(delta: float) -> void:
	_rest = maxf(_rest - delta, 0.0)


func restore() -> void:
	_rest = 0.0


func take_world_impact(impact: Impact, context: Node3D) -> void:
	var trunk: Vector3 = to_global(TRUNK)
	var gap: float = impact.nearest_point_to(trunk).distance_to(trunk)

	if _rest > 0.0 or impact.energy < LEAST_ENERGY or gap > impact.radius + TRUNK_REACH:
		return

	if BlowAuthor.of(context) is PlayerController:
		shake()


func shake() -> void:
	var fallen: int = 0
	var first: float = randf() * TAU
	var sway: Tween = create_tween()

	_rest = REST_SECONDS

	for index in SHAKES:
		var lean: float = SHAKE_DEGREES * (1.0 - index / float(SHAKES)) * (1 - index % 2 * 2)

		sway.tween_property(_tree, "rotation_degrees:x", lean, SHAKE_SECONDS)

	sway.tween_property(_tree, "rotation_degrees:x", 0.0, SHAKE_SECONDS)

	for index in APPLES:
		var angle: float = first + TAU * index / APPLES
		var away: Vector3 = Vector3(cos(angle), 0.0, sin(angle)) * randf_range(SPREAD.x, SPREAD.y)
		var spot: Vector3 = global_position + away

		spot.y = ground.call(spot.x, spot.z)

		if not is_nan(spot.y):
			AppleBait.drop(self, _apple, spot, prey)
			fallen += 1

	shaken.emit(fallen)
