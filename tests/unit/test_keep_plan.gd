extends GutTest
## A planta da masmorra das armaduras vivas (KeepPlan), só os dados: chega-se a toda alavanca com a
## grade dela ainda fechada, as torres têm os cantos chanfrados, e armaduras, baús e luzes ficam no
## que foi pedido. Quem anda por ela montada é test_armor_keep.


## Só com o que abre por dentro: cada volta alcança mais alavancas, até não sobrar grade nem cômodo.
func test_every_lever_is_reached_with_its_own_gate_still_shut() -> void:
	var walk: KeepWalk = KeepWalk.new(KeepPlan.read())
	var reached: Dictionary[String, bool] = {}

	assert_eq(walk.plan.gates.size(), 3)

	for gate in walk.plan.gates:
		walk.plan.gates.keys().map(func(one: Vector3i) -> void: walk.unlocked[one] = true)
		walk.unlocked.erase(gate)
		reached = _rooms_reached(walk)
		assert_true(reached.has(walk.plan.gates[gate]), "lever of %s" % walk.plan.gates[gate])

	walk.unlocked.clear()

	for gate in walk.plan.gates:
		reached = _rooms_reached(walk)
		(
			walk
			. plan
			. gates
			. keys()
			. filter(func(one: Vector3i) -> bool: return reached.has(walk.plan.gates[one]))
			. map(func(one: Vector3i) -> void: walk.unlocked[one] = true)
		)

	assert_eq(walk.unlocked.size(), 3, "every gate opens in the end")
	reached = _rooms_reached(walk)

	var missed: Array = walk.plan.rooms.filter(
		func(room: Dictionary) -> bool:
			return (
				not (room.has("sealed") or KeepPlan.is_lift(room)) and not reached.has(room["name"])
			)
	)

	assert_true(missed.is_empty(), str(missed))


## Eram 181 luzes na masmorra inteira: fogo ao lado de fogo aceso queima sem luz própria.
func test_fires_side_by_side_share_one_light() -> void:
	var fires: Dictionary[String, Array] = {
		"torch": [Vector3.ZERO, 0.4, 11.0], "brazier": [Vector3.ZERO, 1.3, 18.0]
	}
	var burning: Array = [
		["torch", Vector3(5, 0, 0), 0.0],
		["brazier", Vector3.ZERO, 0.0],
		["torch", Vector3(5, 6, 0), 0.0],
		["torch", Vector3(30, 0, 0), 0.0],
	]

	assert_eq(DungeonFlames.lights_of(burning, fires, 13.0).size(), 3, "the brazier, upstairs, far")
	assert_eq(DungeonFlames.lights_of(burning, fires, 0.0).size(), 4, "no gap, every fire")


func test_the_towers_have_their_corners_cut() -> void:
	var plan: KeepPlan = KeepPlan.read()

	for called: String in ["Gate wall", "Lift ring", "Tower top", "Drop tower", "Hidden tower"]:
		assert_gt(
			(
				plan
				. room_named(called)["cells"]
				. filter(func(cell: Vector3i) -> bool: return plan.cuts.has(cell))
				. size()
			),
			1,
			called
		)


func test_the_armors_stay_within_what_the_owner_asked() -> void:
	var plan: KeepPlan = KeepPlan.read()
	var sizes: Array = plan.data["posts"].map(
		func(post: Dictionary) -> int: return post["who"].size()
	)

	assert_between(sizes.reduce(func(sum: int, size: int) -> int: return sum + size, 0), 45, 60)
	assert_lte(sizes.max(), 4, "at most four wake together")
	assert_between(plan.data["chests"].size(), 15, 20)


## Os cômodos a que se chega a pé, por quedas, pelo elevador e pelas subidas ainda sem escada.
func _rooms_reached(walk: KeepWalk) -> Dictionary[String, bool]:
	var reached: Dictionary[String, bool] = {}
	var queue: Array = ["Gate wall"]

	while not queue.is_empty():
		var called: String = queue.pop_front()
		var fresh: Array = _rooms_from(walk, called).filter(
			func(one: String) -> bool: return not reached.has(one)
		)

		for one: String in fresh:
			reached[one] = true

		queue.append_array(fresh)

	return reached


func _rooms_from(walk: KeepWalk, called: String) -> Array:
	var data: Dictionary = walk.plan.data
	var found: Dictionary[String, bool] = {}
	var stops: Array = data["lift"]["stops"]

	for cell in walk.spread(walk.inside(walk.plan.room_named(called))):
		found[walk.plan.rooms[walk.plan.room_at(cell)]["name"]] = true

	return (
		found.keys()
		+ data["drops"].filter(_starts_at.bind(called)).map(_end_of)
		+ data["climbs"].filter(_starts_at.bind(called)).map(_end_of)
		+ (stops if called in stops else [])
	)


func _starts_at(link: Array, called: String) -> bool:
	return link[0] == called


func _end_of(link: Array) -> String:
	return link[1]
