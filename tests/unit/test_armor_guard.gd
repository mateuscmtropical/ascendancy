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

		while role == ArmorTactics.ASSASSIN and not armor._artist.is_engaged():
			_step(armor, STEP)

		assert_almost_eq(
			_taken(armor, _blow(-armor.global_basis.z, LIGHT)),
			LIGHT * ArmorGuard.SHARES[ArmorGuard.Hold.STEEL].x,
			0.1,
			role
		)
		assert_eq(armor._artist.current(), move, role + " não para por causa dele")
		assert_false(armor.is_stunned())


## Item 46: no revezamento a hora de bater é quando a assassina entra e quando ela sai. Até o
## primeiro acerto dela não há aço no ar, e o golpe dele entra inteiro; mas ela não para por isso.
func test_an_assassin_coming_in_can_be_struck_until_her_first_blow() -> void:
	var armor: Creature = _armor(ArmorTactics.ASSASSIN)

	armor._artist.answer(&"twin_stab")
	assert_almost_eq(_taken(armor, _blow(-armor.global_basis.z, LIGHT)), LIGHT, 0.1)
	assert_eq(armor._artist.current(), &"twin_stab")
	armor._artist.ending = ArmorStalk.AWAY

	while armor._artist.current() != ArmorStalk.AWAY:
		_step(armor, STEP)

	assert_almost_eq(_taken(armor, _blow(-armor.global_basis.z, LIGHT)), LIGHT, 0.1, "leaving")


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


func test_every_clip_of_the_guard_exists() -> void:
	var library: AnimationLibrary = ArtBook.LIBRARIES[&"armor"]

	for clip: StringName in [ArmorWard.RAISED, ArmorWard.STRUCK]:
		assert_true(library.has_animation(clip), clip)

	assert_eq(library.get_animation(ArmorWard.RAISED).loop_mode, Animation.LOOP_LINEAR)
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


## A magia e as costas deixam passar o dano, mas o terceiro acerto não rouba a vez dela.
func test_unblocked_hits_cannot_break_poise_in_the_middle_of_a_chain() -> void:
	var hero := _hero()
	var combat: PlayerCombat = hero.get_node(^"PlayerCombat")
	combat.attributes.set_level(HeroAttributes.Stat.STRENGTH, 18, combat.vitals)

	for role: String in [WARRIOR, ArmorTactics.ASSASSIN]:
		for spell: bool in [true, false]:
			var armor := _armor(role)
			var move := &"measured_cuts" if role == WARRIOR else &"twin_stab"
			var author: Node3D = hero.get_node(^"FireballSpell") if spell else hero
			var before := armor.vitals.value(HEALTH)
			armor._artist.answer(move)
			for hit in CreatureBlows.HITS_TO_BREAK[ARMOR]:
				var way := armor.global_basis.z * (-1.0 if spell else 1.0)
				var impact := _blow(way, 8.0, spell)
				impact.origin = armor.global_position + Vector3.UP
				armor.take_world_impact(impact, author)
			var case := "%s magia=%s" % [role, spell]
			assert_lt(armor.vitals.value(HEALTH), before, case)
			assert_false(armor.is_stunned(), case)
			assert_eq(armor._artist.current(), move, case)
			armor._artist.drop()
			for hit in CreatureBlows.HITS_TO_BREAK[ARMOR]:
				var impact := _blow(armor.global_basis.z, 8.0, spell)
				impact.origin = armor.global_position + Vector3.UP
				armor.take_world_impact(impact, author)
				assert_eq(armor.is_stunned(), hit + 1 == CreatureBlows.HITS_TO_BREAK[ARMOR], case)


func test_wind_and_eclipse_do_not_cancel_a_chain_or_play_a_fall_over_it() -> void:
	for role: String in [WARRIOR, ArmorTactics.ASSASSIN]:
		var armor := _armor(role)
		var move := &"measured_cuts" if role == WARRIOR else &"twin_stab"
		armor._artist.answer(move)
		SpellTouch.daze(armor, GustSpell.DAZE_SECONDS)
		assert_eq(armor._artist.current(), move, role)
		HeavyFall.take(armor, Vector3.FORWARD, true)
		assert_false(CreatureFlinch.is_down(armor.pose_player()), role)
		assert_eq(armor._artist.current(), move, role)
		assert_false(armor.is_stunned(), role)


func test_running_charged_and_twin_blows_at_high_level_keep_the_turn() -> void:
	var hero := _hero()
	var combat: PlayerCombat = hero.get_node(^"PlayerCombat")
	var fighter: UnarmedFighter = hero.get_node(^"UnarmedFighter")
	var sword := WieldedWeapon.of(&"espada_longa")
	fighter.weapon_by_attack[UnarmedFighter.Attack.SLASH] = sword
	fighter.weapon_by_attack[UnarmedFighter.Attack.TWIN] = WieldedWeapon.pair(sword, sword)
	_prey = hero
	for level in [7, 100, 451]:
		combat.set_level(level)
		combat.attributes.set_level(
			HeroAttributes.Stat.STRENGTH, mini(9 + level, 100), combat.vitals
		)
		for move in [
			FighterMoves.Move.SLASH_RUNNING,
			FighterMoves.Move.SLASH_HEAVY,
			FighterMoves.Move.TWIN_SWEEP,
			FighterMoves.Move.TWIN_HEAVY_CUT
		]:
			var armor := _armor()
			var front := -armor.global_basis.z
			var before := armor.vitals.value(HEALTH)
			var twin: bool = (
				move in [FighterMoves.Move.TWIN_SWEEP, FighterMoves.Move.TWIN_HEAVY_CUT]
			)
			fighter._attack = UnarmedFighter.Attack.TWIN if twin else UnarmedFighter.Attack.SLASH
			var feet := armor.global_position - front * (1.0 + sword.reach)
			var blow := fighter.impact_of(move, feet, front)
			var case := "nível %d, golpe %d" % [level, move]
			assert_almost_eq(before, 380.0 * HeroLevel.damage_scale(level), 0.1, case)
			armor._artist.answer(&"measured_cuts")
			armor.take_world_impact(blow, hero)
			assert_lt(armor.vitals.value(HEALTH), before, case)
			assert_false(armor.is_stunned(), case)
			assert_eq(armor._artist.current(), &"measured_cuts", case)


func test_at_full_strength_the_guard_breaks_recovers_and_breaks_again() -> void:
	var hero := _hero()
	var combat: PlayerCombat = hero.get_node(^"PlayerCombat")
	combat.set_level(451)
	combat.attributes.set_level(HeroAttributes.Stat.STRENGTH, 100, combat.vitals)
	_prey = hero
	var armor := _armor()
	armor._cooldown = 10.0
	watch_signals(armor.tactics.guard)
	for attempt in 2:
		assert_true(armor.tactics.guard.is_raised())
		var blow := _blow(-armor.global_basis.z, HEAVY)
		blow.origin = armor.global_position + Vector3.UP
		armor.take_world_impact(blow, hero)
		assert_signal_emit_count(armor.tactics.guard, "broke", attempt + 1)
		assert_true(armor.is_stunned())
		await wait_until(func() -> bool: return not HitFreeze.is_held(armor), 1.0)
		_step(armor, ArmorGuard.BROKEN_SECONDS + STEP)
		assert_false(armor.is_stunned())
		armor.vitals.refill()


func test_mounting_cancels_the_pending_blow_and_blocks_a_new_one() -> void:
	var hero := _hero()
	var fighter: UnarmedFighter = hero.get_node(^"UnarmedFighter")
	var mount: MulaSemCabeca = preload("res://features/mobs/mula_sem_cabeca.tscn").instantiate()
	add_child_autofree(mount)
	mount.position = Vector3.FORWARD
	var attack := InputEventAction.new()
	attack.action = &"attack_punch"
	attack.pressed = true
	fighter.request_attack(UnarmedFighter.Attack.PUNCH)
	assert_true(fighter.is_attacking())
	hero.ride(mount)
	assert_true(hero.is_riding())
	assert_false(fighter.is_attacking())
	watch_signals(fighter)
	hero._unhandled_input(attack)
	fighter.advance(1.0)
	assert_false(fighter.is_attacking())
	assert_signal_not_emitted(fighter, "strike_reached")
	hero.dismount()


## A sequência leve de espada longa do herói do item 35, com os seis pontos em Força.
func test_three_full_longsword_hits_at_level_seven_do_not_kill_a_sworn_guard() -> void:
	var hero := _hero()
	var combat: PlayerCombat = hero.get_node(^"PlayerCombat")
	var fighter: UnarmedFighter = hero.get_node(^"UnarmedFighter")
	var sword := WieldedWeapon.of(&"espada_longa")
	fighter._attack = UnarmedFighter.Attack.SLASH
	fighter.weapon_by_attack[fighter._attack] = sword
	combat.set_level(7)
	combat.attributes.set_level(HeroAttributes.Stat.STRENGTH, 16, combat.vitals)
	_prey = hero
	for from_front: bool in [true, false]:
		var armor := _armor()
		armor.tactics.guard.nerve = 0.0
		var way := armor.global_basis.z * (-1.0 if from_front else 1.0)
		for move in [
			FighterMoves.Move.SLASH_DIAGONAL,
			FighterMoves.Move.SLASH_HORIZONTAL,
			FighterMoves.Move.SLASH_RISING
		]:
			var before := armor.vitals.value(HEALTH)
			var feet := armor.global_position - way * (1.0 + sword.reach)
			armor.take_world_impact(fighter.impact_of(move, feet, way), hero)
			assert_lt(armor.vitals.value(HEALTH), before)
		assert_false(armor.vitals.is_dead())
		assert_eq(armor.is_stunned(), from_front, "só pela frente quebra o escudo")
