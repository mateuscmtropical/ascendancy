class_name SlimeSplat
extends MeshInstance3D
## One stain of the slime a glob leaves where it bursts (GlobSplash): it spreads, sits wet on the
## ground and dries up. A big one in the middle and small ones round it, each on its own ground.
## Drawing only. Claude's numbers.

const ROUND: int = 9
const SECONDS: Vector2 = Vector2(1.6, 2.8)
## Width (m) of the big one against the reach of the glob, and of the small ones.
const MIDDLE_SHARE: float = 1.25
const SMALL_METRES: Vector2 = Vector2(0.18, 0.62)
const OVER_GROUND: float = 0.02
const LOOK_UP: float = 1.0
const LOOK_DOWN: float = 2.0

static var _looks: Dictionary[Color, ShaderMaterial] = {}
static var _flat: PlaneMesh


static func scatter(world: Node, at: Vector3, tint: Color, radius: float) -> void:
	_lay(world, at, tint, radius * MIDDLE_SHARE)

	for index in ROUND:
		var way: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, TAU * (index + randf()) / ROUND)

		_lay(
			world,
			at + way * radius * randf_range(0.55, 1.25),
			tint,
			randf_range(SMALL_METRES.x, SMALL_METRES.y)
		)


static func _lay(world: Node, over: Vector3, tint: Color, metres: float) -> void:
	var ground: Dictionary = world.get_viewport().find_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(
			over + Vector3.UP * LOOK_UP, over + Vector3.DOWN * LOOK_DOWN, Destruction.WORLD_LAYER
		)
	)
	var at: Vector3 = ground.get("position", over)
	var up: Vector3 = ground.get("normal", Vector3.UP)
	var stain: SlimeSplat = SlimeSplat.new(tint)

	stain.top_level = true
	stain.transform = Transform3D(
		Basis(Quaternion(Vector3.UP, up)).scaled_local(Vector3(metres, 1.0, metres)),
		at + up * (OVER_GROUND + randf() * 0.01)
	)
	world.add_child(stain)


func _init(tint: Color = Color.GREEN) -> void:
	if _flat == null:
		_flat = PlaneMesh.new()
		_flat.size = Vector2.ONE

	if not _looks.has(tint):
		_looks[tint] = ShaderMaterial.new()
		_looks[tint].shader = preload("res://art/shaders/slime_splat.gdshader")
		_looks[tint].set_shader_parameter(&"tint", tint)

	mesh = _flat
	material_override = _looks[tint]
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	set_instance_shader_parameter(&"seed", randf())


func _ready() -> void:
	var life: Tween = create_tween()

	life.tween_method(
		func(age: float) -> void: set_instance_shader_parameter(&"age", age),
		0.0,
		1.0,
		randf_range(SECONDS.x, SECONDS.y)
	)
	life.tween_callback(queue_free)
