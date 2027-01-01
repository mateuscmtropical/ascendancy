extends GutTest
## Os postes da praça: globo apagado de dia e quente de noite, e luz que chega ao calçamento.

const LAMPS: Array[PackedScene] = [
	preload("res://features/hub/props/lamp_post.tscn"),
	preload("res://features/hub/props/lamp_candelabra.tscn"),
]
const GLOBE: Material = preload("res://art/materials/lamp_globe.tres")


func test_every_lamp_wears_the_globe_that_lights_up_at_night() -> void:
	for scene in LAMPS:
		var lamp: Node = autofree(scene.instantiate())
		var materials: Array[Material] = []

		for body: MeshInstance3D in lamp.find_children("*", "MeshInstance3D", true, false):
			for surface in body.mesh.get_surface_count():
				materials.append(body.mesh.surface_get_material(surface))

		assert_true(materials.has(GLOBE), lamp.name)


func test_the_light_is_warm_and_stops_costing_far_away() -> void:
	for scene in LAMPS:
		var lamp: Node = autofree(scene.instantiate())
		var light: OmniLight3D = lamp.get_node("Light")

		assert_gt(light.light_color.r, light.light_color.b * 2.0, "warm")
		assert_true(light.is_in_group(DayNightCycle.NIGHT_LIGHTS_GROUP))
		assert_true(light.distance_fade_enabled)
		assert_false(light.shadow_enabled)
