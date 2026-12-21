extends GutTest
## A marca do golpe no bicho (BlowMark): o plano do risco sai de por onde a lâmina passou, a estocada
## e o golpe sem lâmina viram mancha, e no modo COMO_HOJE nada muda.

const HILT: Vector3 = Vector3(0.0, 1.2, 0.0)


func after_each() -> void:
	BlowMark.mode = BlowMark.DEFAULT_MODE


func test_a_level_cut_marks_a_level_plane() -> void:
	var normal: Vector3 = BlowMark.cut_normal(
		_sweep(Vector3(-0.6, 1.2, 0.8), Vector3(0.6, 1.2, 0.8))
	)

	assert_almost_eq(absf(normal.y), 1.0, 0.01, "the blade swept flat: the plane's normal is up")


func test_a_chop_from_above_marks_an_upright_plane_along_the_blow() -> void:
	var normal: Vector3 = BlowMark.cut_normal(
		_sweep(Vector3(0.0, 2.1, 0.5), Vector3(0.0, 0.9, 0.9))
	)

	assert_almost_eq(
		absf(normal.x), 1.0, 0.01, "the blade fell ahead: the plane stands, facing sideways"
	)


func test_a_diagonal_cut_marks_a_leaning_plane() -> void:
	var normal: Vector3 = BlowMark.cut_normal(
		_sweep(Vector3(-0.5, 1.9, 0.7), Vector3(0.5, 0.9, 0.7))
	)

	assert_between(absf(normal.x), 0.3, 0.95, "neither flat nor upright")
	assert_between(absf(normal.y), 0.3, 0.95, "neither flat nor upright")


func test_a_thrust_and_a_blow_with_no_blade_leave_a_blot() -> void:
	var thrust: PackedVector3Array = PackedVector3Array(
		[
			HILT,
			HILT + Vector3(0.0, 0.0, 0.8),
			HILT + Vector3(0.0, 0.0, 0.6),
			HILT + Vector3(0.0, 0.0, 1.4)
		]
	)

	assert_eq(BlowMark.cut_normal(thrust), Vector3.ZERO, "the point came straight in")
	assert_eq(BlowMark.cut_normal(PackedVector3Array()), Vector3.ZERO, "fist, kick, shield")


func test_the_way_it_is_today_leaves_no_mark() -> void:
	BlowMark.mode = BlowMark.Mode.COMO_HOJE

	assert_null(BlowMark.of(null, null, self), "the white flash alone, as before")
	assert_eq(BlowMark.DEFAULT_MODE, BlowMark.Mode.SO_RISCO, "the game leaves the red streak")


func test_a_blow_that_is_not_the_players_body_keeps_the_white_flash() -> void:
	BlowMark.mode = BlowMark.Mode.SO_RISCO

	assert_null(BlowMark.of(null, null, self), "spell, arrow, bite: no blade_sweep")


func test_only_the_flash_and_streak_mode_flashes_before_the_mark() -> void:
	BlowMark.mode = BlowMark.Mode.SO_RISCO
	assert_eq(BlowMark.flash_seconds(), 0.0)

	BlowMark.mode = BlowMark.Mode.CLARAO_E_RISCO
	assert_eq(BlowMark.flash_seconds(), BlowMark.SHORT_FLASH_SECONDS)


func test_a_marked_body_shows_the_mark_and_lets_go_of_it() -> void:
	var body: CreatureBody = CreatureBody.new()
	var mark: BlowMark = BlowMark.new()

	add_child_autofree(body)
	body.build(Creature.Species.BOAR, false)
	BlowMark.mode = BlowMark.Mode.SO_RISCO
	mark.center = Vector3(0.0, 0.5, 0.0)
	mark.normal = Vector3.UP
	mark.reach = 1.0
	body.show_hit(false, mark)

	assert_true(body._is_mark_shown, "the streak is on the body")
	assert_eq(body._flash_seconds, 0.0, "and no white flash")

	await wait_seconds(BlowMark.SECONDS + 0.15)

	assert_false(body._is_mark_shown, "gone by itself")


## A lâmina com o punho em HILT e a ponta indo de from a to.
func _sweep(from: Vector3, to: Vector3) -> PackedVector3Array:
	return PackedVector3Array([HILT.lerp(from, 0.5), from, HILT.lerp(to, 0.5), to])
