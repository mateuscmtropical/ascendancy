extends GutTest
## O culling precisa conter os vértices que o shader move, e não só o quad XY original.

const SCENE: PackedScene = preload("res://features/destruction/explosion_effect.tscn")
const ARC_MATERIAL: Material = preload("res://art/vfx/arc_bolt.tres")
const EPS: float = 0.0001


func _visible_box(node: MeshInstance3D) -> AABB:
	var box: AABB = node.custom_aabb if node.custom_aabb.has_volume() else node.mesh.get_aabb()
	return (node.global_transform * box).grow(EPS)


func test_all_charge_arcs_fit_when_the_camera_orbits_the_stack() -> void:
	var effect: ExplosionEffect = add_child_autofree(SCENE.instantiate())
	effect.play_charge(1.0)
	var stack: MagicCircleStack = effect.get_node("Charge/Circles")
	stack.set_charge(1.0)
	var count: int = 0
	var escapes: int = 0

	for child in stack.get_children():
		var arc := child as MeshInstance3D
		if not arc or arc.get_active_material(0) != ARC_MATERIAL:
			continue
		count += 1
		var box: AABB = _visible_box(arc)
		var half_width: float = arc.global_basis.x.length() * 0.5
		var half_height: float = arc.global_basis.y.length() * 0.5
		for angle in range(0, 360, 15):
			var ray := Vector3.RIGHT.rotated(Vector3.UP, deg_to_rad(angle)) * half_width
			for sign_y: float in [-1.0, 1.0]:
				if not box.has_point(arc.global_position + ray + Vector3.UP * half_height * sign_y):
					escapes += 1

	assert_eq(count, 22, "measuring the live quads between all twelve rings")
	assert_eq(escapes, 0, "rotated edges must not disappear before their centers")


func test_strike_box_contains_halo_and_noise_bend_at_both_energies() -> void:
	var effect: ExplosionEffect = add_child_autofree(SCENE.instantiate())
	var strike: MeshInstance3D = effect.get_node("Strike")
	var escapes: int = 0

	for energy in [ExplosionEffect.WEAK_ENERGY, ExplosionEffect.STRONG_ENERGY]:
		effect.play_strike(energy, 1.0)
		var half_width: float = strike.global_basis.x.length()
		var box: AABB = _visible_box(strike)
		# No topo: halo=3 + (0.5 + 0.3*0.5)*2*kink_size=3.9.
		for angle in range(0, 360, 15):
			var across := Vector3.RIGHT.rotated(Vector3.UP, deg_to_rad(angle))
			var top := strike.global_position + strike.global_basis.y * 0.5
			for amount: float in [-6.9, -3.0, 3.0, 6.9]:
				if not box.has_point(top + across * half_width * amount):
					escapes += 1

	assert_eq(escapes, 0, "the strike mesh must cover the expanded halo in every azimuth")


func test_an_offscreen_strike_center_does_not_cull_a_visible_side_of_the_bolt() -> void:
	var effect: ExplosionEffect = add_child_autofree(SCENE.instantiate())
	effect.play_strike(ExplosionEffect.STRONG_ENERGY, 1.0)
	var strike: MeshInstance3D = effect.get_node("Strike")
	var camera := Camera3D.new()
	var viewport := SubViewport.new()
	viewport.size = Vector2i(960, 540)
	add_child_autofree(viewport)
	viewport.add_child(camera)
	camera.global_position = strike.global_position + Vector3.RIGHT * 100.0
	var halo_point := strike.global_position + Vector3.BACK * strike.global_basis.x.length() * 2.0
	var offcenter: int = 0
	var discarded: int = 0

	for yaw in range(20, 85):
		var forward := Vector3.LEFT.rotated(Vector3.UP, deg_to_rad(yaw))
		camera.look_at(camera.global_position + forward, Vector3.UP)
		if camera.is_position_in_frustum(strike.global_position):
			continue
		if camera.is_position_in_frustum(halo_point):
			offcenter += 1
			if _outside_frustum(_visible_box(strike), camera.get_frustum()):
				discarded += 1

	assert_gt(offcenter, 0, "the camera sweep must include views of the edge alone")
	assert_eq(discarded, 0, "frustum culling must retain a bolt whose side is on screen")


func _outside_frustum(box: AABB, planes: Array[Plane]) -> bool:
	for plane in planes:
		var all_outside := true
		for corner in range(8):
			if not plane.is_point_over(box.get_endpoint(corner)):
				all_outside = false
				break
		if all_outside:
			return true
	return false


func test_the_flash_core_remains_visible_when_a_side_on_camera_turns_past_it() -> void:
	var effect: ExplosionEffect = add_child_autofree(SCENE.instantiate())
	effect.play_blast(ExplosionEffect.WEAK_ENERGY)
	var flash: MeshInstance3D = effect.get_node("Blast/Flash")
	var viewport := SubViewport.new()
	viewport.size = Vector2i(960, 540)
	add_child_autofree(viewport)
	var camera := Camera3D.new()
	viewport.add_child(camera)
	var radius: float = flash.mesh.get_aabb().size.x * flash.global_basis.x.length() * 0.5
	camera.global_position = flash.global_position + Vector3.RIGHT * (4.0 * radius)
	var offcenter: int = 0
	var discarded: int = 0

	for yaw in range(30, 86):
		camera.look_at(camera.global_position + Vector3.LEFT.rotated(Vector3.UP, deg_to_rad(yaw)))
		if camera.is_position_in_frustum(flash.global_position):
			continue
		# Raio normalizado 0,25 está no miolo claro (o core só zera em 0,45).
		var lateral := camera.global_basis.x * (0.25 * radius)
		if not (
			camera.is_position_in_frustum(flash.global_position + lateral)
			or camera.is_position_in_frustum(flash.global_position - lateral)
		):
			continue
		offcenter += 1
		if _outside_frustum(_visible_box(flash), camera.get_frustum()):
			discarded += 1

	assert_gt(offcenter, 0, "sweep crossed the visible core with its center offscreen")
	assert_eq(discarded, 0, "the lit core of the flash cannot be discarded")
