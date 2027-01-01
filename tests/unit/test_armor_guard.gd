extends GutTest
## A guarda da armadura viva (ArmorGuard; itens 35 e 38 do dono, 01/01): no meio da cadeia dela o
## golpe do herói quase não entra e não a interrompe; depois do último acerto ela fica aberta; no
## resto o escudo erguido segura o golpe de frente, gasta e quebra, e o guerreiro cai num joelho
## (ArmorWard mostra tudo isso).

const ARMOR: Creature.Species = Creature.Species.LIVING_ARMOR
const HEALTH: Vitals.Pool = Vitals.Pool.HEALTH
const WARRIOR: String = ArmorTactics.WARRIOR
const PLAYER: PackedScene = preload("res://features/player/player.tscn")
const LIGHT: float = ArmorGuard.LIGHT
## Os golpes pesados de mão (UnarmedFighter) passam disto.
const HEAVY: float = 140.0
const STEP: float = 1.0 / 60.0

var _prey: Node3D


func before_each() -> void:
	_prey = Node3D.new()
	add_child_autofree(_prey)
	_prey.global_position = Vector3(0.0, 0.0, 2.0)


func test_the_raised_shield_holds_the_front_and_not_the_back_nor_magic() -> void:
	var armor: Creature = _armor()
	var front: Vector3 = -armor.global_basis.z

	assert_true(armor.tactics.guard.is_raised())
	assert_almost_eq(_taken(armor, _blow(front, LIGHT)), LIGHT * 0.2, 0.1)
	assert_almost_eq(_taken(_armor(), _blow(front, 90.0)), 90.0 * 0.2, 0.1, "nem com mais força")
	assert_almost_eq(_taken(_armor(), _blow(-front, LIGHT)), LIGHT, 0.1, "as costas ficam nuas")
	assert_almost_eq(
		_taken(_armor(), _blow(front, LIGHT, true)), LIGHT, 0.1, "magia passa por cima"
	)


func test_asleep_it_holds_nothing() -> void:
	var armor: Creature = _armor()

	armor._mood = Creature.Mood.WANDER
	assert_almost_eq(_taken(armor, _blow(-armor.global_basis.z, LIGHT)), LIGHT, 0.1)


## A da sala dos juramentos aguenta três golpes leves; o terceiro a abre, e aí tudo entra.
func test_enough_blows_break_the_guard_and_leave_it_open() -> void:
	var armor: Creature = _armor()
	var guard: ArmorGuard = armor.tactics.guard
	var front: Vector3 = -armor.global_basis.z

	guard.nerve = 0.0
	watch_signals(guard)
	_taken(armor, _blow(front, LIGHT))
	_taken(armor, _blow(front, LIGHT))
	assert_signal_not_emitted(guard, "broke")
	assert_almost_eq(guard.left(), 1.0 / 3.0, 0.01)

	_taken(armor, _blow(front, LIGHT))
	assert_signal_emit_count(guard, "broke", 1)
	assert_true(armor.is_stunned())
	assert_almost_eq(_taken(armor, _blow(front, LIGHT)), LIGHT, 0.1)
	_step(armor, ArmorGuard.BROKEN_SECONDS - 0.1)
	assert_true(armor.is_stunned(), "aberta até o fim")
	_step(armor, 0.2)
	assert_false(armor.is_stunned())


func test_a_heavy_blow_wears_the_guard_more_and_gets_further_in() -> void:
	var armor: Creature = _armor()

	assert_almost_eq(
		_taken(armor, _blow(-armor.global_basis.z, HEAVY)),
		Vitals.damage_from_energy(HEAVY) * ArmorGuard.SHARES[ArmorGuard.Hold.SHIELD].y,
		0.1
	)
	assert_true(armor.is_stunned(), "um golpe segurado até o fim quebra a guarda inteira")


func test_left_alone_the_guard_comes_back_whole() -> void:
	var armor: Creature = _armor()
	var guard: ArmorGuard = armor.tactics.guard

	guard.nerve = 0.0
	_taken(armor, _blow(-armor.global_basis.z, LIGHT))
	assert_lt(guard.left(), 1.0)
	armor._seconds += ArmorGuard.REFILL_SECONDS + 0.1
	assert_eq(guard.left(), 1.0)


## Item 38: batendo entre um golpe e outro dela o herói quase não fere, e ela segue a cadeia.
func test_in_the_middle_of_its_chain_a_blow_barely_lands_and_does_not_stop_it() -> void:
	for role: String in [WARRIOR, ArmorTactics.ASSASSIN]:
		var armor: Creature = _armor(role)
		var move: StringName = &"measured_cuts" if role == WARRIOR else &"twin_fangs"

		move = move if armor._artist.knows(move) else armor._artist._moves.keys()[0]
		armor._artist.answer(move)
		_step(armor, 0.2)
		assert_almost_eq(
			_taken(armor, _blow(-armor.global_basis.z, LIGHT)),
			LIGHT * ArmorGuard.SHARES[ArmorGuard.Hold.STEEL].x,
			0.1,
			role
		)
		assert_eq(armor._artist.current(), move, role + " não para por causa dele")
		assert_false(armor.is_stunned())


## A abertura é só no fim: entre o último acerto e o escudo de novo erguido.
func test_after_its_last_blow_it_stays_open_and_then_the_shield_goes_up() -> void:
	var armor: Creature = _armor()
	var guard: ArmorGuard = armor.tactics.guard
	var front: Vector3 = -armor.global_basis.z

	armor._artist.longest = 1
	armor._artist.answer(&"windup_cut")

	while armor._artist.holds_turn():
		assert_false(guard.is_open())
		_step(armor, STEP)

	assert_true(guard.is_open())
	assert_almost_eq(_taken(armor, _blow(front, LIGHT)), LIGHT, 0.1)
	armor._seconds = armor._artist.struck_at + guard.open + 0.01
	armor._artist.drop()
	assert_false(guard.is_open())
	assert_true(guard.is_raised())


## O cavaleiro não se atordoa com Força até 17 (item 13): quem sente a defesa na hora é a guarda.
func test_two_timely_defences_break_the_guard() -> void:
	var hero: PlayerController = _hero()
	var armor: Creature = _armor()

	watch_signals(armor.tactics.guard)
	armor._stagger(false, 0.5, hero)
	assert_false(armor.is_stunned())
	assert_signal_not_emitted(armor.tactics.guard, "broke")
	armor._stagger(false, 0.5, hero)
	assert_signal_emitted(armor.tactics.guard, "broke")


func test_strength_breaks_the_guard_sooner() -> void:
	var hero: PlayerController = _hero()
	var attributes: HeroAttributes = hero.get_node(^"PlayerCombat").attributes
	var impact: Impact = _blow(Vector3.FORWARD, LIGHT)
	var plain: float = ArmorGuard._weight_of(impact, hero)

	attributes.set_level(HeroAttributes.Stat.STRENGTH, 20, hero.get_node(^"Vitals"))
	assert_gt(ArmorGuard._weight_of(impact, hero), plain * 1.3)


func test_who_fights_from_afar_has_no_guard() -> void:
	for role: String in [ArmorTactics.ARCHER, ArmorTactics.MAGE]:
		var armor: Creature = _armor(role)

		assert_null(ArmorGuard.held_by(armor))
		assert_almost_eq(_taken(armor, _blow(-armor.global_basis.z, LIGHT)), LIGHT, 0.1, role)


func test_the_shield_is_seen_going_up_taking_the_blow_and_giving_way() -> void:
	var armor: Creature = await _seen_armor()
	var ward: ArmorWard = ArmorWard.of(armor._body)
	var shield: ArmorIron = (armor._body._model as LivingArmorModel).strikes.shield()
	var front: Vector3 = -armor.global_basis.z

	armor.tactics.guard.nerve = 0.0
	await wait_seconds(0.5)
	assert_eq(ward.shown(), ArmorWard.RAISED)
	assert_gt(ward.influence, 0.9)
	assert_almost_eq(shield.ward, ArmorWard.LIT.x, 0.02, "aceso com a guarda inteira")

	_taken(armor, _blow(front, LIGHT))
	assert_eq(ward.shown(), ArmorWard.STRUCK)
	assert_eq(ward._flash, 1.0)
	await wait_seconds(0.9)
	assert_eq(ward.shown(), ArmorWard.RAISED, "e volta a se erguer")
	assert_gt(shield.ward, ArmorWard.LIT.x + 0.1, "mais claro com menos guarda")

	_taken(armor, _blow(front, LIGHT))
	_taken(armor, _blow(front, LIGHT))
	assert_eq(ward.shown(), ArmorWard.NOTHING)
	assert_eq(armor.pose_player().current_animation, String(CreatureFlinch.BROKEN_CLIP))
	await wait_seconds(0.5)
	assert_eq(shield.ward, 0.0, "o fogo do escudo acabou")
	_taken(armor, _blow(front, LIGHT))
	assert_eq(
		armor.pose_player().current_animation,
		String(CreatureFlinch.BROKEN_CLIP),
		"o golpe não o tira do joelho"
	)


func test_spent_after_its_chain_it_hangs_over_its_lowered_shield() -> void:
	var armor: Creature = await _seen_armor()
	var ward: ArmorWard = ArmorWard.of(armor._body)

	armor._artist.struck_at = armor._seconds - ArmorWard.SPENT_AFTER - 0.01
	await wait_process_frames(3)
	assert_eq(ward.shown(), ArmorWard.SPENT)
	armor._body.show_hit()
	await wait_process_frames(2)
	assert_eq(ward.shown(), ArmorWard.NOTHING, "o tranco do golpe é do corpo todo")


func test_every_clip_of_the_guard_exists() -> void:
	var library: AnimationLibrary = ArtBook.LIBRARIES[&"armor"]

	for clip: StringName in [ArmorWard.RAISED, ArmorWard.STRUCK, ArmorWard.SPENT]:
		assert_true(library.has_animation(clip), clip)

	assert_eq(library.get_animation(ArmorWard.RAISED).loop_mode, Animation.LOOP_LINEAR)
	assert_eq(library.get_animation(ArmorWard.SPENT).loop_mode, Animation.LOOP_LINEAR)
	assert_gt(
		library.get_animation(&"Warrior_Guard_Break").length,
		ArmorGuard.BROKEN_SECONDS,
		"o corpo não acaba de se levantar antes de ela poder lutar"
	)


## Quanto de vida o golpe tirou.
func _taken(armor: Creature, impact: Impact) -> float:
	var before: float = armor.vitals.value(HEALTH)

	# No meio do corpo, onde quer que ela esteja: longe dele o golpe perde força.
	impact.origin = armor.global_position + Vector3.UP * 0.9
	armor.take_world_impact(impact, _prey)

	return before - armor.vitals.value(HEALTH)


func _blow(heading: Vector3, energy: float, is_spell: bool = false) -> Impact:
	var impact: Impact = Impact.new(Vector3.ZERO, heading, 1.0, energy)

	impact.is_spell = is_spell

	return impact


func _step(creature: Creature, seconds: float) -> void:
	for tick in ceili(seconds / STEP):
		creature._physics_process(STEP)


func _hero() -> PlayerController:
	var hero: PlayerController = PLAYER.instantiate()

	add_child_autofree(hero)
	hero.set_physics_process(false)

	return hero


## Uma da sala dos juramentos, caçando a presa, parada no meio do mundo.
func _armor(role: String = WARRIOR) -> Creature:
	var armor: Creature = Creature.new()

	armor.species = ARMOR
	armor.tactics = ArmorTactics.of_role(role)
	armor.tactics.rank = ArmorRank.of(ArmorRank.Grade.SWORN)
	armor.prey = _prey
	armor.group = [armor]
	armor.ground = func(_x: float, _z: float) -> float: return 0.0
	add_child_autofree(armor)
	armor.set_physics_process(false)
	armor.alert()

	return armor


## A mesma, já de pé e acordada também no desenho.
func _seen_armor() -> Creature:
	var armor: Creature = _armor()

	await wait_seconds(0.9)

	return armor
