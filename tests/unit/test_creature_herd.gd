extends GutTest
## Vaca, cavalo, porco e zebra são bichos como o javali e o lobo (dono, 19/12: "tudo deve ser
## tratado igual, sem diferença; cada um só tem comportamentos diferentes"): nome, barra, trava de
## mira, saque, XP e lugar no mapa saem do mesmo caminho. Só não atacam: pastam e fogem juntos.

const STEP: float = 1.0 / 60.0
## Quanto o ponto mais alto do esqueleto desce na morte (a mesma conta dos outros bichos).
const FALLEN_SHARE: float = 0.85

var _prey: Node3D


func before_each() -> void:
	_prey = Node3D.new()
	add_child_autofree(_prey)
	_prey.global_position = Vector3(0.0, 0.0, 30.0)


func test_every_one_is_a_lock_target_with_name_bar_and_crystal() -> void:
	for species in CreatureHerd.SPECIES:
		var animal: Creature = _spawn(species, Vector3.ZERO)

		assert_true(animal._body.has_model(), _name(species))
		assert_true(animal._body.is_in_group(TargetLock.GROUP), _name(species))
		assert_not_null(KarmaCrystal.of(animal._body), _name(species))

		animal._body.mark(true)
		assert_true(animal._body.is_bar_shown(), _name(species))
		assert_true(animal._body._name_tag.is_visible_in_tree(), _name(species))
		assert_eq(animal._body._name_tag.text.to_upper(), _name(species))


func test_a_blow_scares_the_whole_herd_and_nobody_ever_attacks() -> void:
	var hurt: Creature = _spawn(Creature.Species.COW, Vector3.ZERO)
	var other: Creature = _spawn(Creature.Species.COW, Vector3(4.0, 0.0, 0.0))
	var herd: Array[Creature] = [hurt, other]
	var start: float

	hurt.group = herd
	other.group = herd
	await wait_physics_frames(2)
	start = other.global_position.distance_to(_prey.global_position)
	hurt.take_world_impact(_blow_at(hurt, 40.0), _prey)

	assert_lt(hurt.vitals.share(Vitals.Pool.HEALTH), 1.0)
	assert_eq(hurt.mood(), Creature.Mood.FLEE)
	assert_eq(other.mood(), Creature.Mood.FLEE, "o rebanho todo corre")

	_step(other, 2.0)
	assert_gt(other.global_position.distance_to(_prey.global_position), start + 3.0)

	_step(hurt, Creature.FLEE_SECONDS + CreatureStats.STUN_BY_SPECIES[hurt.species] + 0.1)
	assert_eq(hurt.mood(), Creature.Mood.GO_HOME, "apanhou e mesmo assim não revida")


func test_the_player_who_kills_one_gets_its_loot_and_xp() -> void:
	var player: PlayerController = autofree(PlayerController.new())
	var bag: Inventory = _player_bag()

	for species in CreatureHerd.SPECIES:
		var animal: Creature = _spawn(species, Vector3.ZERO)
		var item: StringName = CreatureLoot.LOOT_BY_SPECIES[species]
		var before: int = bag.count_of(item)

		assert_gt(CreatureStats.XP_BY_SPECIES[species], 0.0)
		animal.take_world_impact(_blow_at(animal, 5000.0), player)
		assert_true(animal.vitals.is_dead(), _name(species))
		assert_gt(bag.count_of(item), before, _name(species))


func test_one_the_player_did_not_kill_leaves_nothing() -> void:
	var bag: Inventory = _player_bag()
	var cow: Creature = _spawn(Creature.Species.COW, Vector3.ZERO)

	cow.take_world_impact(_blow_at(cow, 5000.0), add_child_autofree(Node3D.new()))

	assert_true(cow.vitals.is_dead())
	assert_eq(bag.count_of(&"raw_beef"), 0)


func test_burned_meat_comes_out_roasted() -> void:
	assert_eq(CreatureLoot.as_left(&"raw_beef", true), &"roast_meat")
	assert_eq(CreatureLoot.as_left(&"raw_pork", true), &"roast_meat")
	assert_eq(CreatureLoot.as_left(&"hide", true), &"hide")


func test_every_one_has_a_death_that_ends_on_the_ground() -> void:
	for species in CreatureHerd.SPECIES:
		var animal: Creature = _spawn(species, Vector3.ZERO)
		var player: AnimationPlayer = animal.find_child("AnimationPlayer", true, false)
		var skeleton: Skeleton3D = animal.find_child("Skeleton3D", true, false)
		var standing: float = _top(skeleton)

		assert_eq(animal._body.death_clips().size(), 1, _name(species))
		player.play(&"Death")
		player.seek(player.get_animation(&"Death").length, true)
		assert_lt(_top(skeleton), standing * FALLEN_SHARE, _name(species))


## A cápsula deitada no chão, como a do javali, deixava a bola de fogo passar por cima do cavalo.
func test_a_ball_at_chest_height_hits_the_horse() -> void:
	var horse: Creature = _spawn(Creature.Species.HORSE, Vector3.ZERO)
	var hit: Dictionary = CreatureShape.swept_hit(
		horse, Vector3(-5.0, 1.3, 0.0), Vector3(5.0, 1.3, 0.0), 0.1
	)

	assert_false(hit.is_empty())


func test_it_walks_about_without_leaving_home() -> void:
	var cow: Creature = _spawn(Creature.Species.COW, Vector3.ZERO)
	var farthest: float = 0.0

	for second in 60:
		_step(cow, 1.0)
		farthest = maxf(farthest, cow.global_position.length())

	assert_eq(cow.mood(), Creature.Mood.WANDER)
	assert_between(farthest, 1.0, CreatureHerd.ROAM_RADIUS + 0.5)


func test_a_penned_one_never_crosses_the_fence_even_scared() -> void:
	var pig: Creature = _spawn(Creature.Species.PIG, Vector3.ZERO)

	pig.pen = Rect2(-3.0, -2.0, 6.0, 4.0)
	pig.take_world_impact(_blow_at(pig, 20.0), _prey)

	for second in 20:
		_step(pig, 1.0)
		assert_true(
			pig.pen.grow(0.01).has_point(Vector2(pig.global_position.x, pig.global_position.z))
		)


## A velocidade é a do passo dado: presa no canto, a vaca corria parada.
func test_the_fence_stops_the_legs_too() -> void:
	var cow: Creature = _spawn(Creature.Species.COW, Vector3(3.0, 0.0, 2.0))

	cow.pen = Rect2(-3.0, -2.0, 6.0, 4.0)
	cow._move_along(Vector3(1.0, 0.0, 1.0), 5.0, STEP)
	assert_eq(cow._ground_speed, 0.0)

	# It turns round first, on the spot, and then runs at its full speed.
	cow._move_along(Vector3(-1.0, 0.0, -1.0), 5.0, STEP)
	assert_lt(cow._ground_speed, 1.0)

	for _frame in 20:
		cow._move_along(Vector3(-1.0, 0.0, -1.0), 5.0, STEP)

	assert_almost_eq(cow._ground_speed, 5.0, 0.01)


func test_it_stops_at_the_water() -> void:
	var zebra: Creature = _spawn(Creature.Species.ZEBRA, Vector3.ZERO)
	var shore: float = 2.0

	zebra.is_water = func(x: float, _z: float) -> bool: return x > shore
	_prey.global_position = Vector3(-5.0, 0.0, 0.0)
	zebra.alert()
	_step(zebra, 3.0)

	assert_between(zebra.global_position.x, 0.2, shore)


func test_herds_live_around_the_town_and_all_over_the_map() -> void:
	var rings: CreatureRings = CreatureRings.new()
	var is_herd: Callable = func(site: CreatureRings.Site) -> bool:
		return CreatureHerd.has(site.species)
	var ring_herds: Array[CreatureRings.Site]
	var wild: Array[CreatureRings.Site]
	var share: float

	rings.clearing = WildsClearing.hub_default()
	rings.prey = _prey
	rings.place_sites(Wilds.DEFAULT_SEED)
	add_child_autofree(rings)
	rings.set_process(false)
	ring_herds = rings.ring_sites().filter(is_herd)
	wild = rings.sites().slice(rings.ring_sites().size())
	share = float(wild.filter(is_herd).size()) / wild.size()

	assert_gte(ring_herds.size(), 12)
	assert_almost_eq(share, CreatureWildSites.HERD_SHARE, 0.05)


func test_a_pen_is_a_group_like_any_other() -> void:
	var rings: CreatureRings = CreatureRings.new()
	var pen: CreaturePen = autofree(CreaturePen.new())
	var site: CreatureRings.Site

	pen.species = Creature.Species.PIG
	pen.floor_height = 0.03
	pen.area = Rect2(-4.0, -4.0, 8.0, 8.0)
	pen.spots = PackedVector2Array([Vector2(-2.0, 1.0), Vector2(3.0, -2.0)])
	rings.pens = [pen] as Array[CreaturePen]
	rings.ground = func(_x: float, _z: float) -> float: return -0.12
	rings.prey = _prey
	add_child_autofree(rings)
	rings.set_process(false)
	site = rings._site_of_pen(pen)
	rings.use_sites([site] as Array[CreatureRings.Site])
	_let_them_be_born(rings)

	assert_eq(site.members.size(), 2)
	assert_almost_eq(site.members[0].global_position.y, 0.03, 0.001, "no piso, não no relevo")
	assert_eq(site.members[1].species, Creature.Species.PIG)
	assert_eq(site.members[1].pen, pen.area)
	assert_almost_eq(site.members[0].home, Vector3(3.0, 0.03, -2.0), Vector3.ONE * 0.01)


## Montar o bando inteiro de uma vez engasgava o jogo; indo embora no meio, a conta fecha.
func test_a_group_is_born_one_by_one() -> void:
	var rings: CreatureRings = CreatureRings.new()
	var site: CreatureRings.Site = CreatureRings.Site.new(Creature.Species.ZEBRA, Vector3.ZERO)

	rings.ground = func(_x: float, _z: float) -> float: return 0.0
	rings.prey = _prey
	add_child_autofree(rings)
	rings.set_process(false)
	rings.use_sites([site] as Array[CreatureRings.Site])
	rings._process(CreatureRings.CHECK_SECONDS + 0.01)
	assert_eq(site.members.size(), 1)
	assert_gte(rings.alive_count(), 3, "o lugar de todos já está guardado")

	rings._process(0.0)
	assert_eq(site.members.size(), 2)
	assert_same(site.members[0].group, site.members)

	_prey.global_position += Vector3.RIGHT * 1000.0
	rings._process(CreatureRings.CHECK_SECONDS + 0.01)
	assert_eq(rings.alive_count(), 0)


## Só o meio do bando é conferido; quem cairia na água ficava preso nela.
func test_nobody_is_born_in_the_water_beside_the_group() -> void:
	var rings: CreatureRings = CreatureRings.new()
	var site: CreatureRings.Site = CreatureRings.Site.new(Creature.Species.ZEBRA, Vector3.ZERO)

	rings.ground = func(_x: float, _z: float) -> float: return 0.0
	rings.is_water = func(x: float, _z: float) -> bool: return x > 0.5
	rings.prey = _prey
	add_child_autofree(rings)
	rings.set_process(false)
	rings.use_sites([site] as Array[CreatureRings.Site])
	_let_them_be_born(rings)

	assert_gte(site.members.size(), 3)
	assert_true(site.members.all(func(one: Creature) -> bool: return one.home.x <= 0.5))


## Recolhia os de longe mesmo sem caber e eles renasciam na mesma conferida, sem parar.
func test_a_group_that_will_not_fit_sends_nobody_away() -> void:
	var rings: CreatureRings = autofree(CreatureRings.new())
	var far: CreatureRings.Site = CreatureRings.Site.new(
		Creature.Species.COW, Vector3(0.0, 0.0, 130.0)
	)

	rings.prey = _prey
	far.members = [null] as Array[Creature]
	rings._awake = [far] as Array[CreatureRings.Site]
	rings._alive = CreatureRings.MAX_ALIVE

	assert_false(rings._make_room(3, 20.0))
	assert_eq(far.members.size(), 1)


## Uma conferida dos lugares e os quadros que o teto inteiro leva para nascer (um bicho por quadro).
func _let_them_be_born(rings: CreatureRings) -> void:
	rings._process(CreatureRings.CHECK_SECONDS + 0.01)

	for frame in CreatureRings.MAX_ALIVE:
		rings._process(0.0)


func _spawn(species: Creature.Species, spot: Vector3) -> Creature:
	var creature: Creature = Creature.new()

	creature.species = species
	creature.prey = _prey
	creature.position = spot
	creature.seed_random(7)
	add_child_autofree(creature)
	creature.set_physics_process(false)

	return creature


func _step(creature: Creature, seconds: float) -> void:
	for step in roundi(seconds / STEP):
		creature._physics_process(STEP)


func _blow_at(creature: Creature, energy: float) -> Impact:
	var chest: Vector3 = creature.global_position + Vector3.UP * 0.8

	return Impact.new(chest, Vector3.FORWARD, 1.0, energy)


func _player_bag() -> Inventory:
	var bag: Inventory = Inventory.new()

	add_child_autofree(bag)

	return bag


func _top(skeleton: Skeleton3D) -> float:
	var top: float = -INF

	for bone in skeleton.get_bone_count():
		top = maxf(top, (skeleton.global_transform * skeleton.get_bone_global_pose(bone).origin).y)

	return top


func _name(species: Creature.Species) -> String:
	return Creature.Species.keys()[species]
