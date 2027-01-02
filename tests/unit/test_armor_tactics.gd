extends GutTest
## As classes da armadura viva (ArmorTactics): cada uma com a arma dela; o arqueiro e o mago lutam
## de longe e só atiram em quem veem; o mago cura a mais ferida e o golpe corta a cura; parede e
## andar escondem o herói. Como cada uma anda e ataca está em test_armor_hunting.
## Vida, dano e ritmo são os da espécie em todas: a dificuldade é do dono.

const ARMOR: Creature.Species = Creature.Species.LIVING_ARMOR
const MODEL: PackedScene = preload("res://features/mobs/living_armor_model.tscn")
const STEP: float = 1.0 / 60.0
## A cura espera acabar o golpe que ela já começou, e o golpe é sorteado: sem esta folga a conta
## falhava uma vez em cada quinze.
const LAST_BLOW_SECONDS: float = 3.0

var _prey: Node3D


func before_each() -> void:
	_prey = Node3D.new()
	add_child_autofree(_prey)


func test_every_class_carries_its_own_arm() -> void:
	for role in LivingArmorModel.MAIN_BY_ROLE:
		var model: LivingArmorModel = MODEL.instantiate()

		model.role = role
		add_child_autofree(model)
		assert_not_null(
			model.find_child(LivingArmorModel.MAIN_BY_ROLE[role] + "*", true, false), role
		)
		assert_eq(
			model.find_child(LivingArmorModel.WARRIOR_SHIELD + "*", true, false) != null,
			role == ArmorTactics.WARRIOR,
			role
		)


func test_only_the_warrior_stops_a_blow() -> void:
	for role: String in LivingArmorModel.MAIN_BY_ROLE:
		var armor: Creature = _spawn(role, Vector3(3.0, 0.0, 0.0))
		var blow: Impact = Impact.new(
			armor.global_position + Vector3.UP * 0.9, -armor.global_basis.z, 1.0, 40.0
		)

		assert_false(CreatureBlows.is_guarded(armor, blow), role + ": asleep it holds nothing")
		armor.alert()
		blow = Impact.new(blow.origin, blow.direction, 1.0, 40.0)
		assert_eq(CreatureBlows.is_guarded(armor, blow), role == ArmorTactics.WARRIOR, role)


func test_the_relay_dodge_is_a_retreat_without_a_strike_or_a_windup() -> void:
	var assassin := _spawn(ArmorTactics.ASSASSIN, Vector3(0, 0, -2), 0.0, 64)
	await wait_physics_frames(2)
	assassin.alert()
	assassin._artist._begin(ArmorStalk.AWAY)

	for tick in ceili(1.0 / STEP):
		assert_false(assassin.is_winding_up())
		assert_false(assassin._artist.is_striking())
		assassin._physics_process(STEP)
		if not assassin._artist.is_busy():
			break

	assert_false(assassin._artist.is_busy())
	assert_gt(assassin._distance_to_prey(), 3.0)


func test_the_archer_and_the_mage_shoot_from_afar_and_never_at_a_wall() -> void:
	for role: String in [ArmorTactics.ARCHER, ArmorTactics.MAGE]:
		var shooter: Creature = _spawn(role, Vector3(0.0, 0.0, 15.0))
		var wall: StaticBody3D = _wall(Vector3(0.0, 1.5, 7.0))

		await wait_physics_frames(2)
		watch_signals(shooter._voice)
		shooter.pen = Rect2(-1.0, 14.0, 2.0, 2.0)
		shooter.alert()
		_run(shooter, 2.0)
		assert_signal_not_emitted(shooter._voice, "sounded", role + ": nothing at the wall")

		wall.free()
		await wait_physics_frames(2)
		_run(shooter, 0.5)
		assert_signal_emitted(shooter._voice, "sounded", role + ": it sees the hero")
		assert_gt(shooter.global_position.z, 9.0, role + " stays away")
		shooter.free()


func test_the_orb_flies_slowly_and_dies_on_a_wall() -> void:
	var mage: Creature = _spawn(ArmorTactics.MAGE, Vector3(0.0, 0.0, 12.0))
	var orb: ArmorSpells

	mage.rotation.y = PI
	await wait_physics_frames(2)
	orb = ArmorSpells.loose(mage, 20.0)
	assert_lt(ArmorSpells.SPEED, CreatureArrow.SPEED * 0.5, "one sees it come")
	_wall(Vector3(0.0, 1.5, 6.0))
	await wait_physics_frames(45)
	assert_false(is_instance_valid(orb), "the wall stops it")


func test_the_mage_mends_the_most_hurt_and_a_blow_breaks_the_mending() -> void:
	var mage: Creature = _spawn(ArmorTactics.MAGE, Vector3(0.0, 0.0, 12.0))
	var scratched: Creature = _spawn(ArmorTactics.WARRIOR, Vector3(4.0, 0.0, 12.0))
	var hurt: Creature = _spawn(ArmorTactics.WARRIOR, Vector3(-4.0, 0.0, 12.0))
	var most: float = hurt.vitals.maximum(Vitals.Pool.HEALTH)

	mage.group.assign([mage, scratched, hurt])
	scratched.vitals.take_damage(most * 0.2)
	hurt.vitals.take_damage(most * 0.6)
	await wait_physics_frames(2)
	mage.alert()
	# This test isolates healing: no ordinary attack can be in flight at the retry deadline.
	# Do not change the heal's own cooldown, its channel time or the checks below.
	mage._cooldown = ArmorTactics.MEND_EVERY + 2.0 * ArmorTactics.MEND_SECONDS + 1.0
	_run(mage, 0.3)
	assert_true(mage.tactics.is_mending())
	assert_eq(
		mage.find_children("*", "CPUParticles3D", false, false).size(), 1, "motes show the mending"
	)

	mage.vitals.take_damage(5.0)
	_run(mage, ArmorTactics.MEND_SECONDS)
	assert_almost_eq(hurt.vitals.share(Vitals.Pool.HEALTH), 0.4, 0.01, "the blow broke it")

	_run(mage, ArmorTactics.MEND_EVERY + LAST_BLOW_SECONDS + ArmorTactics.MEND_SECONDS)
	assert_almost_eq(hurt.vitals.share(Vitals.Pool.HEALTH), 0.65, 0.01, "mended a quarter")
	assert_almost_eq(scratched.vitals.share(Vitals.Pool.HEALTH), 0.8, 0.01, "not the scratched one")


## Com duas magas no salão das estrelas a cura igualava o golpe do herói: 180 s de luta sem fim.
func test_each_companion_is_mended_once_a_fight() -> void:
	var mage: Creature = _spawn(ArmorTactics.MAGE, Vector3(0.0, 0.0, 12.0))
	var hurt: Creature = _spawn(ArmorTactics.WARRIOR, Vector3(-4.0, 0.0, 12.0))
	var other: Creature = _spawn(ArmorTactics.WARRIOR, Vector3(4.0, 0.0, 12.0))
	var most: float = hurt.vitals.maximum(Vitals.Pool.HEALTH)
	var a_mending: float = ArmorTactics.MEND_EVERY + LAST_BLOW_SECONDS + ArmorTactics.MEND_SECONDS

	mage.group.assign([mage, hurt, other])
	hurt.vitals.take_damage(most * 0.7)
	await wait_physics_frames(2)
	mage.alert()
	_run(mage, a_mending)
	assert_almost_eq(hurt.vitals.share(Vitals.Pool.HEALTH), 0.55, 0.01, "mended a quarter")

	_run(mage, a_mending)
	assert_almost_eq(hurt.vitals.share(Vitals.Pool.HEALTH), 0.55, 0.01, "and never again")

	other.vitals.take_damage(most * 0.5)
	_run(mage, a_mending)
	assert_almost_eq(other.vitals.share(Vitals.Pool.HEALTH), 0.75, 0.01, "but the other one is")


func test_the_mage_finishes_her_orb_then_mends_on_time_seed_11() -> void:
	await _orb_then_mend(11)


func test_the_mage_finishes_her_orb_then_mends_on_time_seed_29() -> void:
	await _orb_then_mend(29)


func _orb_then_mend(trial_seed: int) -> void:
	var mage := _spawn(ArmorTactics.MAGE, Vector3(0, 0, 12), 0, trial_seed)
	var scratched := _spawn(ArmorTactics.WARRIOR, Vector3(4, 0, 12), 0, trial_seed + 100)
	var hurt := _spawn(ArmorTactics.WARRIOR, Vector3(-4, 0, 12), 0, trial_seed + 200)
	var health := Vitals.Pool.HEALTH
	var maximum := hurt.vitals.maximum(health)

	mage.group.assign([mage, scratched, hurt])
	scratched.vitals.take_damage(maximum * 0.2)
	hurt.vitals.take_damage(maximum * 0.6)
	await wait_physics_frames(2)
	mage.alert()
	_run(mage, 0.3)
	assert_true(mage.tactics.is_mending())
	mage.vitals.take_damage(5.0)
	mage._physics_process(STEP)
	assert_false(mage.tactics.is_mending(), "a hit interrupts this first channel")

	# Cross the retry deadline with a real orb, independently of move selection.
	mage._cooldown = ArmorTactics.MEND_EVERY
	var waited_for_orb := false
	var orb_done := -1
	var began := -1
	var ready_tick := ceili(ArmorTactics.MEND_EVERY / STEP)
	for tick in range(1, ready_tick + ceili(3.0 / STEP)):
		if tick == ready_tick - 12:
			assert_false(mage._artist.is_busy())
			mage._artist._begin(&"orb_fan")
		var orb_before := mage._artist.current() == &"orb_fan"
		var pending := (
			orb_before and mage._artist._clock + STEP * mage._artist._pace < mage._artist._end()
		)
		mage._physics_process(STEP)
		if tick < ready_tick:
			assert_false(mage.tactics.is_mending(), "no early restart during cooldown")
		elif orb_before:
			waited_for_orb = true
			assert_false(mage.tactics.is_mending(), "a cast in progress owns this tick")
			if pending:
				assert_eq(mage._artist.current(), &"orb_fan", "the heal did not cancel the orb")
			if not mage._artist.is_busy():
				orb_done = tick
		if mage.tactics.is_mending():
			began = tick
			break

	assert_true(waited_for_orb, "exercise the contention, not merely a free caster")
	assert_gt(orb_done, ready_tick, "orb occupied the mage past the heal deadline")
	assert_eq(began, orb_done + 1, "heal starts on the first available tick")
	assert_almost_eq(hurt.vitals.share(health), 0.4, 0.01)
	# At 60 Hz 1.6s is 96 steps. No early heal; grant at most one floating-point tick.
	_run(mage, ArmorTactics.MEND_SECONDS - STEP)
	assert_almost_eq(hurt.vitals.share(health), 0.4, 0.01)
	_run(mage, 2.0 * STEP)
	assert_almost_eq(hurt.vitals.share(health), 0.65, 0.01, "same channel duration and heal")
	assert_almost_eq(scratched.vitals.share(health), 0.8, 0.01)


func test_a_wall_or_another_floor_hides_the_hero() -> void:
	var near: Creature = _spawn(ArmorTactics.WARRIOR, Vector3(0.0, 0.0, 5.0))
	var above: Creature = _spawn(ArmorTactics.WARRIOR, Vector3(5.0, 3.2, 0.0), 3.2)
	var wall: StaticBody3D = _wall(Vector3(0.0, 1.5, 2.5))

	near.rotation.y = PI
	above.rotation.y = -PI * 0.5
	await wait_physics_frames(2)
	_run(near, 0.2)
	_run(above, 0.2)
	assert_eq(near.mood(), Creature.Mood.WANDER, "behind the wall")
	assert_eq(above.mood(), Creature.Mood.WANDER, "on the floor above")

	wall.free()
	await wait_physics_frames(2)
	_run(near, 0.1)
	assert_ne(near.mood(), Creature.Mood.WANDER, "now it sees")


## Revisão de 22/12: só largava a caça a 45 m do posto, e o herói seguia "em combate" salas depois.
func test_out_of_sight_the_hunt_ends_and_the_armor_goes_back_to_its_post() -> void:
	var hunter: Creature = _spawn(ArmorTactics.WARRIOR, Vector3(0.0, 0.0, 8.0))

	await wait_physics_frames(2)
	hunter.alert()
	_run(hunter, 1.0)
	assert_eq(hunter.mood(), Creature.Mood.HUNT, "it sees the hero")

	_prey.global_position = Vector3(0.0, 0.0, -20.0)
	_wall(Vector3(0.0, 1.5, -10.0))
	await wait_physics_frames(2)
	_run(hunter, 1.0)
	assert_eq(hunter.mood(), Creature.Mood.HUNT, "a pillar in the way is not enough")
	_run(hunter, ArmorTactics.LOSE_SECONDS)
	assert_ne(hunter.mood(), Creature.Mood.HUNT)
	_run(hunter, 8.0)
	assert_eq(hunter.mood(), Creature.Mood.WANDER, "a statue again")
	assert_almost_eq(hunter.global_position, hunter.home, Vector3.ONE * 0.05)


func test_a_hero_on_another_floor_is_soon_let_go_but_only_by_armors() -> void:
	var hunter: Creature = _spawn(ArmorTactics.WARRIOR, Vector3(0.0, 0.0, 4.0))
	var wolf: Creature = Creature.new()

	wolf.species = Creature.Species.WOLF
	wolf.prey = _prey
	wolf.ground = func(_x: float, _z: float) -> float: return 0.0
	wolf.position = Vector3(3.0, 0.0, 4.0)
	wolf.group = [wolf]
	add_child_autofree(wolf)
	wolf.set_physics_process(false)
	await wait_physics_frames(2)
	hunter.alert()
	wolf.alert()
	_prey.global_position.y = 3.2
	_run(hunter, ArmorTactics.STOREY_SECONDS + 0.1)
	_run(wolf, ArmorTactics.STOREY_SECONDS + 0.1)
	assert_ne(hunter.mood(), Creature.Mood.HUNT)
	assert_eq(wolf.mood(), Creature.Mood.HUNT, "the other beasts hunt as before")


## O bando é da sala inteira, mas o golpe só acorda quem está perto.
func test_a_blow_wakes_the_near_ones_of_the_room() -> void:
	var struck: Creature = _spawn(ArmorTactics.WARRIOR, Vector3(0.0, 0.0, 30.0))
	var near: Creature = _spawn(ArmorTactics.WARRIOR, Vector3(8.0, 0.0, 30.0))
	var far: Creature = _spawn(ArmorTactics.WARRIOR, Vector3(30.0, 0.0, 30.0))

	# As três olham para o herói: sem o ver, nenhuma acorda (test_dungeon_armor_ai).
	for armor: Creature in [struck, near, far]:
		armor.rotation.y = PI

	struck.group.assign([struck, near, far])
	struck._alert_group()
	assert_eq(near.mood(), Creature.Mood.HUNT)
	assert_eq(far.mood(), Creature.Mood.WANDER)


func _spawn(
	role: String, spot: Vector3, floor_height: float = 0.0, trial_seed: int = -1
) -> Creature:
	var creature: Creature = Creature.new()

	creature.species = ARMOR
	creature.tactics = ArmorTactics.of_role(role)
	creature.is_archer = role == ArmorTactics.ARCHER
	creature.prey = _prey
	creature.ground = func(_x: float, _z: float) -> float: return floor_height
	creature.position = spot
	creature.group = [creature]
	if trial_seed >= 0:
		creature._random.seed = trial_seed
	add_child_autofree(creature)
	creature.set_physics_process(false)

	return creature


func _run(creature: Creature, seconds: float) -> void:
	for step in ceili(seconds / STEP):
		creature._physics_process(STEP)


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
