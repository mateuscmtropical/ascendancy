extends GutTest
## Sombra de contato: a conta da lente leva um ponto do mundo ao lugar dele na tela e de volta, a
## luz chega ao shader no espaço da câmera, e sem sol nem lua o efeito para.

const SIZE: Vector2i = Vector2i(1920, 1080)

var _world: WorldEnvironment
var _sun: DirectionalLight3D


func before_each() -> void:
	_world = add_child_autofree(WorldEnvironment.new())
	_sun = add_child_autofree(DirectionalLight3D.new())


func test_the_lens_numbers_bring_a_seen_point_back() -> void:
	var lens: Projection = Projection.create_perspective(70.0, 16.0 / 9.0, 0.05, 1000.0)
	var turned: Projection = Projection.create_depth_correction(true) * lens
	var numbers: PackedFloat32Array = ContactShadow.numbers_of(
		SIZE, turned, Basis.IDENTITY, Vector3.UP, 0.5
	)

	for spot: Vector3 in [Vector3(0.4, -1.2, -3.0), Vector3(-6.0, 2.0, -20.0)]:
		var clip: Vector4 = turned * Vector4(spot.x, spot.y, spot.z, 1.0)
		var seen: Vector3 = Vector3(clip.x, clip.y, clip.z) / clip.w
		var away: float = numbers[11] / (seen.z + numbers[10])
		var back: Vector3 = Vector3(
			(seen.x + numbers[2]) * away / numbers[0],
			(seen.y + numbers[3]) * away / numbers[1],
			-away
		)

		assert_almost_eq(back, spot, Vector3.ONE * 0.01)


func test_the_light_turns_with_the_camera() -> void:
	var camera: Basis = Basis(Vector3.UP, PI * 0.5)
	var numbers: PackedFloat32Array = ContactShadow.numbers_of(
		SIZE, Projection.IDENTITY, camera, camera.z, 0.5
	)

	assert_almost_eq(Vector3(numbers[4], numbers[5], numbers[6]), Vector3.BACK, Vector3.ONE * 0.001)


func test_the_world_tells_the_effect_where_its_light_is() -> void:
	var compositor: WorldCompositor = WorldCompositor.new(_world, _sun)

	add_child(compositor)
	_sun.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	_sun.light_energy = 1.0
	compositor._process(0.0)

	assert_has(_world.compositor.compositor_effects, ContactShadow.shared())
	assert_has(_world.compositor.compositor_effects, MotionBlur.shared())
	assert_eq(ContactShadow.shared().light_share, 1.0)
	assert_almost_eq(ContactShadow.shared().toward_light, Vector3.UP, Vector3.ONE * 0.001)

	_sun.visible = false
	compositor._process(0.0)
	assert_eq(ContactShadow.shared().light_share, 0.0, "underground")

	_sun.visible = true
	compositor._process(0.0)
	compositor.free()
	assert_eq(ContactShadow.shared().light_share, 0.0, "world gone")
