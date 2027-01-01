extends GutTest
## Quanto mais fundo no castelo a armadura guarda, mais forte ela é (ArmorRank, pedido do dono de
## 01/01): vida, golpe, pressa e experiência só crescem, das enferrujadas de fora à sala das
## estrelas.

const ARMOR: Creature.Species = Creature.Species.LIVING_ARMOR
const HEALTH: Vitals.Pool = Vitals.Pool.HEALTH
const PLAYER: PackedScene = preload("res://features/player/player.tscn")
## Os salões na ordem em que o herói passa por eles (HallsPlan).
const ROOMS: Array[String] = ["Hall of oaths", "Crypt", "Long gallery", "Star chamber"]


func test_every_rank_is_harder_than_the_one_before_and_worth_more() -> void:
	var ranks: Array = ArmorRank.Grade.values().map(ArmorRank.of)

	for index in range(1, ranks.size()):
		var easier: ArmorRank = ranks[index - 1]
		var harder: ArmorRank = ranks[index]

		assert_gt(harder.health, easier.health, harder.title)
		assert_gt(harder.blow, easier.blow, harder.title)
		assert_lt(harder.rest, easier.rest, harder.title)
		assert_gt(harder.worth, easier.worth, harder.title)
		assert_ne(harder.title, easier.title)


func test_each_hall_on_the_way_to_the_throne_holds_stronger_armours() -> void:
	var grades: Array = ROOMS.map(func(room: String) -> int: return HallGuards.GRADE_BY_ROOM[room])
	var climbing: Array = grades.duplicate()

	climbing.sort()
	assert_eq(grades, climbing)
	assert_gt(grades[0], ArmorRank.Grade.RUSTED, "the weakest stand outside")

	for listed: Array in HallsDressing.GUARDS:
		assert_has(HallGuards.GRADE_BY_ROOM, listed[0])


func test_a_guard_wears_the_rank_of_its_hall() -> void:
	var guards: HallGuards = HallGuards.of_room("Star chamber")
	var rank: ArmorRank = ArmorRank.of(ArmorRank.Grade.STARBOUND)
	var guard: Creature

	guards.prey = Node3D.new()
	add_child_autofree(guards.prey)
	add_child_autofree(guards)
	guards._raise_one(HallsDressing.guards_of("Star chamber")[0])
	guard = guards.band()[0]

	assert_almost_eq(
		guard.vitals.maximum(HEALTH), CreatureStats.HEALTH_BY_SPECIES[ARMOR] * rank.health, 0.01
	)
	assert_eq(guard.vitals.share(HEALTH), 1.0)
	assert_eq(guard._artist.share, rank.blow)
	assert_eq(guard._artist.patience, rank.rest)
	assert_eq(guard._body._name_tag.text, "Starbound Armor")
	assert_almost_eq(guard._body.scale.x, rank.size, 0.001)


func test_without_a_rank_it_is_the_armour_of_the_species() -> void:
	var guard: Creature = _armor(null)

	assert_eq(guard.vitals.maximum(HEALTH), CreatureStats.HEALTH_BY_SPECIES[ARMOR])
	assert_eq(guard._artist.share, 1.0)
	assert_eq(guard._artist.patience, 1.0)


## O mesmo golpe do livro, na vida do herói: o da enferrujada tira menos que o da sala das estrelas.
func test_the_same_cut_hurts_more_from_a_higher_rank() -> void:
	var hurts: Array = [ArmorRank.Grade.RUSTED, ArmorRank.Grade.STARBOUND].map(_hurt_by)

	assert_gt(hurts[0], 0.0)
	assert_gt(hurts[1], hurts[0] * 2.0)


func test_its_fall_pays_by_the_rank() -> void:
	var hero: PlayerController = _hero()
	var combat: PlayerCombat = hero.get_node(^"PlayerCombat")
	var gains: Array = []

	for grade: ArmorRank.Grade in [ArmorRank.Grade.RUSTED, ArmorRank.Grade.STARBOUND]:
		var before: float = combat.xp

		CreatureBlows.credit_kill(_armor(ArmorRank.of(grade)), hero, 1, false)
		gains.append(combat.xp - before)

	assert_almost_eq(gains[0], CreatureStats.XP_BY_SPECIES[ARMOR] * 0.5, 0.01)
	assert_gt(gains[1], gains[0] * 3.0)


func _hurt_by(grade: ArmorRank.Grade) -> float:
	var hero: PlayerController = _hero()
	var combat: PlayerCombat = hero.get_node(^"PlayerCombat")
	var guard: Creature = _armor(ArmorRank.of(grade), hero)
	var before: float

	guard.global_position = hero.global_position - Vector3(0.0, 0.0, 1.4)
	before = combat.vitals.value(HEALTH)
	ArtStrike.land(guard, {"strikes": []}, Vector4(0.3, 1.0, 2.6, 160.0), 1, guard._artist.share)

	return before - combat.vitals.value(HEALTH)


func _hero() -> PlayerController:
	var hero: PlayerController = PLAYER.instantiate()

	add_child_autofree(hero)
	hero.set_physics_process(false)

	return hero


func _armor(rank: ArmorRank, prey: Node3D = null) -> Creature:
	var armor: Creature = Creature.new()

	armor.species = ARMOR
	armor.tactics = ArmorTactics.of_role(ArmorTactics.WARRIOR)
	armor.tactics.rank = rank
	armor.prey = prey
	armor.ground = func(_x: float, _z: float) -> float: return 0.0
	add_child_autofree(armor)
	armor.set_physics_process(false)

	return armor
