extends GutTest
## O X do mapa do Capataz: aparece no mapa depois dele, três enxadadas trazem o baú, o baú paga uma
## vez e fica lembrado, e "Restaurar mundo" o enterra de novo.

const SAVE: String = "user://test_foreman_dig.cfg"

var _dig: ForemanDig
var _path: String


func before_each() -> void:
	_path = BossLedger.path
	BossLedger.path = SAVE
	DirAccess.remove_absolute(SAVE)
	_dig = ForemanDig.new()
	add_child_autofree(_dig)


func after_each() -> void:
	DirAccess.remove_absolute(SAVE)
	BossLedger.path = _path


func test_the_cross_is_on_the_map_only_after_him_and_before_the_chest() -> void:
	assert_false(ForemanDig.is_marked())
	BossLedger.record(ForemanDig.BOSS)
	assert_true(ForemanDig.is_marked())
	_dig._keep(true)
	assert_false(ForemanDig.is_marked())


func test_three_digs_bring_the_chest_up() -> void:
	assert_true(_dig.chest.is_open(), "buried, it offers nothing")

	for _time in ForemanDig.DIGS:
		assert_false(_dig.spade.is_used)
		_dig.spade.use()
		await wait_seconds(ForemanDig.DIG_SECONDS + 0.2)

	assert_almost_eq(_dig.chest.position.y, 0.0, 0.01)
	assert_true(_dig.spade.is_used, "nothing left to dig")
	assert_false(_dig.chest.is_open(), "the chest waits for the hand")


func test_opened_it_is_remembered_and_the_world_restored_buries_it() -> void:
	var again: ForemanDig

	_dig._keep(true)
	again = ForemanDig.new()
	assert_true(again.spade.is_used)
	assert_false(again.chest.visible)
	again.free()
	_dig.restore()
	assert_false(ForemanDig.was_opened())
	assert_false(_dig.spade.is_used)
	assert_almost_eq(_dig.chest.position.y, -ForemanDig.BURIED, 0.01)


func test_the_ground_there_is_flat_dry_and_off_the_road() -> void:
	var terrain: WildsTerrain = WildsTerrain.new(Wilds.DEFAULT_SEED, 0, null)
	var spot: Vector3 = ForemanSpot.SPOT

	for turn in 8:
		var foot: Vector2 = Vector2(spot.x, spot.z) + Vector2.from_angle(TAU * turn / 8.0) * 3.5

		assert_almost_eq(terrain.height_at(foot.x, foot.y), spot.y, 0.15)
		assert_false(terrain.is_water_at(foot.x, foot.y))

	assert_almost_eq(terrain.road_share_at(spot.x, spot.z), 0.0, 0.01)
