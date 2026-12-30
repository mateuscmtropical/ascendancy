extends GutTest
## A guarnição dos postos: só nos que os bandidos não tomaram, acordada perto do jogador, de
## armadura e com as rotinas (sentinela, treino, ronda).

const FLOOR_HEIGHT: float = 12.0
## Duas no portão, três no alto, dois no treino, o oficial, três nos afazeres e dois de ronda.
const STRENGTH: int = 13

var _garrison: PostGarrison
var _listener: Node3D


func before_each() -> void:
	_listener = add_child_autofree(Node3D.new())
	_garrison = PostGarrison.new()
	_garrison.listener = _listener
	_garrison.places = PlaceCrew.places_of(
		WildsPlace.Kind.POST, WildsPlace.all_of(FloorLayout.of_floor(1))
	)
	_garrison.ground = func(_x: float, _z: float) -> float: return FLOOR_HEIGHT
	add_child_autofree(_garrison)


func test_only_the_posts_still_held_have_soldiers() -> void:
	assert_eq(_garrison.places.size(), 2)
	assert_true(
		_garrison.places.all(
			func(post: WildsPlace) -> bool: return post.kind == WildsPlace.Kind.POST
		)
	)


func test_the_garrison_wakes_near_the_player_and_goes_when_he_leaves() -> void:
	_garrison.look_around()
	assert_eq(_garrison.members().size(), 0, "longe não há ninguém")

	await _stand_in_post()
	assert_eq(_garrison.members().size(), STRENGTH)

	_garrison.look_around()
	assert_eq(_garrison.members().size(), STRENGTH, "não dobra")

	_listener.global_position = Vector3.ZERO
	_garrison.look_around()
	await wait_physics_frames(2)
	assert_eq(_garrison.members().size(), 0)


## O teleporte do mapa troca de posto na mesma olhada: a guarnição nova não some com a velha.
func test_jumping_from_post_to_post_finds_the_other_garrison_whole() -> void:
	for post: WildsPlace in [_garrison.places[1], _garrison.places[0], _garrison.places[1]]:
		_listener.global_position = Vector3(post.center.x, 0.0, post.center.y)
		_garrison.look_around()
		await wait_process_frames(STRENGTH + 5)

		assert_eq(_garrison.members().size(), STRENGTH, post.name)


func test_soldiers_wear_iron_and_only_the_officer_shows_his_hair() -> void:
	var bare: Array

	await _stand_in_post()
	bare = _garrison.members().filter(
		func(soldier: PostSoldier) -> bool: return not soldier.has_helmet
	)

	assert_eq(bare.size(), 1)
	assert_true(_garrison.members().all(_has_breastplate))

	for soldier: PostSoldier in _garrison.members():
		var strands: Array = soldier.model().skeleton().get_children().filter(PlayerOutfit.is_hair)

		assert_false(strands.is_empty())
		assert_eq(strands[0].visible, not soldier.has_helmet, "the helmet hides the hair")


func test_the_rounds_walk_inside_the_wall_on_the_ground() -> void:
	var walkers: Array
	var starts: Array

	await _stand_in_post()
	walkers = _garrison.members().filter(
		func(soldier: PostSoldier) -> bool: return not soldier.beat.is_empty()
	)
	starts = walkers.map(func(soldier: PostSoldier) -> Vector3: return soldier.global_position)
	await wait_seconds(1.5)

	assert_eq(walkers.size(), 2)

	for index in walkers.size():
		var here: Vector3 = walkers[index].global_position
		var start: Vector3 = starts[index]

		assert_gt(Vector2(here.x - start.x, here.z - start.z).length(), 1.0, "andou")
		assert_almost_eq(here.y, FLOOR_HEIGHT, 0.01)
		assert_true(_garrison.places[0].core().grow(-8.0).has_point(Vector2(here.x, here.z)))


func test_three_lookouts_stand_up_on_the_wall_and_the_tower() -> void:
	var heights: Array

	await _stand_in_post()
	heights = (
		_garrison
		. members()
		. map(func(one: PostSoldier) -> float: return one.global_position.y - FLOOR_HEIGHT)
		. filter(func(height: float) -> bool: return height > 1.0)
	)
	heights.sort()

	assert_eq(heights.size(), 3)
	assert_almost_eq(heights[0], WatchPost.WALK, 0.05)
	assert_almost_eq(heights[2], WatchPost.TOP, 0.05)


func test_the_drill_swaps_roles_after_three_blows() -> void:
	assert_eq(range(7).map(SoldierDrill.striker_of), [0, 0, 0, 1, 1, 1, 0])


func test_the_sentry_spear_stands_on_the_ground() -> void:
	var sentry: PostSoldier
	var spear: Node3D

	await _stand_in_post()
	sentry = _garrison.members().filter(_has_spear)[0]
	spear = sentry.find_child("lanca*", true, false)

	assert_gt(spear.global_basis.y.normalized().dot(Vector3.UP), 0.98)
	assert_does_not_have(sentry.model().fidget_choices, IdleGestures.Gesture.STRETCH)
	assert_does_not_have(sentry.model().fidget_choices, IdleGestures.Gesture.ROLL_SHOULDERS)


func test_the_garrison_comes_in_one_soldier_a_frame() -> void:
	var post: WildsPlace = _garrison.places[0]

	_listener.global_position = Vector3(post.center.x, 0.0, post.center.y)
	_garrison.look_around()

	assert_eq(_garrison.members().size(), 0)

	await wait_process_frames(2)

	assert_between(_garrison.members().size(), 1, 3)


func test_far_capes_hang_still() -> void:
	var sways: Array[Node]

	await _stand_in_post()
	_garrison.look_around()
	sways = _garrison.find_children("*", "ApparelSway", true, false)

	assert_eq(sways.size(), STRENGTH)
	assert_true(sways.all(func(sway: ApparelSway) -> bool: return sway.active))

	_listener.global_position.x += PostGarrison.SEEN_DISTANCE + 65.0
	_garrison.look_around()

	assert_false(sways.any(func(sway: ApparelSway) -> bool: return sway.active))


func _stand_in_post() -> void:
	var post: WildsPlace = _garrison.places[0]

	_listener.global_position = Vector3(post.center.x, 0.0, post.center.y)
	_garrison.look_around()
	# One recruit a frame: the soldiers and the drill between the two fencers.
	await wait_process_frames(STRENGTH + 5)


func _has_spear(soldier: PostSoldier) -> bool:
	return soldier.arm == PostSoldier.Arm.SPEAR


func _has_breastplate(soldier: PostSoldier) -> bool:
	return soldier.model().skeleton().get_children().any(
		func(child: Node) -> bool:
			return child is MeshInstance3D and child.name.to_lower().contains("peitoral")
	)
