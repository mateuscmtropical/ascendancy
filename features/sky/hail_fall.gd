class_name HailFall
extends Node3D
## Granizo em volta da câmera: as pedras que caem (um RainFall com a pedra no lugar do risco) e as
## que quicam no chão perto dela (art/shaders/hail_hop.gdshader). Quem anima é a placa; aqui só se
## mede, de vez em quando, o chão debaixo da câmera para a quicada acontecer em cima dele.

const STONES: int = 5000
const HOPS: int = 900
const BOX: Vector3 = Vector3(34.0, 22.0, 34.0)
const HOP_BOX: Vector3 = Vector3(22.0, 1.0, 22.0)
const STONE_MATERIAL: ShaderMaterial = preload("res://art/materials/hail.tres")
const HOP_MATERIAL: ShaderMaterial = preload("res://art/materials/hail_hop.tres")
const GROUND_CHECK_SECONDS: float = 0.15
## Mais alto que isto acima do chão não se vê pedra quicando.
const GROUND_REACH: float = 30.0

var _stones: RainFall = RainFall.new(STONES, BOX, STONE_MATERIAL)
var _hops: RainFall = RainFall.new(HOPS, HOP_BOX, HOP_MATERIAL)
var _share: float = 0.0
var _ground_wait: float = 0.0


func _ready() -> void:
	add_child(_stones)
	add_child(_hops)
	set_physics_process(false)


func _physics_process(delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()

	_ground_wait -= delta

	if _ground_wait > 0.0 or camera == null:
		return

	_ground_wait = GROUND_CHECK_SECONDS
	_lay_hops_under(camera.global_position)


## Cai com share (0 a 1) das pedras; 0 esconde tudo.
func fall(share: float) -> void:
	_share = share
	_stones.fall(share)
	set_physics_process(share > 0.0)

	if share <= 0.0:
		_hops.fall(0.0)


## Uma pedra que cai e uma que quica, para aquecer (EffectPrewarm).
func samples() -> Array[MultiMeshInstance3D]:
	return [_stones.sample(), _hops.sample()]


func _lay_hops_under(spot: Vector3) -> void:
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		spot, spot + Vector3.DOWN * GROUND_REACH, Destruction.WORLD_LAYER
	)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)

	_hops.fall(_share if hit else 0.0)

	if hit:
		HOP_MATERIAL.set_shader_parameter(&"ground_point", hit.position)
		HOP_MATERIAL.set_shader_parameter(&"ground_normal", hit.normal)
