extends GutTest
## O que se vê dos golpes da armadura viva (ArmorStrikes): nada dormindo, a arma acende antes do
## acerto e apaga depois, o fio risca com a lua dela, o virote vai aceso e o herói atingido mostra a
## explosão na cor da classe. O dano é o de sempre.

const PLAYER: PackedScene = preload("res://features/player/player.tscn")
const STEP: float = 1.0 / 60.0
const MELEE: Dictionary[String, StringName] = {
	ArmorTactics.WARRIOR: &"windup_cut",
	ArmorTactics.ASSASSIN: &"slice",
	ArmorTactics.MAGE: &"staff_sweep",
}
## Classe, golpe e com o que é cada acerto (ArmorIron.all_of: a direita, a esquerda e o pé).
const WITH: Array = [
	[ArmorTactics.WARRIOR, &"rim_punch", [1]],
	[ArmorTactics.WARRIOR, &"iron_rush", [1, 0]],
	[ArmorTactics.WARRIOR, &"windup_cut", [0]],
	[ArmorTactics.ASSASSIN, &"twin_stab", [0, 1]],
	[ArmorTactics.ASSASSIN, &"heel_wheel", [0, 2]],
	[ArmorTactics.ARCHER, &"stock_kick", [2]],
	[ArmorTactics.MAGE, &"staff_vault", [0, 2, 2]],
]
const SHOTS: Dictionary[String, StringName] = {
	ArmorTactics.ARCHER: &"bolt",
	ArmorTactics.MAGE: &"orb",
}
## Classe, golpe e o que risca o ar em cada acerto.
const DRAWN: Array = [
	[ArmorTactics.WARRIOR, &"rim_punch", [BlowRibbons.NONE]],
	[ArmorTactics.WARRIOR, &"iron_rush", [BlowRibbons.NONE, BlowRibbons.WEAPON]],
	[ArmorTactics.WARRIOR, &"measured_cuts", [BlowRibbons.WEAPON, BlowRibbons.WEAPON]],
	[ArmorTactics.ASSASSIN, &"twin_stab", [BlowRibbons.WEAPON, BlowRibbons.WEAPON]],
	[ArmorTactics.ASSASSIN, &"heel_wheel", [BlowRibbons.WEAPON, BlowRibbons.FEET]],
	[ArmorTactics.ARCHER, &"stock_kick", [BlowRibbons.FEET]],
	[ArmorTactics.MAGE, &"staff_vault", [BlowRibbons.WEAPON, BlowRibbons.FEET, BlowRibbons.FEET]],
]
## Quanto (s) o clipe pode estar fora do segundo do acerto.
const ON_TIME: float = 0.004

var _world: Node3D
var _hero: PlayerController
var _combat: PlayerCombat


func before_each() -> void:
	_world = Node3D.new()
	add_child_autofree(_world)
	_hero = PLAYER.instantiate()
	_world.add_child(_hero)
	_hero.set_physics_process(false)
	_combat = _hero.get_node("PlayerCombat")
	await wait_physics_frames(2)


func test_each_class_has_its_own_colour() -> void:
	var seen: Array = ArmorStrikes.TINTS.values()

	assert_eq(ArmorStrikes.TINTS.keys(), LivingArmorModel.BODY_BY_ROLE.keys())

	for index in seen.size():
		assert_eq(seen.find(seen[index]), index)


func test_a_sleeping_armor_carries_no_effect() -> void:
	assert_null(_model(_spawn(ArmorTactics.WARRIOR, 2.0, false)).strikes)


func test_the_weapon_lights_up_before_the_blow_and_goes_out_after() -> void:
	for role in MELEE:
		var creature: Creature = _spawn(role, 1.6)
		var strikes: ArmorStrikes = _model(creature).strikes

		strikes._process(STEP)
		assert_false(strikes._star.visible, role)
		assert_true(strikes._irons[0].has_edge, role)
		assert_gt(strikes._irons[0].parts.size(), 0, role)
		creature._artist._begin(MELEE[role])
		_advance(creature, creature._artist._strikes()[0].x / creature._artist._pace - 0.08)
		assert_gt(strikes.heat, 0.6, role + ": acende antes")
		assert_true(strikes._gather.emitting, role)
		assert_true(strikes._light.visible, role)
		assert_not_null(strikes._irons[0].parts[0].material_overlay, role)
		creature._artist.drop()

		for step in 60:
			strikes._process(STEP)

		assert_false(strikes._light.visible, role + ": apaga depois")
		assert_null(strikes._irons[0].parts[0].material_overlay, role)
		assert_false(strikes._flames.emitting, role)
		creature.free()


## Na pancada de escudo quem acendia era a espada parada, e na adaga da esquerda, a da direita.
func test_what_strikes_is_what_lights_up() -> void:
	for case: Array in WITH:
		var creature: Creature = _spawn(case[0], 1.6)
		var strikes: ArmorStrikes = _model(creature).strikes
		var struck: Array = []

		creature._artist._begin(case[1])

		while struck.size() < (case[2] as Array).size():
			var before: int = creature._artist._done

			_advance(creature, creature._artist.seconds_to_strike() - 0.04)
			struck.append(strikes._irons.find(strikes._next))
			assert_true(
				strikes._star.global_position.is_equal_approx(strikes._next.ends()[1]), case[1]
			)
			assert_gt(strikes.heat, 0.5, case[1])

			while creature._artist._done == before:
				_advance(creature, STEP)

		assert_eq(struck, case[2], case[1])
		creature.free()


func test_the_blade_draws_a_moon_of_its_own_and_not_the_plain_ribbon() -> void:
	for role in MELEE:
		var creature: Creature = _spawn(role, 1.6)
		var trails: Array

		creature._artist._begin(MELEE[role])
		_advance(creature, creature._artist._strikes()[0].x / creature._artist._pace - 0.05)
		trails = creature._body.get_children().filter(
			func(node: Node) -> bool: return node is BladeTrail
		)
		assert_eq(trails.size(), 2 if role == ArmorTactics.ASSASSIN else 1, role)

		for trail: BladeTrail in trails:
			assert_true(trail is SoulEdge, role)
			assert_true(trail.is_cutting_now(), role)

		creature.free()


## Um golpe com o nome de um golpe de garra (o do lobo) riscava com as garras que ela não tem.
func test_every_blow_with_the_weapon_draws_its_moon() -> void:
	for role: String in LivingArmorModel.BODY_BY_ROLE:
		var creature: Creature = _spawn(role, 1.6)

		for move: StringName in creature._artist._moves:
			var blow: Dictionary = creature._artist._moves[move]
			var trails: Array

			if blow["strikes"].is_empty() or blow.has("shoots") or move == &"rim_punch":
				continue

			trails = creature._artist._ribbons._trails(
				BlowRibbons.EDGE_BY_MOVE.get(move, &"weapon")
			)
			assert_gt(trails.size(), 0, "%s: %s" % [role, move])

		creature.free()


## Com o calcanhar batendo, quem riscava eram as adagas; com o escudo, a espada que vinha atrás.
func test_what_strikes_is_what_draws_in_the_air() -> void:
	for case: Array in DRAWN:
		var creature: Creature = _spawn(case[0], 1.6)
		var artist: CreatureArtist = creature._artist
		var drawn: Array = []

		artist._begin(case[1])

		while artist.is_striking():
			var before: int = artist._done

			artist.act(STEP)

			if artist._done > before:
				drawn.append(artist._ribbons._running)

		assert_eq(drawn, case[2], case[1])
		creature.free()


## A pausa do acerto (HitFreeze) solta o corpo um quadro depois do relógio do golpe. Com os quatro
## acertos num clipe só, o clarão do terceiro abria com a lâmina ainda atrás dela.
func test_every_hit_of_a_phrase_finds_the_blade_where_it_strikes() -> void:
	var creature: Creature = _spawn(ArmorTactics.WARRIOR, 1.6)
	var artist: CreatureArtist = creature._artist
	var player: AnimationPlayer = creature.pose_player()
	var strikes: Array = artist._moves[&"oath_chain"]["strikes"]

	artist._begin(&"oath_chain")

	while artist.is_striking():
		var before: int = artist._done

		artist.act(STEP)

		if artist._done == before:
			assert_almost_eq(player.current_animation_position, artist._clock, STEP * 1.2)
			player.advance(STEP)

			continue

		assert_almost_eq(
			player.current_animation_position, strikes[before].x, ON_TIME, "blow %d" % artist._done
		)
		# O quadro do acerto e os da pausa não andam; ela acaba no fim de um quadro desenhado.
		HitFreeze.hold(creature, player, 60)
		HitFreeze._release(weakref(creature), weakref(player))


func test_a_blow_that_lands_opens_on_the_hero_and_hurts_the_same() -> void:
	for role in MELEE:
		var creature: Creature = _spawn(role, 1.5)
		var before: float = _combat.vitals.value(Vitals.Pool.HEALTH)
		var strike: Vector4 = creature._artist._moves[MELEE[role]]["strikes"][0]
		var bare: float
		var full: float

		BossStrike.land(
			creature,
			_hero,
			Vector4(
				0.0,
				CreatureStats.ENERGY_BY_SPECIES[creature.species] * strike.y,
				strike.z,
				strike.w
			),
			false
		)
		bare = before - _combat.vitals.value(Vitals.Pool.HEALTH)
		assert_eq(_blooms().size(), 0, role)
		before = _combat.vitals.value(Vitals.Pool.HEALTH)
		ArtStrike.land(creature, creature._artist._moves[MELEE[role]], strike, 1)
		full = before - _combat.vitals.value(Vitals.Pool.HEALTH)

		assert_gt(full, 0.0, role)
		assert_almost_eq(full, bare, 0.01, role + ": só o desenho mudou")
		assert_eq(_blooms().size(), 1, role)
		assert_eq(_blooms()[0].tint, ArmorStrikes.tint_of(role), role)
		creature.free()
		_blooms().map(func(bloom: Node) -> void: bloom.free())
		_combat.vitals.refill()


func test_a_blow_in_the_air_opens_nothing() -> void:
	var creature: Creature = _spawn(ArmorTactics.WARRIOR, 9.0)
	var move: Dictionary = creature._artist._moves[&"windup_cut"]

	_combat.answer = PlayerCombat.Answer.HURT
	ArtStrike.land(creature, move, move["strikes"][0], 1)
	assert_eq(_blooms().size(), 0)


func test_a_shot_snaps_at_the_muzzle_and_the_bolt_flies_lit() -> void:
	for role in SHOTS:
		var creature: Creature = _spawn(role, 9.0)
		var move: Dictionary = creature._artist._moves[SHOTS[role]]
		var bolts: Array[Node]

		ArtStrike.land(creature, move, move["strikes"][0], 1)
		assert_eq(_blooms().size(), 1, role)
		bolts = _world.find_children("*", "SoulBolt", true, false)
		assert_eq(bolts.size(), 1 if role == ArmorTactics.ARCHER else 0, role)

		if not bolts.is_empty():
			assert_eq((bolts[0].get_parent() as CreatureArrow).tint, ArmorStrikes.tint_of(role))

		_world.get_children().filter(_is_shown).map(func(node: Node) -> void: node.free())
		creature.free()


## O goblin continua com a flecha dele.
func test_other_archers_keep_their_plain_arrow() -> void:
	var goblin: Creature = Creature.new()

	goblin.species = Creature.Species.GOBLIN
	goblin.is_archer = true
	goblin.prey = _hero
	goblin.position = Vector3(0.0, 0.0, 9.0)
	_world.add_child(goblin)
	goblin.set_physics_process(false)
	ArtStrike.land(goblin, {"shoots": 1, "strikes": []}, Vector4(0.0, 1.0, 0.0, 0.0), 1)
	assert_eq(_world.find_children("*", "SoulBolt", true, false).size(), 0)
	assert_eq(_blooms().size(), 0)


## O branco inteiro o deixava um boneco de gesso; e o clarão de um golpe não pode ficar preso no
## corpo quando outro, de outra cor, chega em cima.
func test_the_flash_on_the_hero_is_coloured_and_always_goes_out() -> void:
	var skin: Array = _combat.model.find_children("*", "MeshInstance3D", true, false).filter(
		func(mesh: MeshInstance3D) -> bool: return mesh.skin != null
	)
	var worn: Material

	for role in MELEE:
		var creature: Creature = _spawn(role, 1.5)
		var move: Dictionary = creature._artist._moves[MELEE[role]]

		ArtStrike.land(creature, move, move["strikes"][0], 1)
		worn = skin[0].material_overlay
		assert_eq(worn, ShotContact.white(), role)
		assert_eq(ShotContact.white().shader, ShotContact.STING_SHADER, role)
		assert_eq(
			ShotContact.white().get_shader_parameter(&"tint"), ArmorStrikes.tint_of(role), role
		)
		creature.free()

	ShotContact.whiten(_combat)
	assert_eq(
		ShotContact.white().shader, CreatureFlinch.FLASH_SHADER, "a flecha comum segue branca"
	)
	await wait_seconds(0.2)
	assert_true(skin.all(func(mesh: MeshInstance3D) -> bool: return mesh.material_overlay == null))


func test_the_moon_measures_its_way_and_not_its_frames() -> void:
	var edge: SoulEdge = autofree(SoulEdge.of_color(Color.WHITE))

	edge._place_tips = PackedVector3Array(
		[Vector3.ZERO, Vector3.RIGHT, Vector3.RIGHT, Vector3.RIGHT, Vector3.RIGHT * 2.0]
	)
	edge._measure()
	assert_almost_eq(edge._shares[3], 0.5, 0.001, "parada no lugar, a fita não anda")
	assert_almost_eq(edge._shares[4], 1.0, 0.001)


func test_a_shot_outlives_the_hero_without_errors() -> void:
	for role in SHOTS:
		var creature: Creature = _spawn(role, 9.0)
		var move: Dictionary = creature._artist._moves[SHOTS[role]]

		ArtStrike.land(creature, move, move["strikes"][0], 1)

	_hero.free()
	await wait_physics_frames(3)
	assert_eq(
		_world.get_children().filter(_is_shown).size(), 4, "dois tiros no ar e os dois estalos"
	)


func test_the_mist_burns_faster_when_it_runs() -> void:
	var creature: Creature = _spawn(ArmorTactics.WARRIOR, 9.0)
	var soul: ArmorSoul = _model(creature)._soul

	for step in 30:
		creature.position.z -= 5.0 * STEP
		soul._process(STEP)

	assert_gt(soul._breath[0].speed_scale, 2.0)

	for step in 90:
		soul._process(STEP)

	assert_almost_eq(soul._breath[0].speed_scale, 1.0, 0.05)


func _is_shown(node: Node) -> bool:
	return node is ShotBloom or node is CreatureArrow or node is ArmorSpells


func _blooms() -> Array:
	return _world.get_children().filter(func(node: Node) -> bool: return node is ShotBloom)


func _model(creature: Creature) -> LivingArmorModel:
	return creature._body._model as LivingArmorModel


func _spawn(role: String, away: float, is_awake: bool = true) -> Creature:
	var creature: Creature = Creature.new()

	creature.species = Creature.Species.LIVING_ARMOR
	creature.tactics = ArmorTactics.of_role(role)
	creature.is_archer = role == ArmorTactics.ARCHER
	creature.prey = _hero
	creature.ground = func(_x: float, _z: float) -> float: return 0.0
	creature.position = Vector3(0.0, 0.0, away)
	creature.rotation.y = PI
	creature.group = [creature]
	_world.add_child(creature)
	creature.set_physics_process(false)

	if is_awake:
		_model(creature)._rouse(true)

	return creature


## O golpe anda e os efeitos com ele, até faltar pouco para o acerto.
func _advance(creature: Creature, seconds: float) -> void:
	for step in floori(seconds / STEP):
		creature._artist.act(STEP)
		_model(creature).strikes._process(STEP)
