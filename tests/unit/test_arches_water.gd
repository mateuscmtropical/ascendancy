extends GutTest
## A água dos Arcos Longos: só passa de uma comporta quando a de cima já correu, cai no chão onde o
## canal quebrou, chega ao tanque de Eastwater, enche o chafariz do largo e fica no arquivo.

const LEDGER: String = "user://test_arches_water.cfg"
const STEP: float = 0.25
const BODY_HEIGHT: float = 1.9

static var _terrain: WildsTerrain

var _kept_path: String
var _water: ArchesWater


func before_all() -> void:
	_kept_path = BossLedger.path
	BossLedger.path = LEDGER
	_terrain = WildsTerrain.new(Wilds.DEFAULT_SEED, 0, WildsClearing.hub_default())


func after_all() -> void:
	BossLedger.path = _kept_path


func before_each() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(LEDGER))
	_water = _new_water()


func after_each() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(LEDGER))


func _new_water() -> ArchesWater:
	var water: ArchesWater = ArchesWater.new(_terrain.height_at, null)

	add_child_autofree(water)
	water.set_process(false)

	return water


func _run(water: ArchesWater, seconds: float) -> void:
	for step in int(seconds / STEP):
		water.flow(STEP)


func test_the_water_waits_for_the_sluice_above() -> void:
	watch_signals(_water)
	_water.sluices[1].open()
	_run(_water, 60.0)
	assert_eq(_water.fronts, [0.0, 0.0, 0.0] as Array[float], "a do farol não solta nada sozinha")
	_water.sluices[0].open()
	_run(_water, ArchesWater.SECONDS[0] + ArchesWater.SECONDS[1] + 1.0)
	assert_eq(_water.fronts[0], _water.lengths[0])
	assert_eq(_water.fronts[1], _water.lengths[1])
	assert_eq(_water.fronts[2], 0.0)
	assert_false(_water.has_arrived())
	_water.sluices[2].open()
	_run(_water, ArchesWater.SECONDS[2] + 1.0)
	assert_true(_water.has_arrived())
	assert_signal_emit_count(_water, "arrived", 1)


func test_each_stretch_is_as_long_as_its_piers() -> void:
	var upper: LongArches.Line = LongArches.line_of("upper")
	var low: LongArches.Line = LongArches.line_of("low")
	var down: float = (upper.piers.size() - 1 - LongArches.beacon) * LongArches.BAY

	assert_almost_eq(_water.lengths[0], (LongArches.beacon - 99) * LongArches.BAY, 120.0)
	assert_almost_eq(_water.lengths[1], down, down * 0.06)
	assert_almost_eq(_water.lengths[2], (low.piers.size() - 3) * LongArches.BAY, 90.0)


func test_every_fall_ends_on_the_ground() -> void:
	assert_gt(_water.falls.size(), 15)

	for fall in _water.falls:
		var foot: Vector3 = fall["foot"]
		var under: float = foot.y - _terrain.height_at(foot.x, foot.z)

		assert_between(under, -0.4, 1.6, "queda em %s" % foot)
		assert_between(float(fall["from"]), 0.0, _water.lengths[fall["stretch"]] + 1.0)


## Aberta, a comporta deixa passar um corpo de pé; e quem a abriu acha tudo correndo na volta.
func test_the_sluices_stay_open() -> void:
	for sluice in _water.sluices:
		sluice.open()

	var again: ArchesWater = _new_water()

	assert_true(again.has_arrived())
	assert_gt(again.sluices[0].gate.position.y, BODY_HEIGHT)

	for sluice in again.sluices:
		assert_true(sluice.is_open)
		assert_true(sluice.give.is_used)


func test_the_tank_stands_by_the_last_pier_out_of_the_earth() -> void:
	var last: Vector3 = LongArches.line_of("low").piers[-1]
	var level: float = _water.tank.origin.y + ArchesWater.TANK_LEVEL

	assert_almost_eq(_water.tank.origin.distance_to(last), ArchesWater.TANK, 6.0)

	for turn in 12:
		var spot: Vector3 = (
			_water.tank.origin + Vector3.RIGHT.rotated(Vector3.UP, TAU * turn / 12) * 3.3
		)

		assert_lt(_terrain.height_at(spot.x, spot.z), level, "a terra não entra na água")


func test_the_fountain_of_eastwater_is_dry_until_the_water_comes() -> void:
	var place: WildsPlace = EastwaterWell.place_among(_terrain.clearing.pads.places)
	var well: EastwaterWell = EastwaterWell.new(place, _terrain.height_at, null, null)

	add_child_autofree(well)
	assert_false((well.fountain.get_node("BasinWater") as Node3D).visible)
	assert_false((well.fountain.get_node("CurtainSplash") as Node3D).visible)
	assert_not_null(well.get_node_or_null("Wellkeeper"), "quem pede a missão está lá")

	assert_string_contains(
		well.fountain.get_node("Model").scene_file_path, "eastwater", "o poço é só desta vila"
	)

	well.fill(true)
	assert_true((well.fountain.get_node("BasinWater") as Node3D).visible)
	assert_true((well.fountain.get_node("CurtainSplash") as Node3D).visible)


## Quem busca água anda por onde não há peça da vila no caminho.
func test_the_way_to_the_fountain_is_clear() -> void:
	var place: WildsPlace = EastwaterWell.place_among(_terrain.clearing.pads.places)
	var layout: WildsPlaceLayout = WildsVillagePlan.of(place)
	var middle: Vector2 = layout.at(EastwaterWell.AT.x, EastwaterWell.AT.y)

	for way in EastwaterWell.FETCHING:
		for index in way.size() - 1:
			for piece in layout.pieces:
				var near: Vector2 = Geometry2D.get_closest_point_to_segment(
					piece[1], middle + way[index], middle + way[index + 1]
				)

				if (piece[1] as Vector2).distance_to(middle) > 0.5:
					assert_gt(near.distance_to(piece[1]), 0.7, "%s" % [piece])


## Este arquivo é o que carrega os Arcos antes de tudo, e nessa ordem a cena da explosão chegava
## vazia ao dragão: o golpe dele quebrava em qualquer teste que viesse depois.
func test_the_dragon_has_its_blast_even_when_the_arches_load_first() -> void:
	var dragon: DragonEffect = DragonEffect.new(DragonPath.new())

	add_child_autofree(dragon)
	dragon.start()
	assert_not_null(dragon._explosion)
