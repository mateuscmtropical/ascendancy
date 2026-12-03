extends GutTest
## Morador, bicho e carroça longe de todos param e voltam de onde estavam (DistantRest).

const FAR_AWAY: Vector3 = Vector3(DistantRest.REST_DISTANCE + 10.0, 0.0, 0.0)


func test_those_far_from_the_camera_rest_and_come_back_where_they_were() -> void:
	var town: Node3D = add_child_autofree(Node3D.new())
	var carriage: Carriage = Carriage.new()
	var rest: DistantRest = autofree(DistantRest.new())
	var travelled: float

	carriage.route = PackedVector3Array([Vector3.ZERO, Vector3(40.0, 0.0, 0.0)])
	town.add_child(carriage)
	rest.groups.assign([town])
	await wait_physics_frames(5)

	assert_gt(carriage.get_travelled(), 0.0, "perto ela anda")

	rest.settle_from(FAR_AWAY)
	travelled = carriage.get_travelled()
	await wait_physics_frames(5)
	assert_eq(carriage.get_travelled(), travelled, "longe ela para")

	rest.settle_from(Vector3.ZERO)
	await wait_physics_frames(5)
	assert_gt(carriage.get_travelled(), travelled, "e segue quando alguém chega")


## O desvio da navegação segue chamando quem não processa mais: sem soltar o agente, ele andaria.
func test_a_resting_villager_stays_where_they_stopped() -> void:
	var npc: WalkingNpc = load("res://features/hub/walking_npc.tscn").instantiate()
	var agent: NavigationAgent3D = npc.get_node("NavigationAgent3D")

	npc.body_scene = load("res://art/characters/villager_female.gltf")
	npc.route = PackedVector3Array([Vector3.ZERO, Vector3(10.0, 0.0, 0.0)])
	add_child_autofree(npc)
	assert_true(agent.avoidance_enabled)

	npc.process_mode = Node.PROCESS_MODE_DISABLED
	assert_false(agent.avoidance_enabled)

	npc.process_mode = Node.PROCESS_MODE_INHERIT
	assert_true(agent.avoidance_enabled)
