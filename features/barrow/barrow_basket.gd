class_name BarrowBasket
extends AnimatableBody3D
## O cesto pendurado atrás da Old Barrow, para embarcar com ela andando: rente ao chão ele espera
## quem vem correndo e pula dentro, sobe até o patamar e desce de novo com quem quiser sair.
## Elevador sem botão: entrou, ele vai para a outra ponta; vazio, espera onde o jogador está.

## Onde o piso para em cima e de onde a corda sai, no tronco dela.
const TOP: Vector3 = Vector3(5.2, 13.2, -20.6)
const HOOK: Vector3 = Vector3(5.2, 17.2, -20.4)
## Folga do chão embaixo: menor que o degrau que o herói sobe andando.
const GROUND_GAP: float = 0.16
const CLIMB_SPEED: float = 2.6
## Dentro há este tempo, ele sai (dá para desistir).
const WAIT_SECONDS: float = 0.7
const INSIDE_RADIUS: float = 1.15
const INSIDE_HEIGHT: Vector2 = Vector2(-0.4, 1.6)
const ROPE_TOP: float = 3.1
const ROPE_COLOR: Color = Color("b99b66")
const WALL_HEIGHT: float = 0.95
const SWING: float = 0.05
const CREAK: AudioStream = preload("res://art/audio/step_wood.tres")

## 0 no chão, 1 em cima.
var share: float = 0.0

var _goal: float = 0.0
var _inside_seconds: float = 0.0
var _rope: MeshInstance3D = MeshInstance3D.new()


func _init() -> void:
	var rope: CylinderMesh = CylinderMesh.new()
	var fiber: StandardMaterial3D = StandardMaterial3D.new()

	name = "Basket"
	sync_to_physics = false
	add_child((load("res://art/old_barrow/basket.gltf") as PackedScene).instantiate())
	_wall(Vector3(0.0, -0.08, 0.0), Vector3(2.0, 0.16, 2.0))
	_wall(Vector3(0.0, WALL_HEIGHT * 0.5, -1.05), Vector3(1.8, WALL_HEIGHT, 0.12))
	_wall(Vector3(-1.05, WALL_HEIGHT * 0.5, 0.0), Vector3(0.12, WALL_HEIGHT, 1.8))
	_wall(Vector3(1.05, WALL_HEIGHT * 0.5, 0.0), Vector3(0.12, WALL_HEIGHT, 1.8))
	rope.top_radius = 0.045
	rope.bottom_radius = 0.045
	rope.height = 1.0
	rope.radial_segments = 6
	rope.rings = 0
	fiber.albedo_color = ROPE_COLOR
	rope.material = fiber
	_rope.mesh = rope
	_rope.top_level = true
	add_child(_rope)


## Segue o tronco. ground_height é o chão debaixo dele; is_aboard, se o jogador está em cima dela.
func follow(
	delta: float, hull: Transform3D, ground_height: float, rider: Vector3, is_aboard: bool
) -> void:
	var top: Vector3 = hull * TOP
	var lift: float = maxf(top.y - ground_height - GROUND_GAP, 0.1)

	_choose_goal(delta, rider, is_aboard)
	share = move_toward(share, _goal, CLIMB_SPEED * delta / lift)
	# A boca dá para trás no chão (é de lá que se chega) e para a ponte em cima.
	global_transform = Transform3D(
		(
			Basis(Vector3.UP, hull.basis.get_euler().y + PI * (1.0 - smoothstep(0.3, 0.9, share)))
			* Basis(Vector3.RIGHT, SWING * hull.basis.z.y)
		),
		Vector3(top.x, lerpf(ground_height + GROUND_GAP, top.y, smoothstep(0.0, 1.0, share)), top.z)
	)
	_stretch_rope(hull * HOOK)


func is_inside(at: Vector3) -> bool:
	var local: Vector3 = at - global_position

	return (
		Vector2(local.x, local.z).length() < INSIDE_RADIUS
		and local.y > INSIDE_HEIGHT.x
		and local.y < INSIDE_HEIGHT.y
	)


func _choose_goal(delta: float, rider: Vector3, is_aboard: bool) -> void:
	var is_moving: bool = not is_equal_approx(share, _goal)

	if is_inside(rider):
		_inside_seconds += delta

		if _inside_seconds - delta < WAIT_SECONDS and _inside_seconds >= WAIT_SECONDS:
			_goal = 1.0 - roundf(share)
			Destruction.play_sound_at(CREAK, global_position, 20.0, self)

		return

	_inside_seconds = 0.0

	if not is_moving:
		_goal = 1.0 if is_aboard else 0.0


func _stretch_rope(hook: Vector3) -> void:
	var foot: Vector3 = global_position + Vector3.UP * ROPE_TOP
	var span: Vector3 = hook - foot

	_rope.global_transform = Transform3D(
		Basis(Quaternion(Vector3.UP, span.normalized())).scaled_local(
			Vector3(1.0, span.length(), 1.0)
		),
		(hook + foot) * 0.5
	)


func _wall(at: Vector3, size: Vector3) -> void:
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()

	box.size = size
	shape.shape = box
	shape.position = at
	add_child(shape)
