class_name AnimalLife
extends Node3D
## Vida dos bichos de pasto (vaca, porco, cavalo, zebra; pedido do dono): filho do FarmAnimal,
## apanha de qualquer golpe do mundo (grupo world_impact de Destruction.strike, o mesmo caminho dos
## bichos de luta), mostra a barra de vida dos bichos (creature_bar.gdshader) por BAR_SECONDS, faz
## o bicho fugir de quem bateu e, sem vida, o tomba de lado, afunda e some.

signal died

## Vida de cada bicho pelo modelo, na escala dos bichos de luta (CreatureStats.HEALTH_BY_SPECIES:
## javali 120).
const HEALTH_BY_MODEL: Dictionary[String, float] = {
	"res://art/town/farm/animals/cow.gltf": 140.0,
	"res://art/town/farm/animals/horse.gltf": 160.0,
	"res://art/town/farm/animals/pig.gltf": 70.0,
	"res://art/town/farm/animals/zebra.gltf": 140.0,
}
const DEFAULT_HEALTH: float = 100.0
const BAR_SECONDS: float = 4.0
const BAR_SIZE: Vector2 = Vector2(1.0, 0.12)
const BAR_ABOVE: float = 0.45
const FALL_SECONDS: float = 0.6
const SINK_SECONDS: float = 1.6
const SINK_DEPTH: float = 1.6

## Um material para todas as barras (o cheio e a cor vão por instância).
static var _bar_material: ShaderMaterial

var vitals: Vitals = Vitals.new()

var _animal: FarmAnimal
var _bar: MeshInstance3D = MeshInstance3D.new()
var _bar_left: float = 0.0


func _ready() -> void:
	_animal = get_parent() as FarmAnimal
	vitals.max_by_pool = {Vitals.Pool.HEALTH: _health_of(_animal)}
	vitals.regen_by_pool = {}
	add_child(vitals)
	vitals.refill()
	vitals.died.connect(_fall)
	add_to_group(Destruction.WORLD_IMPACT_GROUP)
	_build_bar()
	set_process(false)


## Só roda com a barra à mostra.
func _process(delta: float) -> void:
	_bar_left = maxf(_bar_left - delta, 0.0)
	_bar.visible = _bar_left > 0.0
	set_process(_bar.visible)


func take_world_impact(impact: Impact, context: Node3D) -> void:
	var chest: Vector3 = _animal.global_position + Vector3.UP * _animal.body_size.y * 0.5
	var toward: Vector3 = impact.nearest_point_to(chest) - chest
	var reach: float = maxf(_animal.body_size.x, _animal.body_size.z) * 0.5
	var damage: float = Vitals.damage_from_energy(
		impact.energy_at(chest + toward.limit_length(reach))
	)

	if damage <= 0.0 or vitals.is_dead() or BlowAuthor.of(context) is Creature:
		return

	vitals.take_damage(damage)
	_bar_left = BAR_SECONDS
	set_process(true)
	_bar.set_instance_shader_parameter(&"fill", vitals.share(Vitals.Pool.HEALTH))
	_bar.set_instance_shader_parameter(
		&"fill_color", CreatureBody.health_color(vitals.share(Vitals.Pool.HEALTH))
	)

	if not vitals.is_dead():
		_animal.flee_from(impact.origin)


static func _health_of(animal: FarmAnimal) -> float:
	var path: String = animal.model_scene.resource_path if animal.model_scene != null else ""

	return HEALTH_BY_MODEL.get(path, DEFAULT_HEALTH)


func _fall() -> void:
	var tween: Tween = _animal.create_tween()

	remove_from_group(Destruction.WORLD_IMPACT_GROUP)
	_bar_left = 0.0
	_bar.visible = false
	_animal.is_down = true
	_animal.set_physics_process(false)
	_animal.collision_layer = 0
	died.emit()
	tween.tween_property(_animal, ^"rotation:z", PI * 0.5, FALL_SECONDS).set_ease(Tween.EASE_IN)
	(
		tween
		. tween_property(_animal, ^"position:y", _animal.position.y - SINK_DEPTH, SINK_SECONDS)
		. set_delay(0.8)
	)
	tween.tween_callback(_animal.queue_free)


func _build_bar() -> void:
	var quad: QuadMesh = QuadMesh.new()

	if _bar_material == null:
		_bar_material = ShaderMaterial.new()
		_bar_material.shader = CreatureBody.BAR_SHADER

	quad.size = BAR_SIZE
	quad.material = _bar_material
	_bar.mesh = quad
	_bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bar.position.y = _animal.body_size.y + BAR_ABOVE
	_bar.visible = false
	add_child(_bar)
