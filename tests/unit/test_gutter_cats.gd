extends GutTest
## Os gatos da sarjeta de Glasshaven: seguem quem passa com a cabeça, deixam coçar a orelha, encaram
## quem corre em cima deles e não ficam na água.


func test_the_one_who_sits_follows_the_hero_with_its_head() -> void:
	var cat: StreetCat = _cat(StreetCat.Pose.SIT)

	for step in 60:
		cat.live(Vector3(2.0, 0.0, 2.0), 0.05)

	assert_almost_eq(cat._head.rotation.y, PI / 4.0, 0.05)

	for step in 60:
		cat.live(Vector3(0.5, 0.0, -3.0), 0.05)

	assert_lt(absf(cat._head.rotation.y), StreetCat.MOST_TURN + 0.01, "no owl")


func test_it_shuts_its_eyes_when_scratched() -> void:
	var cat: StreetCat = _cat(StreetCat.Pose.SIT)

	cat.live(Vector3(0.0, 0.0, 1.0), 1.0)
	assert_gt(cat.eye_opening(), 0.9)
	cat.talk.tell()
	assert_true(cat.is_purring())
	assert_true(cat.talk.words.visible)
	cat.live(Vector3(0.0, 0.0, 1.0), 0.05)
	assert_lt(cat.eye_opening(), 0.2)
	cat.live(Vector3(0.0, 0.0, 1.0), StreetCat.PURR_SECONDS)
	assert_false(cat.is_purring())


func test_it_stares_at_who_runs_at_it_and_wakes() -> void:
	var cat: StreetCat = _cat(StreetCat.Pose.LOAF)

	cat.live(Vector3(0.0, 0.0, 2.0), 1.0)
	assert_lt(cat.eye_opening(), 0.3, "dozing")
	cat.notice(Vector3(0.0, 0.0, 2.0), 1.5)
	assert_false(cat.is_staring(), "a walk is nothing")
	cat.notice(Vector3(0.0, 0.0, 2.0), 5.2)
	assert_true(cat.is_staring())
	cat.live(Vector3(0.0, 0.0, 2.0), 0.3)
	assert_gt(cat.eye_opening(), 0.9)


func test_they_leave_the_gutter_to_the_rain_when_nobody_looks() -> void:
	var hero: Node3D = add_child_autofree(Node3D.new())
	var gutters: RainGutters = autofree(RainGutters.new())
	var cats: GutterCats = GutterCats.new(gutters, hero)

	add_child_autofree(cats)
	assert_eq(cats.cats.size(), GutterCats.CATS.size())
	hero.position = cats.cats[0].position + Vector3(4.0, 0.0, 0.0)
	gutters.fullness = 1.0
	cats.mind_the_water()
	assert_true(cats.cats[0].visible, "not under his eyes")
	hero.position = Vector3(400.0, 0.0, 0.0)
	cats.mind_the_water()
	assert_false(cats.cats[0].visible)
	gutters.fullness = 0.0
	cats.mind_the_water()
	assert_true(cats.cats[0].visible)


func _cat(pose: StreetCat.Pose) -> StreetCat:
	var cat: StreetCat = StreetCat.new(pose, Color.ORANGE, Color.BROWN, ["It allows this."])

	add_child_autofree(cat)
	cat.set_process(false)

	return cat


func test_rush_draws_the_head_back_and_settles_at_the_neck() -> void:
	var cat := _cat(StreetCat.Pose.SIT)
	var rest := cat._head.position
	cat.notice(Vector3.BACK, 10.0)
	cat.live(Vector3.BACK, 0.1)
	assert_lt(cat._head.position.z, rest.z)
	assert_gt(cat.eye_opening(), 0.9)
	cat.live(Vector3.BACK, 1.0)
	assert_true(cat._head.position.is_equal_approx(rest))
