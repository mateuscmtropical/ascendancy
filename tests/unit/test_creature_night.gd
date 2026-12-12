extends GutTest
## Mais bicho de noite do que de dia (CreatureRings): o céu dá o quanto é noite, os bandos nascem
## maiores, o teto de vivos sobe, lugares extras acordam só de noite e nada disso acontece à vista
## do jogador.

const FLAT_GROUND: float = 0.0
const NOON: float = 0.25
const MIDNIGHT: float = 0.75
const SUNSET: float = 0.5
## O extra de noite fica a esta distância do jogador: dentro da faixa de acordar, fora da de perto.
const WAKE_RANGE: float = 100.0

var _prey: Node3D
var _sky: DayNightCycle = DayNightCycle.new()
var _rings: CreatureRings


func before_each() -> void:
	_prey = Node3D.new()
	add_child_autofree(_prey)
	_sky = DayNightCycle.new()
	_rings = CreatureRings.new()
	_rings.clearing = WildsClearing.hub_default()
	_rings.ground = func(_x: float, _z: float) -> float: return FLAT_GROUND
	_rings.prey = _prey
	_rings.day_night = _sky
	_rings.place_sites(7)
	add_child_autofree(_rings)


func after_each() -> void:
	_sky.free()


func test_the_sky_says_how_night_it_is() -> void:
	_at(NOON)
	assert_almost_eq(_rings.night_amount(), 0.0, 0.01)

	_at(MIDNIGHT)
	assert_almost_eq(_rings.night_amount(), 1.0, 0.01)


func test_without_a_sky_it_is_always_day() -> void:
	_rings.day_night = null

	assert_eq(_rings.night_amount(), 0.0)


func test_dusk_and_dawn_change_gradually() -> void:
	var seen: Array[float] = []

	for step in 9:
		_at(SUNSET - 0.04 + 0.01 * step)
		seen.append(_rings.night_amount())

	assert_true(seen.min() < 0.1 and seen.max() > 0.9, "cruza do dia à noite")

	for step in range(1, seen.size()):
		assert_gte(seen[step], seen[step - 1], "só sobe ao anoitecer")
		assert_lt(seen[step] - seen[step - 1], 0.45, "sem salto")


func test_groups_are_bigger_at_night_and_the_cap_is_higher() -> void:
	var boar: Vector2i = CreatureRings.GROUP_BY_SPECIES[Creature.Species.BOAR]

	_at(NOON)
	assert_lte(_rings.group_size(Creature.Species.BOAR, WAKE_RANGE), boar.y)
	assert_eq(_rings.max_alive(), CreatureRings.MAX_ALIVE)

	_at(MIDNIGHT)
	assert_gt(_rings.group_size(Creature.Species.BOAR, WAKE_RANGE), boar.y)
	assert_eq(_rings.max_alive(), CreatureRings.NIGHT_MAX_ALIVE)


func test_a_group_waking_close_to_the_player_keeps_the_day_size() -> void:
	var boar: Vector2i = CreatureRings.GROUP_BY_SPECIES[Creature.Species.BOAR]

	_at(MIDNIGHT)

	assert_lte(_rings.group_size(Creature.Species.BOAR, 20.0), boar.y)


func test_extra_sites_sleep_by_day_and_wake_at_night() -> void:
	var extra: CreatureRings.Site = _extra_site()

	_prey.global_position = extra.spot + Vector3.RIGHT * WAKE_RANGE
	_at(NOON)
	await wait_seconds(CreatureRings.CHECK_SECONDS + 0.1)

	assert_true(extra.members.is_empty(), "de dia o lugar extra dorme")

	_at(MIDNIGHT)
	await wait_seconds(CreatureRings.CHECK_SECONDS + 0.1)

	assert_false(extra.members.is_empty(), "de noite acorda")


func test_nothing_extra_appears_in_front_of_the_player() -> void:
	var extra: CreatureRings.Site = _extra_site()

	_prey.global_position = extra.spot + Vector3.RIGHT * (CreatureRings.NIGHT_MIN_DISTANCE - 20.0)
	_at(MIDNIGHT)
	await wait_seconds(CreatureRings.CHECK_SECONDS + 0.1)

	assert_true(extra.members.is_empty(), "perto do jogador o lugar extra não acorda")


func test_the_extra_band_retires_at_dawn_only_far_from_the_player() -> void:
	var extra: CreatureRings.Site = _extra_site()

	_prey.global_position = extra.spot + Vector3.RIGHT * WAKE_RANGE
	_at(MIDNIGHT)
	await wait_seconds(CreatureRings.CHECK_SECONDS + 0.1)
	assert_false(extra.members.is_empty())

	_prey.global_position = extra.spot + Vector3.RIGHT * 30.0
	_at(NOON)
	await wait_seconds(CreatureRings.CHECK_SECONDS + 0.1)
	assert_false(extra.members.is_empty(), "à vista dele o bando fica")

	_prey.global_position = extra.spot + Vector3.RIGHT * WAKE_RANGE
	await wait_seconds(CreatureRings.CHECK_SECONDS + 0.1)
	assert_true(extra.members.is_empty(), "longe dele o bando recolhe")


func test_night_adds_groups_to_the_world() -> void:
	var extras: Array[CreatureRings.Site] = []

	extras.assign(
		_rings.sites().filter(func(site: CreatureRings.Site) -> bool: return site.is_night_only)
	)

	assert_gt(extras.size(), 0, "há lugares só da noite")
	assert_lte(extras.size(), 12, "poucos, por causa dos fps")


func _at(day_time: float) -> void:
	_sky.game_seconds = (day_time - _sky.start_time_of_day) * _sky.cycle_seconds()


func _extra_site() -> CreatureRings.Site:
	for site in _rings.sites():
		if site.is_night_only:
			return site

	return null
