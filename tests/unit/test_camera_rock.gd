extends GutTest
## Encostado na rocha de uma caverna, o braço do ombro já nasce dentro dela, e a esfera do braço de
## trás passava para o outro lado: a tela ficava tapada ou mostrava o lado de fora. A câmera fica
## sempre do lado da cabeça dele.

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const SETTLE_FRAMES: int = 4


func test_the_camera_stays_on_his_side_of_the_rock() -> void:
	for lean: float in [0.05, 0.2, 0.4, 0.7]:
		for near: float in [0.2, 0.3, 0.45]:
			var wall: StaticBody3D = _rock(near, lean)
			var hero: PlayerController = PLAYER_SCENE.instantiate()
			var eye: Vector3

			add_child(wall)
			add_child(hero)
			hero.set_physics_process(false)
			hero.make_camera_current()
			await wait_physics_frames(SETTLE_FRAMES)
			# O que a tela mostra: os braços andam na física e a lente é acertada no quadro.
			(hero.get_node(^"CameraYaw") as PlayerCamera)._process(0.0)
			eye = wall.to_local(hero.get_viewport().get_camera_3d().global_position)
			assert_lt(eye.x, 0.0, "a rock %.2f m to his right, leaning %.2f" % [near, lean])
			hero.free()
			wall.free()


## Uma face só, virada para ele, como a pele da caverna: à direita e fechando atrás dele.
func _rock(near: float, lean: float) -> StaticBody3D:
	var body: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	var skin: ConcavePolygonShape3D = ConcavePolygonShape3D.new()
	var low: Vector3 = Vector3(0.0, -1.0, 12.0)
	var high: Vector3 = Vector3(0.0, 6.0, -12.0)
	var corners: Array[Vector3] = [
		low, Vector3(0.0, high.y, low.z), high, Vector3(0.0, low.y, high.z)
	]

	skin.set_faces(
		PackedVector3Array([corners[0], corners[2], corners[1], corners[0], corners[3], corners[2]])
	)
	skin.backface_collision = false
	shape.shape = skin
	body.add_child(shape)
	body.position.x = near
	body.rotation.y = -lean

	return body
