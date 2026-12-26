class_name CreatureArrow
extends Node3D
## Flecha do goblin arqueiro: voa reto até onde o alvo estava ao soltar (dá para sair da frente,
## rolar ou erguer o escudo) e lá acerta pelo grupo world_impact, com o arqueiro como autor.

const SPEED: float = 28.0
const HIT_RADIUS: float = 0.9
## Maior que a da mão (ArcheryKit), para se ver chegar.
const SIZE: float = 1.6
## O risco no ar atrás da flecha e do caco.
const STREAK: Color = Color(0.85, 0.9, 1.0, 0.16)
const STREAK_WIDTH: float = 0.03

var shooter: Node3D
var energy: float = 0.0
var target: Vector3
## O que voa; sem nada, a flecha.
var shape: Mesh


## Solta uma flecha de from até target, ao lado do arqueiro na cena.
static func loose(
	from_shooter: Node3D, from: Vector3, to: Vector3, blow_energy: float, mesh: Mesh = null
) -> void:
	var arrow: CreatureArrow = CreatureArrow.new()

	arrow.shooter = from_shooter
	arrow.energy = blow_energy
	arrow.shape = mesh
	arrow.target = to
	arrow.position = from
	from_shooter.get_parent().add_child(arrow)


func _ready() -> void:
	var shaft: MeshInstance3D = MeshInstance3D.new()

	if shape == null:
		shaft.mesh = ArcheryKit.arrow()
		shaft.scale = Vector3.ONE * SIZE
	else:
		# O caco aponta para +Y; o voo é para +Z.
		shaft.mesh = shape
		shaft.rotation.x = PI * 0.5

	shaft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shaft)
	add_child(ShotStreak.new(STREAK, STREAK_WIDTH))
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
		Destruction.strike(impact, shooter)

	queue_free()
