extends GutTest
## Bichos de pasto com vida (AnimalLife): apanham do golpe do mundo, fogem e, sem vida, tombam.

const COW: PackedScene = preload("res://art/town/farm/animals/cow.gltf")


func test_a_blow_hurts_the_cow_and_it_runs_away() -> void:
	var cow: FarmAnimal = _cow()
	var life: AnimalLife = cow.get_node("AnimalLife")

	await wait_frames(1)
	life.take_world_impact(_blow_at(cow, 40.0), Node3D.new())

	assert_lt(life.vitals.value(Vitals.Pool.HEALTH), AnimalLife.HEALTH_BY_MODEL[COW.resource_path])
	assert_true(cow._is_fleeing, "it runs from the blow")


func test_enough_blows_bring_it_down_and_it_leaves_the_blows_alone() -> void:
	var cow: FarmAnimal = _cow()
	var life: AnimalLife = cow.get_node("AnimalLife")

	await wait_frames(1)
	life.take_world_impact(_blow_at(cow, 5000.0), Node3D.new())

	assert_true(life.vitals.is_dead())
	assert_true(cow.is_down)
	assert_false(life.is_in_group(Destruction.WORLD_IMPACT_GROUP), "the body takes no more blows")


func _cow() -> FarmAnimal:
	var cow: FarmAnimal = FarmAnimal.new()

	cow.model_scene = COW
	cow.pen = Rect2(-20.0, -20.0, 40.0, 40.0)
	add_child_autofree(cow)

	return cow


func _blow_at(cow: FarmAnimal, energy: float) -> Impact:
	var chest: Vector3 = cow.global_position + Vector3.UP * cow.body_size.y * 0.5

	return Impact.new(chest + Vector3.BACK * 2.0, Vector3.FORWARD, 3.0, energy)
