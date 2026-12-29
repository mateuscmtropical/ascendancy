extends GutTest
## Bounds used for frustum culling must contain shader-moved vertices, not just the source XY quad.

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
		# Max displacement at the top: halo=3 plus (0.5+0.3*0.5)*2*kink_size=3.9.
		for angle in range(0, 360, 15):
			var across := Vector3.RIGHT.rotated(Vector3.UP, deg_to_rad(angle))
			var top := strike.global_position + strike.global_basis.y * 0.5
			for amount: float in [-6.9, -3.0, 3.0, 6.9]:
				if not box.has_point(top + across * half_width * amount):
					escapes += 1

	assert_eq(escapes, 0, "the strike mesh must cover the expanded halo in every azimuth")
