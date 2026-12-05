class_name CreatureArrow
extends Node3D
## Flecha do goblin arqueiro: voa reto até onde o alvo estava ao soltar (dá para sair da frente,
## rolar ou erguer o escudo) e lá acerta pelo grupo world_impact, com o arqueiro como autor.

const SPEED: float = 28.0
const HIT_RADIUS: float = 0.9
const LENGTH: float = 0.8
const COLOR: Color = Color(0.35, 0.22, 0.1)

var shooter: Node3D
var energy: float = 0.0
var target: Vector3


func _ready() -> void:
	var shaft: MeshInstance3D = MeshInstance3D.new()
	var mesh: BoxMesh = BoxMesh.new()
	var material: StandardMaterial3D = StandardMaterial3D.new()

	mesh.size = Vector3(0.05, 0.05, LENGTH)
	material.albedo_color = COLOR
	mesh.material = material
	shaft.mesh = mesh
	shaft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shaft)
	look_at(target, Vector3.UP, true)


func _physics_process(delta: float) -> void:
	var step: float = SPEED * delta
	var to_target: Vector3 = target - global_position

	if to_target.length() > step:
		global_position += to_target.normalized() * step

		return

	_land(to_target.normalized())


func _land(direction: Vector3) -> void:
	var impact: Impact = Impact.new(target, direction, HIT_RADIUS, energy)

	if is_instance_valid(shooter):
		get_tree().call_group(Destruction.WORLD_IMPACT_GROUP, &"take_world_impact", impact, shooter)

	queue_free()
