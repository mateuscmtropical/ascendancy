extends GutTest
## Níveis de slime e goblin: o slime normal usa o modelo redondo e o forte o humanoide (mais vida,
## golpe mais pesado, caça andando sem pular); o goblin comum de tanguinha é mais fraco que o
## goblin 2 e cai na cápsula mais clara enquanto não há modelo; os bandos de slime (menos o mais
## perto da vila) nascem com um forte de líder; nascem grupos de goblin comum entre lobos e
## goblin 2, sem arqueiros.

const FLAT_GROUND: float = 0.0
const STEPS_PER_SECOND: int = 60
const FAR_AWAY: Vector3 = Vector3(10000.0, 0.0, 10000.0)

var _prey: Node3D


func before_each() -> void:
	_prey = Node3D.new()
	add_child_autofree(_prey)


func test_the_normal_slime_uses_the_round_model_and_the_brute_uses_the_humanoid() -> void:
	var normal_body: CreatureBody = _body(Creature.Species.SLIME)
	var brute_body: CreatureBody = _body(Creature.Species.SLIME_BRUTE)
	var normal_skeleton: Skeleton3D = (
		normal_body.find_child("Skeleton3D", true, false) as Skeleton3D
	)
	var brute_skeleton: Skeleton3D = brute_body.find_child("Skeleton3D", true, false) as Skeleton3D

	assert_eq(
		CreatureBody.model_path_for(Creature.Species.SLIME),
		"res://art/creatures/slime_blob/slime_blob.glb"
	)
	assert_eq(
		CreatureBody.model_path_for(Creature.Species.SLIME_BRUTE),
		"res://art/creatures/slime/slime.glb"
	)
	assert_true(normal_body.has_model(), "o modelo redondo do slime normal carrega")
	assert_true(brute_body.has_model(), "o modelo humanoide do slime forte carrega")
	assert_eq(
		_loaded_scene_path(normal_body),
		"res://art/creatures/slime_blob/slime_blob.glb",
		"slime normal instancia o modelo redondo"
	)
	assert_eq(
		_loaded_scene_path(brute_body),
		"res://art/creatures/slime/slime.glb",
		"slime forte instancia o modelo humanoide"
	)
	assert_lt(normal_skeleton.find_bone("foot.L"), 0, "slime redondo não tem pés")
	assert_gte(brute_skeleton.find_bone("foot.L"), 0, "slime humanoide tem pés")


func test_the_slime_brute_is_tougher_hits_harder_and_does_not_hop() -> void:
	var slime: Creature = _spawn(Creature.Species.SLIME, Vector3(10.0, 0.0, 0.0))
	var brute: Creature = _spawn(Creature.Species.SLIME_BRUTE, Vector3(10.0, 0.0, 3.0))
	var brute_start: float = brute.global_position.distance_to(_prey.global_position)
	var slime_peak_y: float = 0.0
	var brute_peak_y: float = 0.0

	assert_gte(
		brute.vitals.maximum(Vitals.Pool.HEALTH),
		slime.vitals.maximum(Vitals.Pool.HEALTH) * 2.0,
		"o slime forte tem bem mais vida que o normal"
	)
	assert_gt(
		CreatureStats.ENERGY_BY_SPECIES[Creature.Species.SLIME_BRUTE],
		CreatureStats.ENERGY_BY_SPECIES[Creature.Species.SLIME] * 1.5,
		"o slime forte bate bem mais forte que o normal"
	)
	assert_false(Creature.Species.SLIME_BRUTE in CreatureShape.LYING_SPECIES, "fica em pé")

	slime.alert()
	brute.alert()
	# Sem abrir de longe (o naco jogado, a poça): aqui se mede o andar.
	brute._artist._leap_wait = 10.0

	for tick in ceili(1.5 * STEPS_PER_SECOND):
		slime._physics_process(1.0 / STEPS_PER_SECOND)
		brute._physics_process(1.0 / STEPS_PER_SECOND)
		slime_peak_y = maxf(slime_peak_y, slime.global_position.y)
		brute_peak_y = maxf(brute_peak_y, brute.global_position.y)

	assert_gt(slime_peak_y, Creature.SLIME_HOP_HEIGHT * 0.5, "o slime normal pula ao caçar")
	assert_almost_eq(brute_peak_y, FLAT_GROUND, 0.001, "o slime forte não pula ao caçar")
	assert_lt(
		brute.global_position.distance_to(_prey.global_position),
		brute_start - 2.0,
		"o slime forte caça andando até o jogador"
	)


func test_the_ragged_goblin_is_weaker_than_goblin_two_and_uses_a_lighter_capsule() -> void:
	var ragged: Creature = _spawn(Creature.Species.GOBLIN_RAGGED, Vector3(30.0, 0.0, 0.0))
	var goblin_two: Creature = _spawn(Creature.Species.GOBLIN, Vector3(40.0, 0.0, 0.0))
	var ragged_body: CreatureBody = _body(Creature.Species.GOBLIN_RAGGED)
	var ragged_color: Color = CreatureBody.COLOR_BY_SPECIES[Creature.Species.GOBLIN_RAGGED]
	var goblin_color: Color = CreatureBody.COLOR_BY_SPECIES[Creature.Species.GOBLIN]
	var ragged_path: String = CreatureBody.model_path_for(Creature.Species.GOBLIN_RAGGED)

	assert_lt(
		ragged.vitals.maximum(Vitals.Pool.HEALTH),
		goblin_two.vitals.maximum(Vitals.Pool.HEALTH),
		"goblin de tanguinha tem menos vida que o goblin 2"
	)
	assert_lt(
		CreatureStats.ENERGY_BY_SPECIES[Creature.Species.GOBLIN_RAGGED],
		CreatureStats.ENERGY_BY_SPECIES[Creature.Species.GOBLIN],
		"goblin de tanguinha bate mais fraco que o goblin 2"
	)
	assert_lt(
		CreatureStats.XP_BY_SPECIES[Creature.Species.GOBLIN_RAGGED],
		CreatureStats.XP_BY_SPECIES[Creature.Species.GOBLIN],
		"goblin de tanguinha dá menos XP que o goblin 2"
	)
	assert_gt(
		ragged_color.get_luminance(),
		goblin_color.get_luminance(),
		"pele verde-oliva mais clara que a do goblin 2"
	)
	assert_false(Creature.Species.GOBLIN_RAGGED in CreatureShape.LYING_SPECIES, "fica em pé")
	assert_eq(CreatureFight.SPECIES_BY_NAME["slime_brute"], Creature.Species.SLIME_BRUTE)
	assert_eq(CreatureFight.SPECIES_BY_NAME["goblin_ragged"], Creature.Species.GOBLIN_RAGGED)

	if not ResourceLoader.exists(ragged_path):
		assert_true(ragged_body.has_model(), "sem glb próprio, veste o do goblin 2")


func test_slime_groups_spawn_with_one_brute_leader_except_the_nearest_site() -> void:
	var rings: CreatureRings = _make_rings()
	var slime_sites: Array[CreatureRings.Site] = []
	var nearest: CreatureRings.Site

	slime_sites.assign(rings.ring_sites().filter(_is_slime_site))
	nearest = _nearest_site(slime_sites, rings.clearing)

	assert_eq(slime_sites.size(), CreatureRings.SITES_BY_SPECIES[Creature.Species.SLIME])
	assert_not_null(nearest)

	for site in slime_sites:
		var brutes: int
		var slimes: int

		_wake_site(rings, site)
		brutes = _count_species(site.members, Creature.Species.SLIME_BRUTE)
		slimes = _count_species(site.members, Creature.Species.SLIME)
		assert_false(site.members.is_empty(), "o bando de slimes nasceu")

		if site == nearest:
			assert_eq(brutes, 0, "o local mais perto da vila nasce sem slime forte")
			assert_eq(slimes, site.members.size())
		else:
			assert_eq(brutes, 1, "grupo de slimes nasce com um forte de líder")
			assert_gt(slimes, 0, "o líder vem acompanhado de slimes")


func test_ragged_goblin_groups_spawn_between_wolves_and_goblin_two_without_archers() -> void:
	var rings: CreatureRings = _make_rings()
	var ragged_sites: Array[CreatureRings.Site] = []
	var wolf_ring: Vector2 = CreatureRings.RING_BY_SPECIES[Creature.Species.WOLF]
	var ragged_ring: Vector2 = CreatureRings.RING_BY_SPECIES[Creature.Species.GOBLIN_RAGGED]
	var goblin_ring: Vector2 = CreatureRings.RING_BY_SPECIES[Creature.Species.GOBLIN]

	ragged_sites.assign(rings.ring_sites().filter(_is_ragged_site))

	assert_gt(ragged_ring.x, wolf_ring.x, "anel começa além dos lobos")
	assert_lt(ragged_ring.x, goblin_ring.x, "anel começa antes do goblin 2")
	assert_lt(ragged_ring.y, goblin_ring.y, "anel termina antes do fim do goblin 2")
	assert_eq(ragged_sites.size(), CreatureRings.SITES_BY_SPECIES[Creature.Species.GOBLIN_RAGGED])

	for site in ragged_sites:
		var ragged_count: int

		_wake_site(rings, site)
		ragged_count = _count_species(site.members, Creature.Species.GOBLIN_RAGGED)
		assert_between(site.members.size(), 2, 3, "grupos de 2 a 3 goblins comuns")
		assert_eq(ragged_count, site.members.size())
		assert_eq(_count_archers(site.members), 0, "goblin de tanguinha não tem arqueiro")


func test_the_ragged_goblin_wears_the_goblin_model_smaller_until_it_has_its_own() -> void:
	var ragged_body: CreatureBody = _body(Creature.Species.GOBLIN_RAGGED)
	var goblin_body: CreatureBody = _body(Creature.Species.GOBLIN)
	var own_path: String = CreatureBody.MODEL_PATH % ["goblin_ragged", "goblin_ragged"]

	if ResourceLoader.exists(own_path):
		pass_test("own model delivered: the stand-in no longer applies")

		return

	assert_true(ragged_body.has_model(), "a model, not the plain green capsule")
	assert_eq(
		CreatureBody.model_path_for(Creature.Species.GOBLIN_RAGGED),
		CreatureBody.model_path_for(Creature.Species.GOBLIN)
	)
	assert_almost_eq(ragged_body._top, 1.1, 0.01, "scaled to the ragged goblin height")
	assert_lt(ragged_body._top, goblin_body._top, "smaller than goblin two")
	assert_false(_body(Creature.Species.BOAR)._capsule.visible, "species with a model keep it")


func _body(species: Creature.Species) -> CreatureBody:
	var body: CreatureBody = CreatureBody.new()

	body.build(species, false)
	add_child_autofree(body)

	return body


func _spawn(species: Creature.Species, spot: Vector3) -> Creature:
	var creature: Creature = Creature.new()

	creature.species = species
	creature.prey = _prey
	creature.ground = func(_x: float, _z: float) -> float: return FLAT_GROUND
	creature.position = spot
	creature.group = [creature]
	add_child_autofree(creature)

	return creature


func _make_rings() -> CreatureRings:
	var rings: CreatureRings = CreatureRings.new()

	rings.clearing = WildsClearing.hub_default()
	rings.ground = func(_x: float, _z: float) -> float: return FLAT_GROUND
	rings.prey = _prey
	rings.place_sites(7)
	add_child_autofree(rings)
	rings.set_process(false)

	return rings


func _wake_site(rings: CreatureRings, site: CreatureRings.Site) -> void:
	var step: float = CreatureRings.CHECK_SECONDS + 0.01

	_prey.global_position = FAR_AWAY
	rings._process(step)
	# Só este lugar acorda: com os vizinhos acordando juntos, os vivos batiam no teto
	# (MAX_ALIVE) conforme o sorteio do tamanho dos bandos e o bando testado não nascia.
	rings.use_sites([site] as Array[CreatureRings.Site])
	_prey.global_position = site.spot
	rings._process(step)

	# Um bicho por quadro.
	for frame in CreatureRings.MAX_ALIVE:
		rings._process(0.0)


func _loaded_scene_path(body: CreatureBody) -> String:
	return body._model.scene_file_path if body.has_model() else ""


func _nearest_site(sites: Array[CreatureRings.Site], clearing: WildsClearing) -> CreatureRings.Site:
	var nearest: CreatureRings.Site
	var best_distance: float = INF

	for site in sites:
		var distance: float = clearing.distance_to_footprint(site.spot.x, site.spot.z)

		if distance < best_distance:
			best_distance = distance
			nearest = site

	return nearest


func _count_species(members: Array[Creature], target: Creature.Species) -> int:
	var total: int = 0

	for member in members:
		if member.species == target:
			total += 1

	return total


func _count_archers(members: Array[Creature]) -> int:
	var total: int = 0

	for member in members:
		if member.is_archer:
			total += 1

	return total


func _is_slime_site(site: CreatureRings.Site) -> bool:
	return site.species == Creature.Species.SLIME


func _is_ragged_site(site: CreatureRings.Site) -> bool:
	return site.species == Creature.Species.GOBLIN_RAGGED


func test_the_humanoid_slime_stands_twice_the_player_height() -> void:
	var brute_body: CreatureBody = _body(Creature.Species.SLIME_BRUTE)

	assert_almost_eq(
		brute_body._top, CreatureStats.HEIGHT_BY_SPECIES[Creature.Species.SLIME_BRUTE], 0.01
	)
	assert_gt(brute_body._top, 3.4, "twice the 1.8 m player (owner request)")
