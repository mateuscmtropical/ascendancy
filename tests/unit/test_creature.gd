extends GutTest
## Bichos de luta: apanham dos golpes do jogador, não um do outro; o javali só vem provocado e foge
## fraco; o slime vem ao ver; o lobo rodeia e só um morde por vez; o arqueiro atira de longe; morto
## dá XP e o lugar volta depois; os lugares ficam nos anéis certos; o modelo anda, corre e não
## corta o ataque.

const FLAT_GROUND: float = 0.0
const STEPS_PER_SECOND: int = 60

var _prey: Node3D
var _xp_earned: Array[float] = []


func before_each() -> void:
	_prey = Node3D.new()
	_xp_earned.clear()
	add_child_autofree(_prey)


func earn_xp(amount: float) -> void:
	_xp_earned.append(amount)


func test_a_player_blow_hurts_and_a_creature_blow_does_not() -> void:
	var slime: Creature = _spawn(Creature.Species.SLIME, Vector3(30.0, 0.0, 0.0))
	var other: Creature = _spawn(Creature.Species.SLIME, Vector3(40.0, 0.0, 0.0))

	slime.take_world_impact(_blow_at(slime, 20.0), other)
	assert_eq(slime.vitals.value(Vitals.Pool.HEALTH), 60.0)

	slime.take_world_impact(_blow_at(slime, 20.0), _prey)
	assert_almost_eq(slime.vitals.value(Vitals.Pool.HEALTH), 40.0, 1.0)


func test_the_boar_ignores_the_player_until_struck_then_flees_when_weak() -> void:
	var boar: Creature = _spawn(Creature.Species.BOAR, Vector3(2.0, 0.0, 0.0))

	await wait_physics_frames(5)
	assert_eq(boar.mood(), Creature.Mood.WANDER, "perto, mas ninguém mexeu com ele")

	boar.take_world_impact(_blow_at(boar, 30.0), _prey)
	assert_eq(boar.mood(), Creature.Mood.HUNT)

	boar.take_world_impact(_blow_at(boar, 70.0), _prey)
	assert_eq(boar.mood(), Creature.Mood.FLEE, "com 20 de 120")
	assert_true(boar.is_stunned(), "o golpe que o quebra atordoa, mesmo logo depois do outro")
	_step(boar, Creature.BREAK_STUN_SECONDS * 0.8)
	assert_true(boar.is_stunned(), "cambaleia antes de sair correndo")


func test_the_slime_comes_when_it_sees_the_player() -> void:
	var slime: Creature = _spawn(Creature.Species.SLIME, Vector3(8.0, 0.0, 0.0))

	await wait_physics_frames(2)
	_step(slime, Creature.NOTICE_SECONDS + 0.1)

	assert_eq(slime.mood(), Creature.Mood.HUNT)


func test_struck_creature_calls_its_whole_group() -> void:
	var group: Array[Creature] = [
		_spawn(Creature.Species.BOAR, Vector3(40.0, 0.0, 0.0)),
		_spawn(Creature.Species.BOAR, Vector3(42.0, 0.0, 0.0)),
	]

	_share_group(group)
	group[0].take_world_impact(_blow_at(group[0], 20.0), _prey)

	assert_eq(group[1].mood(), Creature.Mood.HUNT)


func test_only_one_wolf_of_the_pack_lunges_at_a_time() -> void:
	var pack: Array[Creature] = []
	var winding: int = 0

	for index in 4:
		pack.append(_spawn(Creature.Species.WOLF, Vector3(1.0 + index * 0.3, 0.0, 0.0)))

	_share_group(pack)

	# Um segundo e meio: o respiro do bando (PackHunt.BREATH) e a abertura do primeiro golpe.
	for frame in 90:
		await wait_physics_frames(1)
		winding = maxi(winding, pack.filter(_is_winding_up).size())

	assert_eq(winding, 1)


func test_the_archer_shoots_from_afar() -> void:
	var archer: Creature = _spawn(Creature.Species.GOBLIN, Vector3(15.0, 0.0, 0.0), true)

	await wait_physics_frames(1)

	for tick in STEPS_PER_SECOND * 5:
		if get_children().any(_is_arrow):
			break

		archer._physics_process(1.0 / STEPS_PER_SECOND)

	assert_gte(get_children().filter(_is_arrow).size(), 1)
	assert_gt(archer.global_position.distance_to(_prey.global_position), CreatureArcher.ARCHER_KEEP)


func test_a_creature_killed_by_the_player_gives_xp_and_its_loot() -> void:
	var player: PlayerController = PlayerController.new()
	var slime: Creature = _spawn(Creature.Species.SLIME, Vector3(40.0, 0.0, 0.0))
	var inventory: Inventory = Inventory.new()

	add_child_autofree(inventory)
	add_to_group(PlayerCombat.XP_GROUP)
	slime.take_world_impact(_blow_at(slime, 100.0), player)
	remove_from_group(PlayerCombat.XP_GROUP)
	player.free()

	assert_eq(_xp_earned, [CreatureStats.XP_BY_SPECIES[Creature.Species.SLIME]])
	assert_eq(inventory.count_of(&"slime_jelly"), 1, "a geleia vai para o inventário")


func test_a_slash_at_chest_height_lands_on_a_standing_goblin() -> void:
	var goblin: Creature = _spawn(Creature.Species.GOBLIN, Vector3(30.0, 0.0, 0.0))
	var fighter: UnarmedFighter = UnarmedFighter.new()
	var player_spot: Vector3 = goblin.global_position + Vector3(0.0, 0.0, 1.5)
	var slash: Impact

	fighter.request_attack(UnarmedFighter.Attack.SLASH)
	slash = fighter.impact_of(fighter.current_move(), player_spot, Vector3.FORWARD)
	fighter.free()
	goblin.take_world_impact(slash, _prey)

	assert_lt(
		goblin.vitals.value(Vitals.Pool.HEALTH),
		CreatureStats.HEALTH_BY_SPECIES[Creature.Species.GOBLIN] - 15.0,
		"o corpo em pé vai do pé à cabeça, não é uma bola no chão"
	)


func test_a_cut_arriving_in_stretches_hurts_once_at_the_seam() -> void:
	var goblin: Creature = _spawn(Creature.Species.GOBLIN, Vector3(30.0, 0.0, 0.0))
	var chest: Vector3 = goblin.global_position + Vector3.UP
	var whole: Impact = Impact.new(chest + Vector3.LEFT * 3.0, Vector3.RIGHT, 0.8, 300.0, 6.0)
	var first: Impact = Impact.new(whole.origin, Vector3.RIGHT, 0.8, 300.0, 3.0)
	var second: Impact = Impact.new(chest, Vector3.RIGHT, 0.8, 300.0, 3.0)
	var full: float = CreatureStats.HEALTH_BY_SPECIES[Creature.Species.GOBLIN]

	first.whole = whole
	second.whole = whole
	goblin.take_world_impact(first, _prey)
	goblin.take_world_impact(second, _prey)

	assert_almost_eq(
		goblin.vitals.value(Vitals.Pool.HEALTH),
		full - Vitals.damage_from_energy(300.0),
		1.0,
		"a lâmina passou uma vez"
	)


func test_a_group_never_piles_up_inside_the_player() -> void:
	var group: Array[Creature] = []
	var gap: float = CreatureStats.BODY_BY_SPECIES[Creature.Species.SLIME].x * 2.0

	for index in 4:
		group.append(_spawn(Creature.Species.SLIME, Vector3(0.5, 0.0, 0.0)))

	_share_group(group)

	for member in group:
		member.alert()

	_step_all(group, 3.0)

	for index in group.size():
		var member: Creature = group[index]
		var next: Creature = group[(index + 1) % group.size()]
		var to_prey: float = _flat_distance(member.global_position, _prey.global_position)

		assert_gt(to_prey, CreatureShape.PREY_RADIUS, "fora do jogador")
		assert_gt(_flat_distance(member.global_position, next.global_position), gap * 0.9)


func test_a_spell_kill_counts_for_the_player_who_cast_it() -> void:
	var player: PlayerController = PlayerController.new()
	var spell: Node3D = Node3D.new()
	var slime: Creature = _spawn(Creature.Species.SLIME, Vector3(40.0, 0.0, 0.0))

	player.add_child(spell)
	add_to_group(PlayerCombat.XP_GROUP)
	slime.take_world_impact(_blow_at(slime, 999.0), spell)
	remove_from_group(PlayerCombat.XP_GROUP)
	player.free()

	assert_eq(_xp_earned, [CreatureStats.XP_BY_SPECIES[Creature.Species.SLIME]])


func test_a_fleeing_boar_limps_slower_than_a_trot_and_comes_back_still_hurt() -> void:
	var boar: Creature = _spawn(Creature.Species.BOAR, Vector3(2.0, 0.0, 0.0))
	var start: Vector3
	var health: float

	boar.take_world_impact(_blow_at(boar, 100.0), _prey)
	health = boar.vitals.value(Vitals.Pool.HEALTH)
	start = boar.global_position
	_step(boar, 1.0)

	assert_eq(boar.mood(), Creature.Mood.FLEE)
	assert_lt(
		start.distance_to(boar.global_position),
		PlayerController.SPEED_BY_STANCE[PlayerController.Stance.RUN],
		"o trote do jogador alcança"
	)

	# a fuga só começa depois de ele cambalear (BREAK_STUN_SECONDS)
	_step(boar, Creature.FLEE_SECONDS + Creature.BREAK_STUN_SECONDS)

	assert_eq(boar.mood(), Creature.Mood.HUNT, "volta a investir")
	assert_eq(boar.vitals.value(Vitals.Pool.HEALTH), health, "sem ter sarado")


func test_after_its_string_the_wolf_stays_put_for_a_moment() -> void:
	var wolf: Creature = _spawn(Creature.Species.WOLF, Vector3(1.5, 0.0, 0.0))
	var spot: Vector3

	wolf.alert()
	_step_until_recovering(wolf)
	spot = wolf.global_position
	_step(wolf, wolf._recover * 0.6)

	# O corpo ainda se assenta um passo depois do último golpe; ele não sai atrás do jogador.
	assert_true(wolf.is_recovering(), "a abertura para revidar")
	assert_lt(wolf.global_position.distance_to(spot), 0.4)


func test_a_struck_wolf_loses_its_bite_and_stands_stunned_but_the_brute_does_not() -> void:
	var wolf: Creature = _spawn(Creature.Species.WOLF, Vector3(1.5, 0.0, 0.0))
	var brute: Creature = _spawn(Creature.Species.SLIME_BRUTE, Vector3(-1.5, 0.0, 0.0))
	var spot: Vector3

	wolf.alert()

	for tick in STEPS_PER_SECOND * 5:
		if wolf.is_winding_up():
			break

		wolf._physics_process(1.0 / STEPS_PER_SECOND)

	assert_true(wolf.is_winding_up(), "armando a mordida")
	wolf.take_world_impact(_blow_at(wolf, 20.0), _prey)
	spot = wolf.global_position
	_step(wolf, CreatureStats.STUN_BY_SPECIES[Creature.Species.WOLF] * 0.8)

	assert_true(wolf.is_stunned(), "ainda se recuperando do golpe")
	assert_false(wolf.is_winding_up(), "a mordida foi perdida")
	assert_false(wolf.is_recovering(), "não mordeu")
	assert_lt(wolf.global_position.distance_to(spot), 0.3, "parado: só o empurrão do golpe")

	brute.take_world_impact(_blow_at(brute, 20.0), _prey)
	assert_false(brute.is_stunned(), "o slime forte aguenta firme")


func test_a_cornered_archer_fights_back_up_close() -> void:
	var archer: Creature = _spawn(Creature.Species.GOBLIN, Vector3(1.5, 0.0, 0.0), true)
	var start: Vector3 = archer.global_position

	archer.alert()
	_step(archer, 0.2)

	assert_true(archer.is_winding_up(), "briga em vez de recuar para sempre")
	assert_lt(archer.global_position.distance_to(start), 1.5, "no máximo um pulo, já atirando")


func test_sites_sit_in_their_rings_and_a_dead_group_comes_back_later() -> void:
	var rings: CreatureRings = CreatureRings.new()
	var clearing: WildsClearing = WildsClearing.hub_default()
	var site: CreatureRings.Site

	rings.clearing = clearing
	rings.ground = func(_x: float, _z: float) -> float: return FLAT_GROUND
	rings.prey = _prey
	rings.place_sites(7)
	add_child_autofree(rings)

	for each in rings.ring_sites():
		var ring: Vector2 = CreatureRings.RING_BY_SPECIES.get(
			each.species, CreatureRings.HERD_RING_BY_SPECIES.get(each.species)
		)
		var distance: float = clearing.distance_to_footprint(each.spot.x, each.spot.z)

		assert_between(distance, ring.x, ring.y, "%s" % each.species)

	site = rings.ring_sites()[0]
	_prey.global_position = site.spot
	await wait_seconds(CreatureRings.CHECK_SECONDS + 0.1)

	assert_false(site.members.is_empty(), "nasceu com o jogador perto")

	for member in site.members.duplicate():
		member.take_world_impact(_blow_at(member, 999.0), _prey)

	assert_true(site.members.is_empty())
	assert_gt(site.back_at_seconds, CreatureRings.RESPAWN_SECONDS - 1.0)


## Regressão do dono ("não achei os mobs"): os bandos de cada espécie ficavam num lado só da vila.
func test_every_species_surrounds_the_village() -> void:
	var rings: CreatureRings = CreatureRings.new()
	var angles_by_species: Dictionary[Creature.Species, Array] = {}

	rings.clearing = WildsClearing.hub_default()
	rings.prey = _prey
	rings.place_sites(7)
	add_child_autofree(rings)

	for site in rings.sites():
		var angles: Array = angles_by_species.get_or_add(site.species, [])

		angles.append(fposmod(atan2(site.spot.x, site.spot.z), TAU))

	for species in angles_by_species:
		assert_lt(_widest_gap(angles_by_species[species]), PI, "%s" % species)


func test_a_creature_model_walks_runs_and_plays_its_blows_through_once() -> void:
	var body: CreatureBody = CreatureBody.new()
	var player: AnimationPlayer

	add_child_autofree(body)
	body._build_model(_fake_model(), Creature.Species.BOAR)
	body._build_bar(1.0)
	player = body.find_child("AnimationPlayer", true, false)

	body.follow(0.016, 1.0, 0.0, 1.0)
	assert_eq(player.current_animation, String(CreatureBody.IDLE_CLIP))

	body.follow(0.016, 1.0, 1.0, 1.0)
	assert_eq(player.current_animation, String(CreatureBody.WALK_CLIP))

	body.follow(0.016, 1.0, 5.0, 1.0)
	assert_eq(player.current_animation, String(CreatureBody.RUN_CLIP))

	body.wind_up(0.4)
	body.follow(0.016, 1.0, 5.0, 1.0)
	assert_eq(
		player.current_animation, String(CreatureBody.ATTACK_CLIP), "o passo não corta o ataque"
	)


func _spawn(species: Creature.Species, spot: Vector3, is_archer: bool = false) -> Creature:
	var creature: Creature = Creature.new()

	creature.species = species
	creature.is_archer = is_archer
	creature.prey = _prey
	creature.ground = func(_x: float, _z: float) -> float: return FLAT_GROUND
	creature.position = spot
	creature.group = [creature]
	add_child_autofree(creature)

	return creature


## Roda o bicho por seconds de jogo, no passo de física do jogo, sem esperar quadros.
func _step(creature: Creature, seconds: float) -> void:
	for tick in ceili(seconds * STEPS_PER_SECOND):
		creature._physics_process(1.0 / STEPS_PER_SECOND)


func _step_all(creatures: Array[Creature], seconds: float) -> void:
	for tick in ceili(seconds * STEPS_PER_SECOND):
		_step_each(creatures)


func _step_each(creatures: Array[Creature]) -> void:
	for creature in creatures:
		creature._physics_process(1.0 / STEPS_PER_SECOND)


func _flat_distance(from: Vector3, to: Vector3) -> float:
	return Vector2(from.x - to.x, from.z - to.z).length()


func _step_until_recovering(creature: Creature) -> void:
	for tick in STEPS_PER_SECOND * 40:
		# No fim da cadeia, já sem golpe ligado a caminho; um passo para trás no fim dela só
		# deixa um resto de abertura.
		if creature._recover > 0.2 and not creature.has_lunge_turn():
			return

		creature._physics_process(1.0 / STEPS_PER_SECOND)


func _share_group(group: Array[Creature]) -> void:
	for member in group:
		member.group = group


func _is_winding_up(creature: Creature) -> bool:
	return creature.is_winding_up()


func _is_arrow(node: Node) -> bool:
	return node is CreatureArrow


## From the hero outwards, as every blow of his: aimed at a fixed side it threw one wolf in sixty
## into him, and what set the two bodies apart again counted as the wolf having walked.
func _blow_at(creature: Creature, energy: float) -> Impact:
	var lift: float = CreatureStats.BODY_BY_SPECIES[creature.species].x
	var center: Vector3 = creature.global_position + Vector3.UP * lift
	var away: Vector3 = creature.global_position - _prey.global_position

	return Impact.new(center, Vector3(away.x, 0.0, away.z).normalized(), 1.0, energy)


func _fake_model() -> PackedScene:
	var root: Node3D = Node3D.new()
	var player: AnimationPlayer = AnimationPlayer.new()
	var library: AnimationLibrary = AnimationLibrary.new()
	var scene: PackedScene = PackedScene.new()

	for clip in [&"Idle", &"Walk", &"Run", &"Attack", &"Hit", &"Death"]:
		var animation: Animation = Animation.new()

		animation.length = 0.5
		library.add_animation(clip, animation)

	player.name = "AnimationPlayer"
	player.add_animation_library(&"", library)
	root.add_child(player)
	player.owner = root
	scene.pack(root)
	root.free()

	return scene


## O maior vão de ângulo entre lugares vizinhos (em volta do círculo).
func _widest_gap(angles: Array) -> float:
	var sorted: Array = angles.duplicate()
	var widest: float = 0.0

	sorted.sort()

	for index in sorted.size():
		var is_last: bool = index == sorted.size() - 1
		var next: float = sorted[(index + 1) % sorted.size()] + (TAU if is_last else 0.0)

		widest = maxf(widest, next - sorted[index])

	return widest
