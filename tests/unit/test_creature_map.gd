extends GutTest
## Bichos no mapa inteiro (CreatureRings, CreatureWildSites). Regressão do dono, 19/12: longe da
## vila se andava no vazio, e perto dela os javalis enchiam o teto de vivos e barravam o resto.
## "Restaurar mundo" traz os mortos de volta na hora.

const FLAT_GROUND: float = 0.0
const PROBES: int = 400
const STEP: float = CreatureRings.CHECK_SECONDS + 0.01

var _prey: Node3D
var _rings: CreatureRings


func before_each() -> void:
	_prey = Node3D.new()
	add_child_autofree(_prey)
	_rings = CreatureRings.new()
	_rings.clearing = WildsClearing.hub_default()
	_rings.ground = func(_x: float, _z: float) -> float: return FLAT_GROUND
	_rings.prey = _prey
	_rings.place_sites(Wilds.DEFAULT_SEED)
	add_child_autofree(_rings)
	_rings.set_process(false)


func test_anywhere_outside_the_towns_there_are_groups_around_the_player() -> void:
	var layout: FloorLayout = FloorLayout.of_floor(1)
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	var counts: Array[int] = []

	random.seed = 3

	for probe in PROBES:
		var spot: Vector2 = Vector2(
			random.randf_range(-4500.0, 4500.0), random.randf_range(-4500.0, 4500.0)
		)

		# A masmorra é das armaduras dela (CreaturePen), não dos bandos soltos.
		var is_free: bool = not (
			layout.is_settled_at(spot) or DungeonCatalog.is_near_one(layout, spot)
		)

		if is_free and not _is_by_a_town(spot, layout):
			counts.append(_groups_around(spot))

	counts.sort()

	assert_gt(counts.size(), PROBES / 2)
	assert_gte(counts[0], 1, "nenhum lugar vazio")
	assert_gte(counts[counts.size() / 2], 4, "no meio da tabela, quatro bandos ou mais")


func test_wild_groups_keep_clear_of_the_village_and_of_its_rings() -> void:
	var ring_sites: Array[CreatureRings.Site] = _rings.ring_sites()
	var wild: Array[CreatureRings.Site] = _rings.sites().slice(ring_sites.size())

	for site in wild:
		if site.species == Creature.Species.BANDIT or site.spot.length() > 700.0:
			continue

		assert_gt(site.spot.length(), CreatureWildSites.RINGS_REACH)
		assert_gte(_nearest_distance(site, ring_sites), CreatureWildSites.RING_SITE_GAP)


## Dezesseis bandos de javali longe e um de lobo perto: o lobo nasce, mesmo último da lista.
func test_the_nearest_groups_have_the_turn_when_the_cap_is_full() -> void:
	var sites: Array[CreatureRings.Site] = []
	var wolves: CreatureRings.Site = CreatureRings.Site.new(
		Creature.Species.WOLF, Vector3(2080.0, 0.0, 0.0)
	)

	for index in 16:
		var spot: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, TAU * index / 16.0) * 110.0

		sites.append(CreatureRings.Site.new(Creature.Species.BOAR, Vector3(2000, 0, 0) + spot))

	_rings.use_sites(sites)
	_prey.global_position = Vector3(2000.0, 0.0, 0.0)
	_let_them_be_born(STEP)

	assert_gt(_rings.alive_count(), CreatureRings.MAX_ALIVE - 4, "o teto encheu de javali")

	sites.append(wolves)
	_rings.use_sites(sites)
	_let_them_be_born(STEP)

	assert_false(wolves.members.is_empty(), "o bando mais perto toma a vez")
	assert_lte(_rings.alive_count(), CreatureRings.MAX_ALIVE)


## Quem persegue o jogador longe de casa não some para dar lugar a outro bando nem porque a casa
## dele ficou longe.
func test_a_group_by_the_player_stays_even_far_from_home() -> void:
	var site: CreatureRings.Site = CreatureRings.Site.new(
		Creature.Species.WOLF, Vector3(2000.0, 0.0, 0.0)
	)

	_rings.use_sites([site] as Array[CreatureRings.Site])
	_prey.global_position = site.spot
	_let_them_be_born(STEP)
	_prey.global_position += Vector3.RIGHT * (CreatureRings.SLEEP_DISTANCE + 30.0)
	site.members[0].global_position = _prey.global_position + Vector3.RIGHT * 5.0

	assert_false(_rings._make_room(CreatureRings.MAX_ALIVE, 10.0), "não abre vaga com ele")
	_let_them_be_born(STEP)
	assert_false(site.members.is_empty())


func test_a_dead_group_does_not_come_back_in_the_players_face() -> void:
	var site: CreatureRings.Site = CreatureRings.Site.new(
		Creature.Species.SLIME, Vector3(2000.0, 0.0, 0.0)
	)

	_rings.use_sites([site] as Array[CreatureRings.Site])
	_prey.global_position = site.spot
	_let_them_be_born(STEP)

	for member in site.members.duplicate():
		_rings._on_died(member, site)

	_let_them_be_born(CreatureRings.RESPAWN_SECONDS + STEP)
	assert_true(site.members.is_empty(), "com o jogador em cima, não")

	_prey.global_position += Vector3.RIGHT * (CreatureRings.RESPAWN_MIN_DISTANCE + 5.0)
	_let_them_be_born(STEP)
	assert_false(site.members.is_empty(), "com ele afastado, sim")


## O jogador some para longe de uma vez (montaria, morte): o bando de trás recolhe mesmo fora das
## casas vizinhas dele.
func test_a_group_left_far_behind_goes_away() -> void:
	var site: CreatureRings.Site = CreatureRings.Site.new(
		Creature.Species.WOLF, Vector3(2000.0, 0.0, 0.0)
	)

	_rings.use_sites([site] as Array[CreatureRings.Site])
	_prey.global_position = site.spot
	_let_them_be_born(STEP)
	assert_gt(_rings.alive_count(), 0)

	_prey.global_position = Vector3(-3000.0, 0.0, 0.0)
	_let_them_be_born(STEP)
	assert_eq(_rings.alive_count(), 0)


# Pedido do dono (21/12): "Restaurar mundo" traz de volta também os bichos mortos sem esperar o
# minuto, mas nada nasce nem some na frente do herói (RESPAWN_MIN_DISTANCE).
func test_restoring_the_world_brings_the_dead_back_out_of_sight() -> void:
	var site: CreatureRings.Site = _rings.ring_sites()[0]
	var away: Vector3 = Vector3(CreatureRings.RESPAWN_MIN_DISTANCE + 10.0, 0.0, 0.0)

	_prey.global_position = site.spot
	_let_them_be_born(STEP)
	assert_false(site.members.is_empty())

	for member in site.members.duplicate():
		member.vitals.take_damage(99999.0)

	Destruction.restore_world(get_tree())
	_let_them_be_born(STEP)
	assert_true(site.members.is_empty(), "not born under the hero's nose")
	_prey.global_position = site.spot + away
	_let_them_be_born(STEP)

	assert_false(site.members.is_empty(), "back without waiting the minute")


func test_restoring_the_world_leaves_a_group_by_the_hero_alone() -> void:
	var site: CreatureRings.Site = _rings.ring_sites()[0]
	var first: Array[Creature] = []

	_prey.global_position = site.spot
	_let_them_be_born(STEP)
	first.assign(site.members)
	Destruction.restore_world(get_tree())
	_let_them_be_born(STEP)

	assert_eq(site.members, first, "nobody vanishes in front of him")


## Uma conferida dos lugares e os quadros que o teto inteiro leva para nascer (um bicho por quadro).
func _let_them_be_born(seconds: float) -> void:
	_rings._process(seconds)

	for frame in CreatureRings.MAX_ALIVE:
		_rings._process(0.0)


func _groups_around(spot: Vector2) -> int:
	_prey.global_position = Vector3(spot.x, 0.0, spot.y)

	return _rings._sites_near_prey().filter(_is_in_wake_reach).size()


func _is_in_wake_reach(site: CreatureRings.Site) -> bool:
	return _rings._distance_to_prey(site) <= CreatureRings.WAKE_DISTANCE


## A menos de WAKE_DISTANCE da vila, de uma cidade ou do lago o chão sem bicho conta como vazio.
func _is_by_a_town(spot: Vector2, layout: FloorLayout) -> bool:
	if spot.length() < CreatureWildSites.RINGS_END:
		return true

	for index in 8:
		var offset: Vector2 = Vector2.from_angle(TAU * index / 8.0) * CreatureRings.WAKE_DISTANCE

		if layout.is_settled_at(spot + offset):
			return true

	return false


func _nearest_distance(site: CreatureRings.Site, others: Array[CreatureRings.Site]) -> float:
	var nearest: float = INF

	for other in others:
		nearest = minf(nearest, other.spot.distance_to(site.spot))

	return nearest
