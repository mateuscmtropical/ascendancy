extends GutTest
## IA das armaduras da masmorra (itens 7, 8, 13, 14, 15 e 24):
## - itens 7, 34, 36 e 37: só acorda quando o herói passa na linha de visão à frente dela ou chega
##   perto, de qualquer lado;
## - item 8: sem cristal vermelho na cabeça enquanto dorme (igual à estátua), acende ao acordar;
## - item 13: armadura cavaleiro só atordoa com Força acima do corte (> 7 pontos sobre a base);
## - item 14: mago foge correndo de quem chega perto e pede &"parting_orb" para atrasá-lo, até ter
##   corrido o que corria: aí anda de lado, de olhos nele e sem conjurar, e é a vez do herói;
## - item 15: assassina some no véu ao rodear o herói e rasga o véu antes do bote;
## - item 24: Aldric só pode ser atordoado com Força >= 25, em qualquer fase.

const ARMOR: Creature.Species = Creature.Species.LIVING_ARMOR
const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const STEP: float = 1.0 / 60.0
## A visão (m) de quem guarda um salão: mais longe que a presença que ela sente.
const FAR_SIGHT: float = 14.0

var _prey: Node3D


func before_each() -> void:
	_prey = Node3D.new()
	add_child_autofree(_prey)


func test_armor_only_wakes_for_a_hero_it_sees_ahead_or_feels_near() -> void:
	var guard: Creature = _spawn(ArmorTactics.WARRIOR, Vector3(0.0, 0.0, 5.0), 0.0)
	var wall: StaticBody3D

	guard.tactics.far_sight = FAR_SIGHT
	await wait_physics_frames(2)

	# Herói longe atrás da armadura (ela olha para +Z; herói está em -Z).
	_prey.global_position = Vector3(0.0, 0.0, 5.0 - ArmorTactics.PRESENCE - 1.0)
	_run(guard, 0.4)
	assert_eq(guard.mood(), Creature.Mood.WANDER, "far behind its back: stays asleep")

	# Herói longe e muito de lado (90 graus do olhar).
	_prey.global_position = Vector3(ArmorTactics.PRESENCE + 1.0, 0.0, 5.0)
	_run(guard, 0.4)
	assert_eq(guard.mood(), Creature.Mood.WANDER, "far off to the side: stays asleep")

	# Herói na frente, mas com parede no meio.
	_prey.global_position = Vector3(0.0, 0.0, 10.0)
	wall = _wall(Vector3(0.0, 1.5, 7.5))
	await wait_physics_frames(2)
	_run(guard, 0.4)
	assert_eq(guard.mood(), Creature.Mood.WANDER, "behind a wall: stays asleep")

	# Sem parede, cruzando a linha de visão à frente.
	wall.free()
	_prey.global_position = Vector3(0.0, 0.0, 5.0 + ArmorTactics.PRESENCE + 1.0)
	await wait_physics_frames(2)
	_run(guard, 0.2)
	assert_ne(guard.mood(), Creature.Mood.WANDER, "in front and clear: wakes up")


## Quem vai por trás dela não dá mais o primeiro golpe (itens 34, 36 e 37 do dono).
func test_a_hero_who_comes_near_wakes_it_from_any_side() -> void:
	for side in 8:
		var guard: Creature = _spawn(ArmorTactics.WARRIOR, Vector3.ZERO, TAU * side / 8.0)

		_prey.global_position = Vector3(0.0, 0.0, ArmorTactics.PRESENCE - 0.5)
		await wait_physics_frames(1)
		_run(guard, 0.4)
		assert_ne(guard.mood(), Creature.Mood.WANDER, "turned %d degrees" % (45 * side))
		assert_gt(guard.global_basis.z.z, 0.9, "and it turns to him")
		guard.free()


## A coluna ou o túmulo entre os dois esconde o herói, não os passos dele; já a parede do salão sim.
func test_furniture_of_its_hall_does_not_hide_his_steps_but_the_walls_do() -> void:
	var guard: Creature = _spawn(ArmorTactics.WARRIOR, Vector3(0.0, 0.0, 5.0), 0.0)

	_wall(Vector3(0.0, 1.5, 2.5))
	_prey.global_position = Vector3.ZERO
	guard.pen = Rect2(-10.0, 3.0, 20.0, 20.0)
	await wait_physics_frames(2)
	_run(guard, 0.4)
	assert_eq(guard.mood(), Creature.Mood.WANDER, "he walks outside of its hall")

	guard.pen = Rect2(-10.0, -10.0, 20.0, 30.0)
	_run(guard, 0.4)
	assert_ne(guard.mood(), Creature.Mood.WANDER, "he walks behind something in its hall")


func test_blast_behind_its_back_does_not_wake_sleeping_armor() -> void:
	var guard: Creature = _spawn(ArmorTactics.WARRIOR, Vector3(0.0, 0.0, 5.0), 0.0)
	var blast: Fireball = autofree(Fireball.new())
	var impact: Impact

	await wait_physics_frames(2)
	_prey.global_position = Vector3(0.0, 0.0, 5.0 - ArmorTactics.PRESENCE - 1.0)
	impact = Impact.new(Vector3(0.0, 0.5, 1.0), Vector3.BACK, 1.0, 40.0)
	CreatureRoam.scare(guard, impact, blast)
	assert_eq(guard.mood(), Creature.Mood.WANDER, "missed blast behind its back does not wake it")


## O golpe numa armadura avisa o grupo, e a vizinha de costas acordava sem o herói passar diante
## dela (revisão de 01/01).
func test_a_blow_on_its_neighbour_wakes_only_the_armor_that_sees_the_hero() -> void:
	var hero: PlayerController = PLAYER_SCENE.instantiate()
	var band: Array[Creature] = _trio()

	add_child_autoqfree(hero)
	hero.set_physics_process(false)
	await wait_physics_frames(2)
	_strike_times(band[0], hero, 1)
	_assert_only_the_one_turned_away_sleeps(band)


## Nem o susto de quem já viu o herói: cada uma acorda com os próprios olhos.
func test_the_alarm_of_who_saw_the_hero_wakes_only_the_armor_that_sees_him_too() -> void:
	var band: Array[Creature] = _trio()

	await wait_physics_frames(2)
	_run(band[0], Creature.NOTICE_SECONDS + 0.2)
	_assert_only_the_one_turned_away_sleeps(band)

	# Ela acorda quando é diante dela que ele passa.
	_prey.global_position = Vector3(4.0, 0.0, 14.0)
	_run(band[2], 0.2)
	assert_ne(band[2].mood(), Creature.Mood.WANDER)


func test_living_armor_without_tactics_also_needs_line_of_sight_to_wake() -> void:
	var guard: Creature = _spawn("", Vector3(0.0, 0.0, 5.0), 0.0)

	guard.tactics = null
	_wall(Vector3(0.0, 1.5, 3.0))
	await wait_physics_frames(2)
	_prey.global_position = Vector3(0.0, 0.0, 1.0)
	_run(guard, 0.4)
	assert_eq(guard.mood(), Creature.Mood.WANDER, "behind a wall without tactics: stays asleep")

	_prey.global_position = Vector3(0.0, 0.0, 9.0)
	_run(guard, 0.2)
	assert_ne(guard.mood(), Creature.Mood.WANDER, "ahead of it without tactics: wakes up")


func test_sleeping_armor_hides_karma_crystal_until_awakened() -> void:
	var guard: Creature = _spawn(ArmorTactics.WARRIOR, Vector3(0.0, 0.0, 20.0), 0.0)
	var crystal: KarmaCrystal

	await wait_process_frames(2)
	crystal = KarmaCrystal.of(guard)
	assert_not_null(crystal)
	assert_false(crystal.visible, "asleep: no red crystal above the head")
	assert_false(guard._body.is_in_group(TargetLock.GROUP), "asleep: not lockable")

	# Passa na linha de visão à frente -> acorda e mostra o cristal vermelho.
	_prey.global_position = Vector3(0.0, 0.0, 24.0)
	_run(guard, 0.2)
	await wait_process_frames(2)
	assert_true(crystal.visible, "awake: red crystal appears")
	assert_eq(crystal.color(), KarmaCrystal.KILLER_COLOR)

	# Volta ao posto como estátua -> esconde o cristal de novo.
	_prey.global_position = Vector3(500.0, 0.0, 0.0)
	guard._mood = Creature.Mood.GO_HOME
	_run(guard, 4.0)
	await wait_process_frames(2)
	assert_eq(guard.mood(), Creature.Mood.WANDER)
	assert_false(crystal.visible, "back at post: crystal hidden again")

	# Acorda e morre -> cristal continua escondido.
	guard.alert()
	await wait_process_frames(2)
	assert_true(crystal.visible, "re-awakened")
	guard.vitals.take_damage(99999.0)
	await wait_process_frames(2)
	assert_false(crystal.visible, "dead: crystal hidden")


func test_knight_armor_only_staggers_above_strength_threshold() -> void:
	var hero: PlayerController = PLAYER_SCENE.instantiate()
	var combat: PlayerCombat
	var knight: Creature
	var assassin: Creature

	add_child_autofree(hero)
	hero.set_physics_process(false)
	combat = hero.get_node(^"PlayerCombat") as PlayerCombat
	knight = _spawn(ArmorTactics.WARRIOR, Vector3(3.0, 0.0, 0.0), 0.0)
	assassin = _spawn(ArmorTactics.ASSASSIN, Vector3(-3.0, 0.0, 0.0), 0.0)
	knight.prey = hero
	assassin.prey = hero
	await wait_physics_frames(2)

	# Força base (10): não atordoa a armadura cavaleiro, mas atordoa o assassino.
	_strike_times(knight, hero, CreatureBlows.HITS_TO_BREAK[ARMOR])
	assert_false(knight.is_stunned(), "base strength cannot stagger the knight armor")
	knight._stagger(false, Creature.BREAK_STUN_SECONDS, hero)
	assert_false(knight.is_stunned(), "base strength cannot stagger via parry either")
	_strike_times(assassin, hero, CreatureBlows.HITS_TO_BREAK[ARMOR])
	assert_true(assassin.is_stunned(), "non-knight armor still staggers at base strength")

	# Exatamente no corte (KNIGHT_STUN_STRENGTH = 17, 7 pontos acima da base): ainda não atordoa.
	combat.attributes.set_level(
		HeroAttributes.Stat.STRENGTH, CreatureBlows.KNIGHT_STUN_STRENGTH, combat.vitals
	)
	_strike_times(knight, hero, CreatureBlows.HITS_TO_BREAK[ARMOR])
	assert_false(knight.is_stunned(), "at threshold (not strictly above): still resists stagger")

	# Acima do corte (18, > 7 pontos acima da base): agora atordoa.
	combat.attributes.set_level(
		HeroAttributes.Stat.STRENGTH, CreatureBlows.KNIGHT_STUN_STRENGTH + 1, combat.vitals
	)
	_strike_times(knight, hero, CreatureBlows.HITS_TO_BREAK[ARMOR])
	assert_true(knight.is_stunned(), "above strength threshold: knight armor staggers")


func test_mage_flees_at_run_speed_and_casts_delaying_orb_when_hero_nears() -> void:
	var mage: Creature = _spawn(ArmorTactics.MAGE, Vector3(0.0, 0.0, 5.0), PI)
	var before: float = mage.global_position.distance_to(_prey.global_position)
	var orbs_seen: int = 0

	await wait_physics_frames(2)
	mage.alert()

	for step in ceili(1.5 / STEP):
		mage._physics_process(STEP)
		orbs_seen = maxi(orbs_seen, _orbs().size())

	assert_gt(
		mage.global_position.distance_to(_prey.global_position),
		before + 3.0,
		"mage runs away from a close hero"
	)
	assert_gt(orbs_seen, 0, "mage casts delaying orb while fleeing")


func test_mage_requests_parting_orb_when_hero_is_near() -> void:
	var mage: Creature = _spawn(ArmorTactics.MAGE, Vector3(0.0, 0.0, 5.0), PI)
	var far_mage: Creature = _spawn(ArmorTactics.MAGE, Vector3(0.0, 0.0, 14.0), PI)
	# A palma ou o cajado, conforme o lado para que ela vira.
	var partings: Array[StringName] = [ArmorTactics.PARTING_ORB, ArmorTactics.PARTING_STAFF]

	await wait_physics_frames(2)
	mage.alert()
	far_mage.alert()
	_run(mage, 0.1)
	_run(far_mage, 0.1)

	assert_true(
		mage._artist.current() in partings, "near hero: mage explicitly requests parting_orb"
	)
	assert_false(
		far_mage._artist.current() in partings, "far hero: mage uses normal ranged casting"
	)


## Preso e atrasado a cada orbe, o herói dava voltas no salão por mais de um minuto atrás dela. Ela
## para de correr e o encara, andando: nunca cansada (item 44).
func test_a_mage_who_has_run_long_enough_walks_facing_him_without_casting() -> void:
	var mage: Creature = _spawn(ArmorTactics.MAGE, Vector3(0.0, 0.0, 5.0), PI)
	var spot: Vector3
	var walked: float = 0.0

	await wait_physics_frames(2)
	mage.alert()
	assert_between(_chase_until_she_turns(mage), 3.5, 8.0, "she cannot run for ever")
	_run(mage, 0.4)
	assert_true(mage.tactics.is_studying(mage))

	for step in ceili(1.5 / STEP):
		spot = mage.global_position
		mage._physics_process(STEP)
		walked += mage.global_position.distance_to(spot)
		assert_false(mage._artist.is_busy(), "no orb then")

	spot = (_prey.global_position - mage.global_position).normalized()
	assert_gt(mage.global_basis.z.dot(spot), 0.8, "her eyes on him")
	assert_gt(walked, 1.0, "walking")
	assert_lt(mage.global_position.distance_to(_prey.global_position), 5.0, "not away from him")

	while mage.tactics._skirmish.is_facing_him():
		_run(mage, STEP)

	assert_gt(_chase_until_she_turns(mage), 3.5, "and then she runs again")


func test_a_blow_does_not_let_the_mage_run_again() -> void:
	var mage: Creature = _spawn(ArmorTactics.MAGE, Vector3(0.0, 0.0, 5.0), PI)

	await wait_physics_frames(2)
	mage.alert()
	_chase_until_she_turns(mage)
	_run(mage, 0.5)
	mage._stagger(false, Creature.BREAK_STUN_SECONDS)
	assert_false(mage.tactics.is_studying(mage), "on her heels, not watching him")
	_run(mage, mage._stun + 0.2)
	assert_true(mage.tactics.is_studying(mage), "she still has to face him")


## Segundos até ela parar de correr e o encarar, com o herói sempre a quatro metros; 20 se não para.
func _chase_until_she_turns(mage: Creature) -> float:
	var seconds: float = 0.0

	while seconds < 20.0 and not mage.tactics._skirmish.is_facing_him():
		var back: Vector3 = mage._flat(_prey.global_position - mage.global_position)

		_prey.global_position = mage.global_position + back.normalized() * 4.0
		mage._physics_process(STEP)
		seconds += STEP

	return seconds


func test_assassin_vanishes_while_circling_and_tears_veil_before_pouncing() -> void:
	var assassin: Creature = _spawn(ArmorTactics.ASSASSIN, Vector3(3.5, 0.0, 0.0), 0.0)
	var veil: ShadowVeil
	var saw_cover: bool = false
	var tore_at: float = -1.0
	var pounced_at: float = -1.0
	var elapsed: float = 0.0

	await wait_physics_frames(2)
	assassin.alert()
	veil = ShadowVeil.of(assassin)

	while elapsed < 4.0 and pounced_at < 0.0:
		assassin._physics_process(STEP)
		elapsed += STEP

		if veil.is_covering():
			saw_cover = true

		if saw_cover and not veil.is_covering() and tore_at < 0.0:
			tore_at = elapsed
			assert_false(assassin._artist.is_busy(), "tears veil before opening the pounce blow")

		if assassin._artist.is_busy():
			pounced_at = elapsed

	assert_true(saw_cover, "vanishes into ShadowVeil while circling")
	assert_gt(tore_at, 0.0, "tears veil before attacking")
	assert_gt(pounced_at, tore_at, "attacks after tearing the veil")
	assert_gte(
		pounced_at - tore_at,
		ArmorStalk.REVEAL_SECONDS - STEP,
		"gives the hero a beat to react after the veil tears"
	)
	assert_false(veil.is_covering(), "visible during the pounce")


func test_aldric_only_staggers_at_strength_25_or_above_in_any_phase() -> void:
	var hero: PlayerController = PLAYER_SCENE.instantiate()
	var combat: PlayerCombat
	var aldric: Boss = Boss.new(&"boss_2")

	add_child_autofree(hero)
	hero.set_physics_process(false)
	combat = hero.get_node(^"PlayerCombat") as PlayerCombat
	aldric.prey = hero
	aldric.ground = func(_x: float, _z: float) -> float: return 0.0
	add_child_autofree(aldric)
	aldric.set_physics_process(false)
	await wait_physics_frames(2)

	# Força 24: não atordoa Aldric em nenhuma fase (nem golpe nem defesa na hora).
	combat.attributes.set_level(HeroAttributes.Stat.STRENGTH, 24, combat.vitals)

	for phase_num: int in [1, 2, 3]:
		aldric.phase = phase_num
		aldric._enter(Boss.State.CHASE)
		aldric._poise = 1.0
		aldric._health_before = aldric.vitals.value(Vitals.Pool.HEALTH) + 50.0
		aldric._stagger(false, 0.0, hero)
		assert_ne(
			aldric.state(),
			Boss.State.BROKEN,
			"strength 24 must not stagger Aldric in phase %d" % phase_num
		)
		aldric.lose_poise(2.0)
		assert_ne(
			aldric.state(),
			Boss.State.BROKEN,
			"strength 24 parry must not stagger Aldric in phase %d" % phase_num
		)

	# Força 25: atordoa Aldric em qualquer fase.
	combat.attributes.set_level(HeroAttributes.Stat.STRENGTH, 25, combat.vitals)

	for phase_num: int in [1, 2, 3]:
		aldric.phase = phase_num
		aldric._enter(Boss.State.CHASE)
		aldric._poise = 1.0
		aldric._health_before = aldric.vitals.value(Vitals.Pool.HEALTH) + 50.0
		aldric._stagger(false, 0.0, hero)
		assert_eq(
			aldric.state(), Boss.State.BROKEN, "strength 25 staggers Aldric in phase %d" % phase_num
		)


func _spawn(role: String, spot: Vector3, yaw: float) -> Creature:
	var creature: Creature = Creature.new()

	creature.species = ARMOR

	if not role.is_empty():
		creature.tactics = ArmorTactics.of_role(role)

	creature.is_archer = role == ArmorTactics.ARCHER
	creature.prey = _prey
	creature.ground = func(_x: float, _z: float) -> float: return 0.0
	creature.position = spot
	creature.rotation.y = yaw
	creature.group = [creature]
	add_child_autofree(creature)
	creature.set_physics_process(false)

	return creature


## Três do mesmo grupo, perto umas das outras, com o herói na origem: as duas primeiras olham para
## ele, a última está de costas e longe demais para ouvi-lo.
func _trio() -> Array[Creature]:
	var band: Array[Creature] = [
		_spawn(ArmorTactics.WARRIOR, Vector3(0.0, 0.0, 2.5), PI),
		_spawn(ArmorTactics.WARRIOR, Vector3(-4.0, 0.0, 3.0), atan2(4.0, -3.0)),
		_spawn(ArmorTactics.WARRIOR, Vector3(4.0, 0.0, ArmorTactics.PRESENCE), 0.0),
	]

	for guard in band:
		guard.group = band

	return band


func _assert_only_the_one_turned_away_sleeps(band: Array[Creature]) -> void:
	assert_eq(band[0].mood(), Creature.Mood.HUNT)
	assert_eq(band[1].mood(), Creature.Mood.HUNT, "it was looking at him")
	assert_eq(band[2].mood(), Creature.Mood.WANDER, "its back is turned: still a statue")


func _run(creature: Creature, seconds: float) -> void:
	for step in ceili(seconds / STEP):
		creature._physics_process(STEP)


func _strike_times(target: Creature, hero: PlayerController, count: int) -> void:
	target.vitals.refill()

	for hit in count:
		var blow: Impact = Impact.new(
			target.global_position + Vector3.UP * 0.9, target.global_basis.z, 1.0, 20.0
		)

		target.take_world_impact(blow, hero)

		if hit + 1 < count:
			_run(target, 0.2)


func _wall(spot: Vector3) -> StaticBody3D:
	var wall: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()

	box.size = Vector3(12.0, 3.0, 0.5)
	shape.shape = box
	wall.add_child(shape)
	wall.position = spot
	add_child_autofree(wall)

	return wall


func _orbs() -> Array:
	return get_children().filter(func(node: Node) -> bool: return node is ArmorSpells)
