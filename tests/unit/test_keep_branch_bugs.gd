extends GutTest
## Regressões confirmadas na revisão da branch da masmorra fechada:
## 1. Dash durante guard slide de escudo deixava dois donos de física rodando juntos.
## 2. PlayerCombat.let_go_of_the_fight() não encerrava dodge/stagger e KeepDoor travava entrada.
## 3. KeepHalls não se registrava em Destruction.RESTORABLE_GROUP.
## 4. AreaSpell._between_walls() invertia clamp() no corredor estreito "Grate passage".
## 5. PlayerCombat._flinch() derrubava a guarda, corria entre golpes seguidos e não checava árvore.
## 6. HandGear.allows_two_hands() consultava o nome do .glb em vez do ID do item (alphas_fang).

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const LEDGER: String = "user://test_keep_branch_bugs_progress.cfg"
const STEP: float = 1.0 / 60.0
const HEAVY_ENERGY: float = 60.0

var _usual_ledger: String


func before_all() -> void:
	DungeonKit.of_all(KeepHalls.KITS)
	_usual_ledger = BossLedger.path
	BossLedger.path = LEDGER
	DirAccess.remove_absolute(LEDGER)


func after_all() -> void:
	DirAccess.remove_absolute(LEDGER)
	BossLedger.path = _usual_ledger


func after_each() -> void:
	HitStop.release()
	Engine.time_scale = 1.0


func test_dash_during_guard_slide_cuts_stagger_short_and_keeps_player_physics_off() -> void:
	var player: PlayerController = await _spawn_hero_on_floor()
	var combat: PlayerCombat = player.get_node(^"PlayerCombat")
	var stagger: PlayerStagger = player.get_node(^"PlayerStagger")
	var dodge: PlayerDodge = player.get_node(^"PlayerDodge")
	var fighter: UnarmedFighter = player.get_node(^"UnarmedFighter")
	var hands: WeaponHands = player.get_node(^"WeaponHands")

	hands.set_armed(true)
	fighter.set_blocking(true)
	_hit_front(combat, player, HEAVY_ENERGY)
	assert_true(stagger.is_physics_processing(), "guard slide iniciou")
	assert_false(player.is_physics_processing(), "guard slide tomou o corpo")

	_release_freeze(player)
	dodge.start(Vector3.RIGHT)
	assert_true(dodge.is_rolling(), "dash iniciou durante o guard slide")
	assert_false(stagger.is_physics_processing(), "stagger cedeu a física para o dash")
	assert_false(player.is_physics_processing(), "PlayerController segue desligado no dash")

	await wait_physics_frames(15)
	assert_true(dodge.is_rolling(), "ainda no meio do dash após GUARD_SECONDS")
	assert_false(
		player.is_physics_processing(),
		"guard slide encerrado não pode religar PlayerController no meio do dash"
	)


func test_let_go_of_the_fight_and_keep_door_do_not_deadlock_or_slide_corpse() -> void:
	var player: PlayerController = await _spawn_hero_on_floor()
	var combat: PlayerCombat = player.get_node(^"PlayerCombat")
	var dodge: PlayerDodge = player.get_node(^"PlayerDodge")
	var stagger: PlayerStagger = player.get_node(^"PlayerStagger")
	var fighter: UnarmedFighter = player.get_node(^"UnarmedFighter")
	var vitals: Vitals = player.get_node(^"Vitals")

	# Morte na cauda do dash: corpo não continua deslizando.
	dodge.start(Vector3.RIGHT)
	for _step in ceili((PlayerDodge.INVULNERABLE_SECONDS + 2.0 * STEP) / STEP):
		dodge._physics_process(STEP)
	assert_true(dodge.is_rolling(), "ainda na cauda do dash")

	vitals.take_damage(9999.0)
	if combat.stain != null:
		autofree(combat.stain)
	assert_false(dodge.is_rolling(), "let_go_of_the_fight encerrou o dash")
	assert_false(fighter.is_rolling, "fighter.is_rolling limpo")

	var fell_at: Vector3 = player.global_position
	await wait_physics_frames(10)
	var drift: Vector2 = Vector2(
		player.global_position.x - fell_at.x, player.global_position.z - fell_at.z
	)
	assert_lt(drift.length(), 0.05, "cadáver não desliza depois de morrer na cauda do dash")

	# Entrada na KeepDoor estando caído aborta limpo; durante dash não trava física.
	var door: KeepDoor = KeepDoor.make()
	door.hero = player
	door.day_night = DayNightCycle.new()
	add_child_autofree(door)
	add_child_autofree(door.day_night)
	watch_signals(door)

	await door._go_in_at_last(func(_share: float) -> void: pass)
	assert_null(door.halls, "caído não ergue nem entra nos salões")
	assert_signal_not_emitted(door, "entered")

	door._go_in()
	assert_null(door.halls, "_go_in aborta se herói está caído")
	assert_signal_not_emitted(door, "entered")

	# Herói vivo entrando pela 1ª vez durante dash/stagger mantém física e input após abertura.
	var live: PlayerController = await _spawn_hero_on_floor()
	var live_combat: PlayerCombat = live.get_node(^"PlayerCombat")
	var live_dodge: PlayerDodge = live.get_node(^"PlayerDodge")
	var live_stagger: PlayerStagger = live.get_node(^"PlayerStagger")
	var live_door: KeepDoor = KeepDoor.make()

	live_door.position = Vector3(40.0, 10.0, -30.0)
	live_door.hero = live
	live_door.day_night = DayNightCycle.new()
	add_child_autofree(live_door)
	add_child_autofree(live_door.day_night)

	live_stagger.start(20.0, Vector3.BACK)
	assert_true(live_stagger.is_staggered())
	assert_false(live.is_physics_processing())
	live_combat.let_go_of_the_fight()
	assert_false(live_stagger.is_staggered(), "let_go_of_the_fight encerrou o stagger")
	assert_true(live.is_physics_processing(), "física devolvida ao cancelar stagger")

	live_dodge.start(Vector3.RIGHT)
	assert_false(live.is_physics_processing(), "dash desligou física antes da porta")
	await live_door._go_in_at_last(func(_share: float) -> void: pass)
	assert_false(live_dodge.is_rolling(), "dash cancelado ao entrar na porta")
	assert_true(live.is_physics_processing(), "sem deadlock de movimento após 1ª entrada")
	assert_true(live.is_input_enabled, "input ativo após 1ª entrada")
	assert_false(stagger.is_staggered())


func test_restore_world_resets_keep_halls_guards_and_gates() -> void:
	var bare: KeepHalls = KeepHalls.new()
	bare.add_child(bare.titles)
	bare.add_child(bare.gloom)
	bare.add_child(bare.portal)
	add_child_autofree(bare)
	assert_true(
		bare.is_in_group(Destruction.RESTORABLE_GROUP),
		"KeepHalls entra em Destruction.RESTORABLE_GROUP"
	)
	Destruction.restore_world(get_tree())

	var hero: PlayerController = PLAYER_SCENE.instantiate()
	add_child_autofree(hero)
	hero.set_physics_process(false)
	var halls: KeepHalls = KeepHalls.raise()
	add_child_autofree(halls)
	halls.global_position = Vector3(300.0, -400.0, -120.0)
	halls.doorstep = Vector3(300.0, 0.05, -117.4)
	halls.take_in(hero, null)
	halls.let_in()
	await wait_process_frames(8)

	var title: String = "Hall of oaths"
	var band: HallGuards = halls.guards[title]
	var posted: int = HallsDressing.guards_of(title).size()
	var room_pos: Vector3 = halls.to_global(
		Vector3(30.0, HallsGround.height_at(30.0, 12.0) + 0.05, 12.0)
	)
	hero.global_position = room_pos
	halls._physics_process(0.0)
	await wait_process_frames(8)

	for guard: Creature in band.band().duplicate():
		guard.vitals.take_damage(9999.0)
	await wait_physics_frames(2)

	assert_eq(band.left(), 0, "armaduras abatidas")
	assert_true(halls.gates[title].is_open, "grade aberta")

	Destruction.restore_world(get_tree())
	assert_eq(band.left(), posted, "Restore World recompõe todas as armaduras")
	assert_false(halls.gates[title].is_open, "Restore World fecha a grade")
	assert_true((hero.get_node(^"PlayerCombat") as PlayerCombat).keep_fallen.is_empty())


func test_area_spell_between_walls_handles_narrow_grate_passage() -> void:
	var player: PlayerController = await _spawn_hero_on_floor()
	var spell: ExplosionSpell = player.get_node(^"ExplosionSpell")
	var passage: AABB = HallsPlan.box_of("Grate passage")
	var middle: Vector3 = passage.get_center()

	player.global_position = Vector3(middle.x, passage.position.y, middle.z)
	spell.room = passage

	var min_x: float = passage.position.x + AreaSpell.ROOM_MARGIN
	var max_x: float = passage.end.x - AreaSpell.ROOM_MARGIN

	for raw: Vector2 in [Vector2(10.0, 10.0), Vector2(-10.0, -10.0), Vector2(0.0, 5.0)]:
		var clamped: Vector2 = spell._between_walls(raw)
		var world_xz: Vector2 = Vector2(middle.x, middle.z) + clamped

		assert_between(
			world_xz.x, min_x - 0.001, max_x + 0.001, "x respeita margem no Grate passage"
		)
		assert_almost_eq(world_xz.y, middle.z, 0.001, "z não inverte no Grate passage")

	# Corredor estreito nos dois eixos também não inverte clamp().
	var tiny: AABB = AABB(Vector3(-2.0, 0.0, -2.0), Vector3(4.0, 6.0, 4.0))
	player.global_position = Vector3.ZERO
	spell.room = tiny
	for raw: Vector2 in [Vector2(10.0, 10.0), Vector2(-10.0, -10.0)]:
		var clamped: Vector2 = spell._between_walls(raw)
		assert_almost_eq(clamped.x, 0.0, 0.001, "x centralizado em sala estreita")
		assert_almost_eq(clamped.y, 0.0, 0.001, "z centralizado em sala estreita")

	assert_eq(get_errors(), [], "sem erro de clamp invertido")


func test_shield_flinch_restores_block_overlay_handles_multi_hit_and_tree_exit() -> void:
	var player: PlayerController = await _spawn_hero_on_floor()
	var combat: PlayerCombat = player.get_node(^"PlayerCombat")
	var model: CharacterModel = player.get_node(^"CharacterModel")
	var hands: WeaponHands = player.get_node(^"WeaponHands")
	var hit_clip: StringName = ShieldPoses.HIT_BY_TWO_HAND[false]
	var block_clip: StringName = ShieldPoses.BLOCK_BY_TWO_HAND[false]

	hands.set_armed(true)
	hands._block(true)
	assert_true(model.is_upper_body_playing(block_clip), "guarda ativa antes do golpe")

	_hit_front(combat, player, HEAVY_ENERGY)
	_release_freeze(player)
	assert_true(model.is_upper_body_playing(hit_clip), "primeiro flinch no escudo")

	await wait_seconds(PlayerCombat.GUARD_HIT_SECONDS * 0.5)
	_hit_front(combat, player, HEAVY_ENERGY)
	_release_freeze(player)

	await wait_seconds(PlayerCombat.GUARD_HIT_SECONDS * 0.7)
	assert_true(
		model.is_upper_body_playing(hit_clip),
		"timer antigo do 1º golpe não pode cortar o flinch do 2º golpe"
	)

	await wait_seconds(PlayerCombat.GUARD_HIT_SECONDS * 0.6)
	assert_true(
		model.is_upper_body_playing(block_clip),
		"ao fim do flinch com bloqueio ativo, restaura a guarda no tronco"
	)

	# Remoção da árvore durante os awaits (HitFreeze e timer) não pode gerar erro.
	_hit_front(combat, player, HEAVY_ENERGY)
	player.remove_child(combat)
	_release_freeze(player)
	await wait_seconds(PlayerCombat.GUARD_HIT_SECONDS + 0.08)
	combat.free()
	assert_eq(get_errors(), [], "sair da árvore durante _flinch não gera erro")


func test_woke_line_uses_singular_for_one_coin() -> void:
	var player: PlayerController = await _spawn_hero_on_floor()
	var combat: PlayerCombat = player.get_node(^"PlayerCombat")
	var stain: CoinStain = CoinStain.new()

	add_child_autofree(stain)
	stain.coins = 1
	combat.stain = stain
	assert_string_contains(combat.woke_line(), "Your 1 coin lies where you fell")
	stain.coins = 5
	assert_string_contains(combat.woke_line(), "Your 5 coins lie where you fell")


func test_hand_gear_allows_two_hands_uses_item_id_for_boss_weapons() -> void:
	var player: PlayerController = await _spawn_hero_on_floor()
	var inventory: Inventory = player.get_node(^"Inventory")
	var hands: WeaponHands = player.get_node(^"WeaponHands")
	var gear: HandGear = HandGear.new()
	var press: InputEventAction = InputEventAction.new()

	press.action = WeaponHands.BLOCK_ACTION
	press.pressed = true
	gear.inventory = inventory

	inventory.unequip(&"broquel")
	inventory.add_item(&"alphas_fang", 1)
	inventory.equip(&"alphas_fang")
	hands.set_armed(true)
	await wait_process_frames(2)

	assert_false(gear.allows_two_hands(), "alphas_fang é one_hand_only pelo ID do item")
	hands.take_input(press, true)
	await wait_process_frames(2)
	assert_false(hands.is_two_handed(), "alphas_fang não entra em duas mãos")

	inventory.add_item(&"tuskbreaker", 1)
	inventory.equip(&"tuskbreaker")
	await wait_process_frames(2)
	assert_true(gear.allows_two_hands(), "arma de chefe sem one_hand_only permite duas mãos")


func _spawn_hero_on_floor() -> PlayerController:
	var floor_body: StaticBody3D = StaticBody3D.new()
	var floor_shape: CollisionShape3D = CollisionShape3D.new()
	var player: PlayerController = PLAYER_SCENE.instantiate()

	floor_shape.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(floor_shape)
	add_child_autofree(floor_body)
	add_child_autofree(player)
	await wait_physics_frames(2)

	return player


func _hit_front(combat: PlayerCombat, player: PlayerController, energy: float) -> void:
	var model: Node3D = player.get_node(^"CharacterModel")
	var front: Vector3 = player.global_position + model.global_basis.z * 0.4 + Vector3.UP
	var attacker: Node3D = autofree(Node3D.new())

	combat.take_world_impact(Impact.new(front, -model.global_basis.z, 1.2, energy), attacker)


func _release_freeze(player: PlayerController) -> void:
	if HitFreeze.is_held(player):
		(player.get_meta(HitFreeze.HOLD) as SceneTreeTimer).timeout.emit()
	HitStop.release()


func test_unloading_the_rehearsal_releases_the_armor_materials_cleanly() -> void:
	var stage: Node3D = Node3D.new()

	add_child(stage)
	KeepRehearsal._show_armor(ArmorTactics.WARRIOR, stage)
	await wait_seconds(CreatureCinder.CHAR_SECONDS + 0.2)
	assert_false(stage.find_children("*", "MeshInstance3D", true, false).is_empty())
	stage.free()
	assert_eq(get_errors(), [], "unloading the warm armor must not lose a material")


func test_unloading_the_rehearsal_of_a_world_creature_keeps_its_materials() -> void:
	var stage: Node3D = Node3D.new()

	add_child(stage)
	CreatureVanish._warm_species(Creature.Species.BANDIT, stage)
	await wait_seconds(CreatureCinder.CHAR_SECONDS + 0.2)
	assert_false(stage.find_children("*", "MeshInstance3D", true, false).is_empty())
	stage.free()
	assert_eq(get_errors(), [], "the world can be closed while the body still has its overlay")


func test_unloading_a_fading_guard_with_a_lit_shield_keeps_its_materials() -> void:
	var body: CreatureBody = CreatureBody.new()

	body.build(Creature.Species.LIVING_ARMOR, false)
	(body._model as LivingArmorModel).role = ArmorTactics.WARRIOR
	add_child(body)
	var shield: ArmorIron = ArmorIron.all_of(body._model as LivingArmorModel)[1]
	assert_false(shield.parts.is_empty())
	body.vanish(body.queue_free)
	shield.burn(1.0, 0.0, ArmorStrikes._veil_look(ArmorStrikes.tint_of(ArmorTactics.WARRIOR)))
	body.free()
	assert_eq(get_errors(), [], "a fading shield must release its overlay before its materials")
