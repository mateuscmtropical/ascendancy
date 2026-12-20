extends GutTest
## A guarnição dos postos: só nos que os bandidos não tomaram, acordada perto do jogador, de
## armadura e com as rotinas (sentinela, treino, ronda).

const FLOOR_HEIGHT: float = 12.0

var _garrison: PostGarrison
var _listener: Node3D


func before_each() -> void:
	_listener = add_child_autofree(Node3D.new())
	_garrison = PostGarrison.new()
	_garrison.listener = _listener
	_garrison.posts = PostGarrison.held_posts(WildsPlace.all_of(FloorLayout.of_floor(1)))
	_garrison.ground = func(_x: float, _z: float) -> float: return FLOOR_HEIGHT
	add_child_autofree(_garrison)


func test_only_the_posts_still_held_have_soldiers() -> void:
	assert_eq(_garrison.posts.size(), 2)
	assert_true(
		_garrison.posts.all(
			func(post: WildsPlace) -> bool: return post.kind == WildsPlace.Kind.POST
		)
	)


func test_the_garrison_wakes_near_the_player_and_goes_when_he_leaves() -> void:
	_garrison.look_around()
	assert_eq(_garrison.soldiers().size(), 0, "longe não há ninguém")

	_stand_in_post()
	assert_eq(_garrison.soldiers().size(), 7)

	_garrison.look_around()
	assert_eq(_garrison.soldiers().size(), 7, "não dobra")

	_listener.global_position = Vector3.ZERO
	_garrison.look_around()
	await wait_physics_frames(2)
	assert_eq(_garrison.soldiers().size(), 0)


func test_soldiers_wear_iron_and_only_the_officer_shows_his_hair() -> void:
	var bare: Array

	_stand_in_post()
	bare = _garrison.soldiers().filter(
		func(soldier: PostSoldier) -> bool: return not soldier.has_helmet
	)

	assert_eq(bare.size(), 1)
	assert_true(_garrison.soldiers().all(_has_breastplate))


func test_the_rounds_walk_inside_the_wall_on_the_ground() -> void:
	var walkers: Array
	var starts: Array

	_stand_in_post()
	walkers = _garrison.soldiers().filter(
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
		assert_true(_garrison.posts[0].core().grow(-8.0).has_point(Vector2(here.x, here.z)))


func test_the_drill_swaps_roles_after_three_blows() -> void:
	assert_eq(range(7).map(SoldierDrill.striker_of), [0, 0, 0, 1, 1, 1, 0])


func test_the_sentry_spear_stands_on_the_ground() -> void:
	var sentry: PostSoldier
	var spear: Node3D

	_stand_in_post()
	sentry = _garrison.soldiers().filter(_has_spear)[0]
	spear = sentry.find_child("lanca*", true, false)

	assert_gt(spear.global_basis.y.normalized().dot(Vector3.UP), 0.98)


func _stand_in_post() -> void:
	var post: WildsPlace = _garrison.posts[0]

	_listener.global_position = Vector3(post.center.x, 0.0, post.center.y)
	_garrison.look_around()


func _has_spear(soldier: PostSoldier) -> bool:
	return soldier.arm == PostSoldier.Arm.SPEAR


func _has_breastplate(soldier: PostSoldier) -> bool:
	return soldier.model().skeleton().get_children().any(
		func(child: Node) -> bool:
			return child is MeshInstance3D and child.name.to_lower().contains("peitoral")
	)
