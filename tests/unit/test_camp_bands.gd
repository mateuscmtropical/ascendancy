extends GutTest
## The bandits of a camp follow its tents (the owner, 23/12), and each camp has one leader, stronger
## than his men, at the door of the house he keeps locked. The random bands of those places give
## way.

const FLAT_GROUND: float = 0.0

var _terrain: WildsTerrain
var _camps: Array[WildsPlace]


func before_all() -> void:
	_terrain = WildsTerrain.new(Wilds.DEFAULT_SEED, 0, null)
	_camps = CampBands.camps_among(_terrain.clearing.pads.places)


func test_every_tent_has_its_two_bandits_in_front_of_it() -> void:
	assert_gt(_camps.size(), 1, "the camps and the fort")

	for camp in _camps:
		var tents: int = (
			camp
			. layout
			. house_parts
			. filter(func(part: int) -> bool: return part in CampBands.TENTS)
			. size()
		)
		var bands: Array[CreatureRings.Site] = CampBands.bands_of(camp)
		var men: int = bands.reduce(
			func(sum: int, band: CreatureRings.Site) -> int: return sum + band.headcount, 0
		)

		assert_gt(tents, 2, camp.name)
		assert_eq(men, tents * CampBands.PER_TENT + CampBands.LEADER_BAND, camp.name)


func test_no_band_is_born_inside_a_tent_or_a_rock() -> void:
	for camp in _camps:
		for band in CampBands.bands_of(camp):
			var spot: Vector2 = Vector2(band.spot.x, band.spot.z)

			assert_true(camp.clear().has_point(spot), camp.name)
			assert_gte(camp.layout.house_distance(spot), CampBands.CLEARANCE - 0.01, camp.name)


func test_each_camp_has_one_leader_at_the_door_of_his_house() -> void:
	for camp in _camps:
		var led: Array[CreatureRings.Site] = CampBands.bands_of(camp).filter(
			func(band: CreatureRings.Site) -> bool: return band.has_leader
		)
		var house: CampHouse = autofree(CampHouse.make(camp, _terrain.height_at))

		assert_eq(led.size(), 1, camp.name)
		assert_not_null(house, camp.name)
		assert_lt(
			Vector2(house.position.x, house.position.z).distance_to(
				Vector2(led[0].spot.x, led[0].spot.z)
			),
			14.0,
			camp.name
		)


func test_the_random_bands_give_way_inside_the_camps_and_only_there() -> void:
	var inside: Vector3 = Vector3(_camps[0].center.x, 0.0, _camps[0].center.y)
	var outside: CreatureRings.Site = _site(Creature.Species.BANDIT, Vector3.ZERO)
	var wolf: CreatureRings.Site = _site(Creature.Species.WOLF, inside)
	var drawn: CreatureRings.Site = _site(Creature.Species.BANDIT, inside)
	var settled: Array[CreatureRings.Site] = CampBands.settle([outside, wolf, drawn], _camps)

	assert_has(settled, outside)
	assert_has(settled, wolf)
	assert_does_not_have(settled, drawn)


func test_the_leader_is_the_strongest_of_the_band_and_his_fall_is_told() -> void:
	var rings: CreatureRings = CreatureRings.new()
	var prey: Node3D = add_child_autofree(Node3D.new())
	var band: CreatureRings.Site = _site(Creature.Species.BANDIT, Vector3(12.0, 0.0, 0.0))
	var chief: Creature

	band.headcount = CampBands.LEADER_BAND
	band.has_leader = true
	rings.ground = func(_x: float, _z: float) -> float: return FLAT_GROUND
	rings.prey = prey
	rings.use_sites([band])
	add_child_autofree(rings)
	watch_signals(rings)
	await wait_until(func() -> bool: return band.members.size() == 3, 5.0)

	assert_eq(band.members.size(), 3)
	chief = band.members[band.members.find_custom(_is_chief)]
	assert_true(chief._body.has_model(), "his own body")
	assert_eq(chief.size, 1.0, "never a small leader")
	assert_gt(
		chief.vitals.maximum(Vitals.Pool.HEALTH),
		CreatureStats.HEALTH_BY_SPECIES[Creature.Species.BANDIT] * 2.0
	)
	assert_gt(
		CreatureStats.ENERGY_BY_SPECIES[Creature.Species.BANDIT_CHIEF],
		CreatureStats.ENERGY_BY_SPECIES[Creature.Species.BANDIT]
	)

	chief.died.emit(chief)
	assert_signal_emitted_with_parameters(rings, "chief_fell", [band])


static func _is_chief(one: Creature) -> bool:
	return one.species == Creature.Species.BANDIT_CHIEF


func _site(species: Creature.Species, spot: Vector3) -> CreatureRings.Site:
	return CreatureRings.Site.new(species, spot)
