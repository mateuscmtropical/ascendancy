class_name SpellDust
extends Node3D
## The hundreds of grains of a starter spell and what it leaves on the ground, in its colour, all
## moved by the graphics card (art/shaders/spell_dust.gdshader): one draw call however many they
## are, and one for the mark. Thrown by a hit, a cast or a burst (scatter), or drawn from the
## body to the hand while the spell is held (gather, kept by ChargeSigns). A short light goes with
## every hit and touches the ground and the bodies around. Look only, numbers of Claude.

## What the grains are made of; the numbers are those of the shaders.
enum Kind { STARS, WIND, ICE }

const DUST: Shader = preload("res://art/shaders/spell_dust.gdshader")
const GROUND: Shader = preload("res://art/shaders/spell_ground.gdshader")
## Grains of a small hit, of a strong one and of the great ones, and from what size on.
const GRAINS: PackedInt32Array = [90, 220, 460]
const STRONG_FROM: float = 1.0
const GREAT_FROM: float = 1.8
const SCATTER_SECONDS: float = 1.7
const MARK_SECONDS: Vector2 = Vector2(0.9, 2.2)
const MARK_LIFT: float = 0.05
## How far (m) under a hit the ground is looked for, and how steep it can be.
const GROUND_PROBE: float = 2.2
const FLATTEST: float = 0.5
## The light of a hit: its strength and range against the size, and how long it lasts (s).
const LIGHT_ENERGY: float = 2.6
## Pale green light on grass burns to white: the wind throws less of it.
const WIND_LIGHT: float = 0.7
const LIGHT_METRES: float = 4.2
const LIGHT_SECONDS: float = 0.26
const GRAIN_BOX: AABB = AABB(Vector3.ONE * -9.0, Vector3.ONE * 18.0)

static var _batches: Dictionary[int, MultiMesh] = {}
static var _dust_material: ShaderMaterial
static var _mark_mesh: PlaneMesh

var _is_thrown: bool = false
var _seconds: float = 0.0
var _mark_seconds: float = 1.0
var _light_energy: float = 0.0
var _dust: MultiMeshInstance3D = MultiMeshInstance3D.new()
var _mark: MeshInstance3D
var _light: OmniLight3D


func _init() -> void:
	if _dust_material == null:
		_dust_material = ShaderMaterial.new()
		_dust_material.shader = DUST

	_dust.multimesh = _batch(GRAINS[0])
	_dust.material_override = _dust_material
	_dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_dust.custom_aabb = GRAIN_BOX
	add_child(_dust)


## Only what was thrown has a life of its own: gathered, it lives as long as the charge.
func _ready() -> void:
	set_process(_is_thrown)


## Throws the grains out from point, leaning along way. size: against a small hit (about a metre).
static func scatter(
	context: Node, point: Vector3, way: Vector3, color: Color, size: float, kind: Kind
) -> SpellDust:
	var dust: SpellDust = SpellDust.new()

	dust.position = point
	dust._paint(color, kind)
	dust._dust.multimesh = _batch(GRAINS[int(size >= STRONG_FROM) + int(size >= GREAT_FROM)])
	dust._dust.set_instance_shader_parameter(&"reach", size)
	dust._dust.set_instance_shader_parameter(&"way", way.normalized())
	dust._shine(color, size, LIGHT_ENERGY * (WIND_LIGHT if kind == Kind.WIND else 1.0))
	dust._is_thrown = true
	context.get_tree().root.add_child(dust)

	return dust


## Some of the grains stay along the way the spell came by.
func along(trail: Vector3) -> SpellDust:
	_dust.set_instance_shader_parameter(&"trail", trail)

	return self


## The mark on the ground under it, that many metres of radius; none over a hole or a wall.
func mark(radius: float) -> SpellDust:
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		global_position + Vector3.UP * 0.4,
		global_position + Vector3.DOWN * GROUND_PROBE,
		Destruction.WORLD_LAYER
	)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)

	if hit.is_empty() or hit.normal.y < FLATTEST:
		return self

	_mark = _ground_mark()
	_mark.set_instance_shader_parameter(&"tint", _dust.get_instance_shader_parameter(&"tint"))
	_mark.set_instance_shader_parameter(&"kind", _dust.get_instance_shader_parameter(&"kind"))
	_mark.set_instance_shader_parameter(&"seed", randf())
	_mark_seconds = clampf(radius * 0.7, MARK_SECONDS.x, MARK_SECONDS.y)
	add_child(_mark)
	_mark.global_transform = Transform3D(
		Basis(Quaternion(Vector3.UP, hit.normal)).scaled_local(Vector3.ONE * radius * 2.0),
		hit.position + hit.normal * MARK_LIFT
	)

	return self


## Round the hand, drawn from `from` (from the hand): call every frame with the seconds held.
func gather(seconds: float, from: Vector3, reach: float, color: Color, kind: Kind) -> void:
	_paint(color, kind)
	_dust.multimesh = _batch(GRAINS[1] if reach < STRONG_FROM else GRAINS[2])
	_dust.set_instance_shader_parameter(&"gathering", true)
	_dust.set_instance_shader_parameter(&"age", seconds)
	_dust.set_instance_shader_parameter(&"reach", reach)
	_dust.set_instance_shader_parameter(&"way", from)


## The grains and the mark, still, to compile the shaders while the level loads.
static func sample(color: Color) -> SpellDust:
	var dust: SpellDust = SpellDust.new()

	dust._paint(color, Kind.STARS)
	dust._mark = _ground_mark()
	dust.add_child(dust._mark)

	return dust


func _process(delta: float) -> void:
	_seconds += delta
	_dust.set_instance_shader_parameter(&"age", _seconds)
	_dust.visible = _seconds < SCATTER_SECONDS

	if _mark != null:
		_mark.set_instance_shader_parameter(&"progress", minf(_seconds / _mark_seconds, 1.0))

	if _light != null:
		_light.light_energy = _light_energy * pow(maxf(1.0 - _seconds / LIGHT_SECONDS, 0.0), 2.0)
		_light.visible = _light.light_energy > 0.0

	if _seconds >= SCATTER_SECONDS and (_mark == null or _seconds >= _mark_seconds):
		queue_free()


func _paint(color: Color, kind: Kind) -> void:
	_dust.set_instance_shader_parameter(&"tint", color)
	_dust.set_instance_shader_parameter(&"kind", int(kind))


func _shine(color: Color, size: float, energy: float) -> void:
	_light = OmniLight3D.new()
	_light_energy = energy * size
	_light.light_color = color
	_light.light_energy = _light_energy
	_light.omni_range = LIGHT_METRES * sqrt(size)
	add_child(_light)


static func _ground_mark() -> MeshInstance3D:
	var mark_node: MeshInstance3D = MeshInstance3D.new()

	if _mark_mesh == null:
		var material: ShaderMaterial = ShaderMaterial.new()

		material.shader = GROUND
		_mark_mesh = PlaneMesh.new()
		_mark_mesh.size = Vector2.ONE
		_mark_mesh.material = material

	mark_node.mesh = _mark_mesh
	mark_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	return mark_node


static func _batch(grains: int) -> MultiMesh:
	if _batches.has(grains):
		return _batches[grains]

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	var batch: MultiMesh = MultiMesh.new()

	rng.seed = 4127
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_custom_data = true
	batch.mesh = QuadMesh.new()
	batch.instance_count = grains

	for index in grains:
		batch.set_instance_transform(index, Transform3D.IDENTITY)
		batch.set_instance_custom_data(
			index, Color(rng.randf(), rng.randf(), rng.randf(), rng.randf())
		)

	_batches[grains] = batch

	return batch
