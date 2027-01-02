extends GutTest
## Teste ponta a ponta (headless) da masmorra fechada The Forsworn Keep: entrada pela KeepDoor,
## travessia de todos os saloes, despertar de cada armadura viva, bau da cripta, persistencia ao
## sair vivo, morte e renascimento fora do portao, as 3 fases do Aldric com tentativa apos morte,
## vitoria com premio unico, BossTriumph e saida pelo KeepPortal de volta ao degrau.

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const LEDGER: String = "user://test_dungeon_e2e_progress.cfg"
const DOOR_AT: Vector3 = Vector3(40.0, 10.0, -30.0)
const STEP: float = 1.0 / 60.0
const HALLS: Array[String] = ["Hall of oaths", "Crypt", "Long gallery", "Star chamber"]
const EXPECTED_ROLES: Dictionary[String, Dictionary] = {
	"Hall of oaths": {ArmorTactics.WARRIOR: 6},
	"Crypt": {ArmorTactics.ASSASSIN: 3},
	"Long gallery": {ArmorTactics.WARRIOR: 1, ArmorTactics.ASSASSIN: 1, ArmorTactics.ARCHER: 3},
	"Star chamber": {ArmorTactics.WARRIOR: 1, ArmorTactics.ASSASSIN: 1, ArmorTactics.MAGE: 2},
}
const ENTRY_SPOT: Dictionary[String, Vector2] = {
	"Hall of oaths": Vector2(25.0, 12.0),
	"Crypt": Vector2(60.0, 41.0),
	"Long gallery": Vector2(82.0, 68.0),
	"Star chamber": Vector2(92.0, -5.0),
}
const STAGING_SPOT: Dictionary[String, Vector2] = {
	"Hall of oaths": Vector2(0.0, 13.6),
	"Crypt": Vector2(60.0, 26.0),
	"Long gallery": Vector2(74.0, 68.0),
	"Star chamber": Vector2(92.0, 0.0),
}
const CRYPT_LOOT: Dictionary[StringName, int] = {
	&"clava": 1,
	&"adaga": 1,
	&"colar_lua": 1,
	&"anel_vigia": 1,
	&"health_potion": 3,
	&"mana_potion": 2,
	&"mana_crystal": 3,
}
const CRYPT_COINS: int = 300

var _hero: PlayerController
var _combat: PlayerCombat
var _bag: Inventory
var _vitals: Vitals
var _day_night: DayNightCycle
var _sun: DirectionalLight3D
var _world_env: WorldEnvironment
var _door: KeepDoor
var _halls: KeepHalls
var _doorstep_floor: StaticBody3D
var _usual_ledger: String


func before_all() -> void:
	_usual_ledger = BossLedger.path
	BossLedger.path = LEDGER
	DirAccess.remove_absolute(LEDGER)
	_sun = DirectionalLight3D.new()
	add_child(_sun)
	_world_env = WorldEnvironment.new()
	_world_env.environment = Environment.new()
	add_child(_world_env)
	_day_night = DayNightCycle.new()
	_day_night.sun = _sun
	_day_night.world_environment = _world_env
	_hero = PLAYER_SCENE.instantiate()
	add_child(_hero)
	_hero.make_camera_current()
	_hero.set_physics_process(false)
	_combat = _hero.get_node(^"PlayerCombat") as PlayerCombat
	_bag = _hero.get_node(^"Inventory") as Inventory
	_vitals = _hero.get_node(^"Vitals") as Vitals
	KeepVisit.outfit(_combat, _bag)
	_door = KeepDoor.make()
	_door.position = DOOR_AT
	_door.hero = _hero
	_door.day_night = _day_night
	add_child(_door)
	_doorstep_floor = _make_doorstep_floor(_door.to_global(_door._doorstep))
	add_child(_doorstep_floor)
	_door._raise_halls()
	_halls = _door.halls
	_door._go_out()
	await wait_physics_frames(2)


func after_all() -> void:
	Engine.time_scale = 1.0
	for node: Node in [_door, _hero, _doorstep_floor, _day_night, _world_env, _sun]:
		if is_instance_valid(node):
			node.free()
	DirAccess.remove_absolute(LEDGER)
	BossLedger.path = _usual_ledger


func test_01_entry_arms_hero_activates_gloom_threshold_and_closes_shortcut() -> void:
	var hands: WeaponHands = _hero.get_node(^"WeaponHands") as WeaponHands
	_halls.restore()
	_door._go_out()
	hands.set_armed(false)
	_sun.visible = true
	watch_signals(_door)
	_door.enter()
	assert_true(await wait_for_signal(_door.entered, 4.0), "KeepDoor.entered emitted")
	assert_almost_eq(
		_hero.global_position, _halls.to_global(HallsDressing.ENTRY), Vector3.ONE * 0.05
	)
	assert_true(hands.is_armed(), "hero enters armed")
	assert_eq(_halls.here(), KeepHalls.FIRE_ROOM, "Threshold active")
	assert_true(_halls.rooms[KeepHalls.FIRE_ROOM].visible)
	assert_true(_halls.rooms[KeepHalls.ARENA_ROOM].visible, "Throne hall seen through bars")
	assert_false(_halls.short_cut.is_open, "shortcut gate starts closed")
	assert_lt(_halls.short_cut.height(), 0.01)
	for title: String in HALLS:
		assert_false(_halls.gates[title].is_open, "%s gate starts closed" % title)
	_tick_gloom()
	assert_almost_eq(_halls.gloom.amount, 1.0, 0.01, "KeepGloom active")
	assert_true(_halls.gloom.company.visible, "KeepGloom company light active")
	assert_false(_sun.visible, "outside sun hidden inside keep")


func test_02_walk_all_halls_wake_every_armor_loot_crypt_and_persist_fallen() -> void:
	_halls.restore()
	_door._go_in()
	await wait_physics_frames(2)
	await _clear_hall("Hall of oaths", true)
	await _clear_hall("Crypt", false)
	_go_to(ENTRY_SPOT["Hall of oaths"])
	assert_eq(_halls.titles._name.text, KeepHalls.NAME_BY_ROOM["Crypt"], "PlaceTitle once only")
	await _verify_crypt_chest()
	await _verify_leave_alive_and_reenter()
	await _clear_hall("Long gallery", false)
	await _clear_hall("Star chamber", false)
	assert_eq(_combat.keep_fallen.size(), 18, "all 18 guards recorded in keep_fallen")


func test_03_death_mid_dungeon_respawns_outside_and_resets_keep() -> void:
	_halls.restore()
	_door._go_in()
	await wait_physics_frames(2)
	await _clear_hall("Hall of oaths", false)
	assert_eq(_combat.keep_fallen.size(), 6)
	_go_to(Vector2(60.0, 50.0))
	await wait_physics_frames(2)
	var refuge: Variant = _halls.refuge()
	assert_true(refuge is Transform3D, "refuge returns Transform3D inside keep")
	assert_almost_eq((refuge as Transform3D).origin, _halls.doorstep, Vector3.ONE * 0.01)
	assert_almost_eq(_combat.waking_place().origin, _halls.doorstep, Vector3.ONE * 0.01)
	assert_string_contains(_combat.woke_line(), PlayerCombat.WOKE_AT_KEEP)
	watch_signals(_door)
	_vitals.take_damage(99999.0)
	assert_true(PlayerCombat.is_fallen(_hero), "hero fell inside keep")
	assert_true(_combat.keep_fallen.is_empty(), "keep_fallen clears on death")
	assert_true(
		await wait_until(func() -> bool: return not PlayerCombat.is_fallen(_hero), 10.0),
		"hero finishes respawn"
	)
	await wait_physics_frames(2)
	assert_signal_emitted(_door, "left")
	assert_false(_halls.is_inside(_hero.global_position), "hero woke outside keep")
	assert_almost_eq(_hero.global_position, _halls.doorstep, Vector3.ONE * 0.1)
	assert_true(_halls._reset_on_entry, "keep marked to reset on re-entry")
	_door._go_in()
	await wait_process_frames(10)
	for title: String in HALLS:
		var expected: int = HallsDressing.guards_of(title).size()
		assert_eq(_halls.guards[title].left(), expected, "%s respawned all guards" % title)
		assert_false(_halls.gates[title].is_open, "%s gate closed again" % title)
	assert_false(_halls.short_cut.is_open, "shortcut closed again")


func test_04_aldric_three_phases_death_retry_victory_and_portal_exit() -> void:
	DirAccess.remove_absolute(LEDGER)
	_halls.fight.restore()
	_halls.restore()
	_door._go_in()
	await wait_physics_frames(4)
	var fight: BossFight = _halls.fight
	assert_eq(fight._stage, BossFight.Stage.WAITING)
	assert_false(fight.is_fighting())
	assert_false(_halls.short_cut.is_open)
	await _verify_aldric_death_retry(fight)
	await _verify_aldric_three_phase_victory(fight)
	await _verify_portal_exit()


func _clear_hall(title: String, check_lock: bool) -> void:
	var band: HallGuards = _halls.guards[title]
	var expected_total: int = HallsDressing.guards_of(title).size()
	var gate: HallGate = _halls.gates[title]
	_go_to(STAGING_SPOT[title])
	await wait_process_frames(expected_total + 4)
	assert_eq(band.band().size(), expected_total, "%s spawned all guards" % title)
	assert_eq(band.left(), expected_total)
	assert_false(gate.is_open, "%s gate closed before clearing" % title)
	_assert_hall_roles(title, band.band())
	for guard: Creature in band.band():
		_assert_guard_asleep(guard, title)
	watch_signals(_halls)
	_go_to(ENTRY_SPOT[title])
	await wait_physics_frames(2)
	assert_signal_emitted_with_parameters(_halls, "arrived", [title])
	assert_eq(_halls.titles.words(), KeepHalls.NAME_BY_ROOM[title], "PlaceTitle on %s" % title)
	assert_true(title in _halls._named)
	var locked_once: bool = false
	for guard: Creature in band.band():
		await _wake_guard(guard)
		if check_lock and not locked_once:
			_assert_target_lock(guard)
			locked_once = true
	watch_signals(band)
	for guard: Creature in band.band().duplicate():
		guard.vitals.take_damage(99999.0)
	await wait_physics_frames(12)
	assert_eq(band.left(), 0, "%s cleared" % title)
	assert_signal_emitted(band, "fell")
	assert_true(gate.is_open, "%s gate opened" % title)
	assert_gt(gate.height(), 0.0, "%s gate physically rising" % title)


func _assert_hall_roles(title: String, guards: Array[Creature]) -> void:
	var counts: Dictionary[String, int] = {}
	var balcony: Rect2 = HallsDressing.POST_BY_ROLE.get(title, {}).get(ArmorTactics.ARCHER, Rect2())
	for guard: Creature in guards:
		var role: String = guard.tactics.role
		counts[role] = counts.get(role, 0) + 1
		if title == "Long gallery" and role == ArmorTactics.ARCHER:
			var spot: Vector3 = _halls.to_local(guard.global_position)
			assert_true(balcony.has_point(Vector2(spot.x, spot.z)), "archer on balcony")
			assert_almost_eq(spot.y, 0.0, 0.25, "archer at upper floor")
	assert_eq(counts, EXPECTED_ROLES[title], "%s role counts" % title)


func _assert_guard_asleep(guard: Creature, title: String) -> void:
	var model: LivingArmorModel = guard._body._model as LivingArmorModel
	assert_eq(guard.mood(), Creature.Mood.WANDER, "%s guard starts asleep" % title)
	assert_false(model.is_awake())
	assert_false(guard._body.is_in_group(TargetLock.GROUP), "asleep not lockable")
	assert_false(guard._body._crystal.visible, "asleep crystal hidden")


func _wake_guard(guard: Creature) -> void:
	var model: LivingArmorModel = guard._body._model as LivingArmorModel
	_hero.global_position = guard.global_position + guard.global_basis.z * 2.0
	_halls._physics_process(0.0)
	for tick in 8:
		guard._physics_process(STEP)
		if guard.mood() != Creature.Mood.WANDER:
			break
	await wait_process_frames(2)
	assert_ne(guard.mood(), Creature.Mood.WANDER, "guard woke on approach")
	assert_true(model.is_awake(), "LivingArmorModel woke")
	assert_true(guard._body._crystal.visible, "crystal visible on wake")
	assert_true(guard._body.is_in_group(TargetLock.GROUP), "lock group active on wake")


func _assert_target_lock(guard: Creature) -> void:
	var lock: TargetLock = _hero.get_node(^"TargetLock") as TargetLock
	_combat.camera.look_toward(guard.global_position + Vector3.UP * 1.0)
	lock.toggle()
	assert_not_null(lock.target(), "TargetLock acquires awakened armor")
	lock.release()


func _verify_crypt_chest() -> void:
	assert_eq(_halls.chests.size(), 1)
	var chest: DungeonChest = _halls.chests[0]
	var before_coins: int = _bag.coins
	var before_counts: Dictionary[StringName, int] = {}
	for item: StringName in CRYPT_LOOT:
		before_counts[item] = _bag.count_of(item)
	watch_signals(chest)
	_hero.global_position = chest.switch.global_position
	_halls._physics_process(0.0)
	await wait_physics_frames(4)
	chest.switch.use()
	await wait_physics_frames(2)
	assert_signal_emitted(chest, "opened")
	assert_true(chest.is_open(), "Crypt chest opened")
	assert_eq(_bag.coins, before_coins + CRYPT_COINS, "Crypt chest coins")
	for item: StringName in CRYPT_LOOT:
		assert_eq(
			_bag.count_of(item),
			before_counts[item] + CRYPT_LOOT[item],
			"Crypt chest loot %s" % item
		)


func _verify_leave_alive_and_reenter() -> void:
	watch_signals(_halls)
	watch_signals(_door)
	_go_to(Vector2(0.0, 14.5))
	await wait_physics_frames(2)
	_halls.way_out.use()
	assert_signal_emitted(_halls, "wants_out")
	assert_true(await wait_for_signal(_door.left, 4.0), "left keep alive")
	assert_false(_halls.is_inside(_hero.global_position))
	assert_eq(_combat.keep_fallen.size(), 9, "keep_fallen kept on living exit")
	_door.enter()
	assert_true(await wait_for_signal(_door.entered, 4.0), "re-entered keep alive")
	await wait_process_frames(8)
	assert_eq(_halls.guards["Hall of oaths"].left(), 0, "Hall of oaths stayed cleared")
	assert_eq(_halls.guards["Crypt"].left(), 0, "Crypt stayed cleared")
	assert_true(_halls.gates["Hall of oaths"].is_open)
	assert_true(_halls.gates["Crypt"].is_open)
	assert_eq(_halls.guards["Long gallery"].left(), 5, "Long gallery still guarded")
	assert_false(_halls.gates["Long gallery"].is_open)
	# Simula retomada de save (re-muster com keep_fallen preenchido).
	_halls._muster()
	await wait_process_frames(8)
	assert_eq(_halls.guards["Hall of oaths"].left(), 0)
	assert_eq(_halls.guards["Crypt"].left(), 0)
	assert_true(_halls.gates["Hall of oaths"].is_open)
	assert_true(_halls.gates["Crypt"].is_open)
	assert_false(_halls.gates["Long gallery"].is_open)


func _verify_aldric_death_retry(fight: BossFight) -> void:
	watch_signals(_halls)
	watch_signals(fight)
	_go_to(Vector2(38.0, -20.0))
	await wait_physics_frames(3)
	assert_signal_emitted_with_parameters(_halls, "arrived", [KeepHalls.ARENA_ROOM])
	assert_true(_halls.short_cut.is_open, "shortcut opens at Throne hall")
	assert_signal_emitted(fight, "started")
	assert_true(fight.is_fighting())
	var first_boss: Boss = fight.boss
	_step_boss_and_model(first_boss, BossEntrance.seconds_of(first_boss) + 0.1)
	_damage_boss_to_share(first_boss, 0.7)
	assert_eq(first_boss.phase, 2)
	_step_boss_and_model(first_boss, _vow_seconds(first_boss) + 0.1)
	_damage_boss_to_share(first_boss, 0.55)
	assert_lt(first_boss.vitals.share(Vitals.Pool.HEALTH), 0.6)
	_vitals.take_damage(99999.0)
	fight._physics_process(STEP)
	assert_eq(fight._stage, BossFight.Stage.LOST)
	assert_eq(first_boss.state(), Boss.State.WAITING)
	assert_true(
		await wait_until(func() -> bool: return not PlayerCombat.is_fallen(_hero), 10.0),
		"hero respawns after Aldric defeat"
	)
	await wait_physics_frames(3)
	assert_signal_emitted(fight, "reset")
	assert_eq(fight._stage, BossFight.Stage.WAITING)
	assert_ne(fight.boss, first_boss)
	assert_eq(fight.boss.phase, 1)
	assert_almost_eq(fight.boss.vitals.share(Vitals.Pool.HEALTH), 1.0, 0.001)


func _verify_aldric_three_phase_victory(fight: BossFight) -> void:
	_door._go_in()
	await wait_physics_frames(4)
	assert_false(_halls.short_cut.is_open, "shortcut shut after Aldric death reset")
	watch_signals(fight)
	watch_signals(_halls)
	_go_to(Vector2(38.0, -20.0))
	await wait_physics_frames(3)
	assert_signal_emitted(fight, "started")
	var boss: Boss = fight.boss
	var model: KnightModel = boss._boss_body()._model as KnightModel
	watch_signals(boss)
	_step_boss_and_model(boss, BossEntrance.seconds_of(boss) + 0.1)
	await wait_process_frames(2)
	# Fase 1: 100% -> 70%, adagas, brilho azul.
	assert_eq(boss.phase, 1)
	assert_eq(boss._weapon, KnightArms.DAGGERS)
	assert_eq(model.arms().in_hand, KnightArms.DAGGERS)
	assert_false(model.is_kindled())
	assert_gt(model._eyes.emission.b, model._eyes.emission.r, "Phase 1 blue eyes")
	_damage_boss_to_share(boss, 0.7)
	assert_eq(boss.phase, 2)
	assert_eq(boss.state(), Boss.State.VOW)
	assert_signal_emitted_with_parameters(boss, "phase_changed", [2])
	assert_true((boss.vitals as BossVitals).is_warded, "warded during Phase 2 vow")
	# Fase 2: 70% -> 40%, espada + fogo azul apos vow.
	_step_boss_and_model(boss, _vow_seconds(boss) + 0.1)
	assert_ne(boss.state(), Boss.State.VOW)
	assert_eq(boss._weapon, KnightArms.SWORD)
	assert_eq(model.arms().in_hand, KnightArms.SWORD)
	assert_true(model._flare._rising.emitting, "Phase 2 blue sword fire active")
	assert_eq(model._flare._light.light_color, KnightPower.FIRE, "Phase 2 fire is blue")
	assert_false(model.is_kindled())
	_damage_boss_to_share(boss, 0.4)
	assert_eq(boss.phase, 3)
	assert_eq(boss.state(), Boss.State.VOW)
	assert_signal_emitted_with_parameters(boss, "phase_changed", [3])
	# Fase 3: 40% -> 0%, furia + fogo roxo + storm_onset (fora do raio de 4.5m do blast do vow).
	_hero.global_position = boss.global_position + boss.global_basis.z * 5.5
	_step_boss_and_model(boss, _vow_seconds(boss) + 0.1)
	assert_true(model.is_kindled(), "Phase 3 kindled")
	assert_true(model._rage.is_burning(), "Phase 3 rage fire burning")
	assert_gt(model._eyes.emission.r, model._eyes.emission.g, "Phase 3 purple eyes")
	assert_gt(model._eyes.emission.b, model._eyes.emission.r, "Phase 3 purple eyes")
	assert_eq(model._flare._volt, KnightModel.FURY_COLOR, "Phase 3 purple blade lightning")
	assert_eq(boss.current_move(), &"storm_onset", "Phase 3 opens with storm")
	var wisps: Array[Node] = model.find_children("*", "PowerWisps", true, false)
	assert_true(
		wisps.all(func(wisp: PowerWisps) -> bool: return wisp.power == PowerWisps.FURY),
		"all wisps turned purple fury"
	)
	_damage_boss_to_share(boss, 0.0)
	await wait_physics_frames(2)
	assert_signal_emit_count(fight, "won", 1)
	assert_eq(fight._stage, BossFight.Stage.OVER)
	assert_true(BossLedger.is_defeated(KeepHalls.BOSS))
	assert_false(BossLedger.record(KeepHalls.BOSS), "defeat recorded once")
	assert_eq(_bag.count_of(&"oathbreaker"), 1, "Oathbreaker awarded once")
	for piece: StringName in BossPrizes.KNIGHT_SET:
		assert_eq(_bag.count_of(piece), 1, "KNIGHT_SET %s awarded once" % piece)
	assert_eq(fight.find_children("*", "BossTriumph", false, false).size(), 1, "BossTriumph")
	assert_signal_emitted_with_parameters(_halls, "portal_opened", [_halls.portal_position()])
	assert_true(_halls.portal_open)
	assert_true(_halls.portal.is_standing)
	assert_false(_halls.portal.is_open, "portal waits for BossTriumph before opening")


func _verify_portal_exit() -> void:
	var portal: KeepPortal = _halls.portal
	var at: Vector3 = _halls.portal_position()
	var total_open: float = (
		KeepPortal.AFTER_TRIUMPH
		+ KeepPortal.DRAW_SECONDS
		+ KeepPortal.TEAR_SECONDS
		+ KeepPortal.WIDEN_SECONDS
		+ 0.2
	)
	for step in ceili(total_open / 0.05):
		if portal._run != null and portal._run.is_valid():
			portal._run.custom_step(0.05)
		portal._process(0.05)
	assert_true(portal.is_open, "KeepPortal opened after triumph")
	watch_signals(_halls)
	watch_signals(_door)
	_hero.global_position = at + Vector3.RIGHT * (KeepHalls.PORTAL_RADIUS + 2.0)
	_halls._physics_process(0.0)
	_hero.global_position = at
	_halls._physics_process(0.0)
	assert_signal_emit_count(_halls, "wants_out", 1)
	assert_true(_halls.is_crossing_the_light())
	assert_true(await wait_for_signal(_door.left, 5.0), "KeepDoor.left emitted via portal")
	assert_false(_halls.is_inside(_hero.global_position), "hero exited outside keep")
	var flat_gap: float = (
		Vector2(
			_hero.global_position.x - _halls.doorstep.x, _hero.global_position.z - _halls.doorstep.z
		)
		. length()
	)
	assert_lt(flat_gap, 0.15, "hero returned to doorstep")
	await wait_until(func() -> bool: return not _door.passage.is_running(), 5.0)
	Engine.time_scale = 1.0


func _tick_gloom() -> void:
	for tick in ceili((KeepGloom.CROSSING_SECONDS + 0.05) / STEP):
		_halls.gloom._process(STEP)


func _go_to(at: Vector2) -> void:
	var height: float = HallsGround.height_at(at.x, at.y)
	_hero.global_position = _halls.to_global(Vector3(at.x, height + 0.05, at.y))
	_halls._physics_process(0.0)


## Quanto dura a troca para a fase de agora: a dela no BossCatalog, se tiver.
func _vow_seconds(boss: Boss) -> float:
	return boss._vow.get("seconds", Boss.VOW_SECONDS)


func _step_boss_and_model(boss: Boss, seconds: float) -> void:
	var model: KnightModel = boss._boss_body()._model as KnightModel
	var anim: AnimationPlayer = boss._boss_body()._animation_player
	for tick in ceili(seconds / STEP):
		boss._physics_process(STEP)
		if anim != null and anim.is_playing():
			anim.advance(STEP)
		model._process(STEP)


func _damage_boss_to_share(boss: Boss, share: float) -> void:
	for blow in 120:
		if boss.vitals.share(Vitals.Pool.HEALTH) <= share + 0.001:
			return
		boss.vitals.take_damage(100.0)


static func _make_doorstep_floor(at: Vector3) -> StaticBody3D:
	var floor_body: StaticBody3D = StaticBody3D.new()
	var solid: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(12.0, 1.0, 12.0)
	solid.shape = box
	floor_body.position = at + Vector3.DOWN * 0.55
	floor_body.add_child(solid)
	return floor_body
