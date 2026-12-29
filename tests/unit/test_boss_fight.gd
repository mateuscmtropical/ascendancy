extends GutTest
## A luta numa arena (BossFight) com o herói de verdade: começa quando ele entra, recomeça inteira
## quando ele cai, rolar e defender funcionam, o chefe vencido não volta, o prêmio sai uma vez só
## e a chave do andar fica guardada em disco; quem se cura no meio da luta é punido. O prêmio
## (barra, set, restaurar o mundo) fica em test_boss_prize.gd.

const PLAYER: PackedScene = preload("res://features/player/player.tscn")
const LEDGER_PATH: String = "user://test_boss_progress.cfg"
const RADIUS: float = 12.0
const PHASE_BLOWS: Array = [[1, &"parting_cut"], [2, &"low_reap"], [3, &"low_reap"]]

var _fight: BossFight
var _player: PlayerController
var _inventory: Inventory
var _vitals: Vitals
var _real_path: String


func before_each() -> void:
	_real_path = BossLedger.path
	BossLedger.path = LEDGER_PATH
	DirAccess.remove_absolute(LEDGER_PATH)
	_player = PLAYER.instantiate()
	add_child_autofree(_player)
	_player.set_physics_process(false)
	_player.position = Vector3(0.0, 0.0, 40.0)
	_inventory = _player.get_node(^"Inventory")
	_vitals = _player.get_node(^"Vitals")
	_fight = _new_fight(&"boss_2")


func after_each() -> void:
	DirAccess.remove_absolute(LEDGER_PATH)
	BossLedger.path = _real_path


func test_the_fight_starts_when_the_hero_is_well_inside() -> void:
	watch_signals(_fight)
	_fight._physics_process(0.016)
	assert_signal_not_emitted(_fight, "started")
	_enter_arena()

	assert_signal_emit_count(_fight, "started", 1)
	assert_eq(_fight.boss.state(), Boss.State.RISING)
	assert_eq(_fight._bar.shown_text, "Aldric, the Forsworn Knight")
	assert_true(_fight._fog.visible)


func test_the_fog_holds_the_hero_inside() -> void:
	_enter_arena()
	_player.position = Vector3(0.0, 0.0, RADIUS + 1.0)
	_fight._physics_process(0.016)

	assert_almost_eq(_player.position.z, RADIUS - BossFight.EDGE, 0.01)


func test_the_fallen_hero_starts_the_whole_fight_over() -> void:
	var first: Boss = _fight.boss

	watch_signals(_fight)
	_enter_arena()
	first.vitals.take_damage(200.0)
	_vitals.take_damage(9999.0)
	_fight._physics_process(0.016)
	assert_eq(first.state(), Boss.State.WAITING, "he stops where he is")
	assert_signal_not_emitted(_fight, "reset", "until the hero wakes")
	_player.get_node(^"PlayerCombat")._is_out = false
	_vitals.refill()
	_player.position = Vector3(0.0, 0.0, 40.0)
	_fight._physics_process(0.016)

	assert_signal_emit_count(_fight, "reset", 1)
	assert_ne(_fight.boss, first)
	assert_eq(_fight.boss.vitals.share(Vitals.Pool.HEALTH), 1.0)
	_enter_arena()
	assert_signal_emit_count(_fight, "started", 2)


func test_the_hero_taken_away_ends_the_fight_too() -> void:
	watch_signals(_fight)
	_enter_arena()
	_player.position = Vector3(500.0, 0.0, 0.0)
	_fight._physics_process(0.016)
	_fight._physics_process(0.016)

	assert_almost_eq(_player.position.x, 500.0, 0.01, "not dragged back")
	assert_signal_emitted(_fight, "reset")


func test_the_beaten_boss_pays_once_and_never_comes_back() -> void:
	var again: BossFight

	watch_signals(_fight)
	_enter_arena()
	_beat(_fight.boss)

	assert_signal_emit_count(_fight, "won", 1)
	assert_eq(_inventory.count_of(&"oathbreaker"), 1)
	await wait_seconds(BossFog.FADE_SECONDS + 0.2)
	assert_false(_fight._fog.visible, "the fog lifts")
	again = _new_fight(&"boss_2")
	assert_null(again.boss, "the arena stays empty")
	again._physics_process(0.016)
	assert_eq(_inventory.count_of(&"oathbreaker"), 1)


func test_the_king_calls_his_guards_and_again_in_the_second_phase() -> void:
	_fight = _new_fight(&"floor_boss")
	_enter_arena()

	assert_eq(_fight._guards.members().size(), 1)
	assert_true(_fight._guards.members().all(_is_goblin))

	BossVow.start(_fight.boss)
	assert_eq(_fight._guards.members().size(), 3)

	_beat(_fight.boss)
	await wait_physics_frames(2)
	assert_eq(_fight._guards.members().size(), 0, "they go with the fight")


func test_the_king_hits_his_own_guard_who_stands_in_the_way() -> void:
	var guard: Creature

	_fight = _new_fight(&"floor_boss")
	_enter_arena()
	guard = _fight._guards.members()[0]
	guard.global_position = _fight.boss.global_position - _fight.boss.global_basis.z * 2.0
	_fight.boss.landed.emit(Vector4(0.5, 30.0, 4.0, 120.0))
	assert_eq(guard.vitals.share(Vitals.Pool.HEALTH), 1.0, "behind him it is safe")
	guard.global_position = _fight.boss.global_position + _fight.boss.global_basis.z * 2.0
	_fight.boss.landed.emit(Vector4(0.5, 30.0, 4.0, 120.0))
	assert_almost_eq(guard.vitals.share(Vitals.Pool.HEALTH), 1.0 - BossGuards.FRIENDLY_SHARE, 0.01)
	assert_true(guard.is_stunned(), "and his blow is lost")
	_player.position = Vector3(0.0, 0.0, 8.0)
	guard.vitals.refill()
	guard.global_position = _fight.boss.global_position + Vector3(0.0, 0.0, 4.0)
	autofree(ChainLash.draw(self, _fight.boss.global_position, 0.1, _fight.boss))._snap()
	assert_lt(guard.vitals.share(Vitals.Pool.HEALTH), 1.0, "the chain catches him too")


func test_a_blow_does_not_reach_the_hero_high_above() -> void:
	_player.position = Vector3(0.0, 6.0, 2.0)
	_fight.boss._land(Vector4(0.0, 60.0, 3.5, 360.0), false)

	assert_eq(_lost(), 0.0)


func test_flying_over_the_fog_leaves_the_fight() -> void:
	_enter_arena()
	_player.position = Vector3(0.0, _fight.room.ceiling + 1.0, 0.0)
	_fight._physics_process(0.016)

	assert_false(_fight.is_fighting())


func test_the_floor_key_is_kept_and_comes_back_with_the_game() -> void:
	var other: Inventory = Inventory.new()
	var fight: BossFight = _new_fight(&"floor_boss")

	add_child_autofree(other)
	_fight = fight
	_enter_arena()
	_beat(fight.boss)
	assert_eq(_inventory.count_of(BossCatalog.FLOOR_KEY), 1)
	assert_true(_inventory.marks.is_locked(BossCatalog.FLOOR_KEY))
	assert_has(_inventory.items_in(ItemCatalog.Tab.MATERIALS), BossCatalog.FLOOR_KEY)
	BossLedger.give_back(other)

	assert_eq(other.count_of(BossCatalog.FLOOR_KEY), 1, "read from the disk")
	assert_eq(other.count_of(&"crownsplitter"), 1)
	BossLedger.give_back(other)
	assert_eq(other.count_of(BossCatalog.FLOOR_KEY), 1, "once")


func test_the_prize_comes_even_with_a_full_bag() -> void:
	for item in ItemCatalog.ITEMS:
		if ItemCatalog.ITEMS[item]["tab"] == ItemCatalog.Tab.WEAPONS:
			_inventory.add_item(item, 1)

	BossLedger.pay(&"mini_island", _inventory)

	assert_eq(_inventory.count_of(&"tidewarden"), 1)


func test_rolling_through_a_blow_costs_nothing_and_standing_does() -> void:
	var dodge: PlayerDodge = _player.get_node(^"PlayerDodge")
	var strike: Vector4 = Vector4(0.0, 60.0, 3.5, 360.0)

	_player.position = Vector3(0.0, 0.0, 2.0)
	dodge.start(Vector3.RIGHT)
	assert_true(dodge.is_invulnerable())
	_fight.boss._land(strike, false)
	assert_eq(_vitals.share(Vitals.Pool.HEALTH), 1.0)
	dodge.set_physics_process(false)
	dodge._seconds_left = 0.0
	_fight.boss._land(strike, false)
	assert_almost_eq(_lost(), 60.0 * HeroLevel.blow_scale(_fight.boss), 0.5)


## O golpe inteiro, do aviso ao acerto, tira do herói o dano do catálogo vezes o nível do chefe:
## adagas, espada e berserk (fase, golpe) chegam nele com o chefe como autor.
func test_a_blow_of_each_phase_counts_the_level_of_the_boss(
	case: Array = use_parameters(PHASE_BLOWS)
) -> void:
	var boss: Boss = _fight.boss
	var strike: Vector4 = KnightMoves.MOVES[case[1]]["strikes"][0]
	var anger: float = BossCatalog.rage_of(&"boss_2", case[0]).get("damage", 1.0)

	_player.position = Vector3(0.0, 0.0, 2.0)
	boss.rouse()
	boss.phase = case[0]
	BossVow.finish(boss)
	boss._start_move(case[1])
	boss._tempo.rest()

	for tick in ceili((strike.x + 0.05) * 60.0):
		boss._physics_process(1.0 / 60.0)

	assert_gt(HeroLevel.blow_scale(boss), 1.0)
	assert_almost_eq(_lost(), strike.y * anger * HeroLevel.blow_scale(boss), 0.5)


func test_the_shield_holds_most_of_a_blow_from_the_front() -> void:
	var fighter: UnarmedFighter = _player.get_node(^"UnarmedFighter")
	var model: Node3D = _player.get_node(^"CharacterModel")

	_player.position = Vector3(0.0, 0.0, 2.0)
	model.global_rotation.y = PI
	fighter.set_blocking(true)
	_fight.boss._land(Vector4(0.0, 60.0, 3.5, 360.0), false)

	assert_almost_eq(
		_lost(), 60.0 * HeroLevel.blow_scale(_fight.boss) * (1.0 - PlayerCombat.SHIELD_CUT), 0.5
	)


func test_the_prize_weapon_goes_to_the_hand() -> void:
	BossLedger.pay(&"boss_2", _inventory)
	_inventory.equip(&"oathbreaker")

	assert_eq(_inventory.equipped_in(ItemCatalog.Slot.MAIN_HAND), &"oathbreaker")
	assert_eq(_hands()._gear.main_weapon(), "espada_renegada")


# Revisão de 21/12: punir pela barra deixava passar a carne crua (0,476 por quadro), punia a subida
# de nível e podia punir duas vezes um gole só. Agora é o uso do item, uma vez por PUNISH_GAP.
func test_eating_or_drinking_mid_fight_is_punished_once_per_gap() -> void:
	_inventory.add_item(&"boar_meat", 1)
	_inventory.add_item(&"health_potion", 2)
	_enter_arena()
	_vitals.take_damage(80.0)
	_fight.boss._pause = 0.8
	_inventory.use_item(&"boar_meat", 0.7)

	assert_eq(_fight.boss._pause, 0.0, "raw meat is a heal too")
	assert_eq(_fight.boss.pick_move(3.3), &"viper_lunge", "he closes in")
	_fight.boss._start_move(&"cross_cuts")
	_fight.boss._pause = 0.8
	_inventory.use_item(&"health_potion", 0.7)
	assert_eq(_fight.boss._pause, 0.8, "not again so soon")
	_fight._physics_process(BossFight.PUNISH_GAP)
	_inventory.use_item(&"health_potion", 0.7)
	assert_eq(_fight.boss._pause, 0.0)


func test_a_level_up_mid_fight_is_no_heal() -> void:
	var combat: PlayerCombat = _player.get_node(^"PlayerCombat")

	_enter_arena()
	_vitals.take_damage(80.0)
	_fight.boss._pause = 0.8
	combat.earn_xp(PlayerCombat.XP_PER_LEVEL * 3.0)
	_fight._physics_process(0.016)

	assert_gt(combat.level, 1)
	assert_eq(_fight.boss._pause, 0.8)
	assert_false(_fight.boss._wants_punish)


func test_a_boss_with_no_punishing_move_lets_the_hero_heal() -> void:
	_fight = _new_fight(&"mini_north")
	_inventory.add_item(&"health_potion", 1)
	_enter_arena()
	_inventory.use_item(&"health_potion")

	assert_false(BossCatalog.punishes_heals(&"mini_north"))
	assert_false(_fight.boss._wants_punish)


func _is_goblin(guard: Creature) -> bool:
	return guard.species == Creature.Species.GOBLIN


func _hands() -> WeaponHands:
	return _player.find_children("*", "WeaponHands", true, false)[0] as WeaponHands


func _new_fight(id: StringName) -> BossFight:
	var fight: BossFight = BossFight.new()

	add_child_autofree(fight)
	fight.set_physics_process(false)
	fight.setup(id, Vector3.ZERO, RADIUS, _player)

	if fight.boss != null:
		fight.boss.set_physics_process(false)

	return fight


func _enter_arena() -> void:
	_player.position = Vector3(0.0, 0.0, RADIUS * 0.5)
	_fight._physics_process(0.016)


## Vence de uma vez, sem esperar a troca de cada fase.
func _beat(boss: Boss) -> void:
	for blow in 60:
		boss.vitals.take_damage(9999.0)

		if boss.state() == Boss.State.VOW:
			BossVow.finish(boss)


func _lost() -> float:
	return _vitals.maximum(Vitals.Pool.HEALTH) - _vitals.value(Vitals.Pool.HEALTH)
