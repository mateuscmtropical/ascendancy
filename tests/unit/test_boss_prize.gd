extends GutTest
## O prêmio do chefe com o herói de verdade: a lista na barra, o set do cavaleiro junto com a
## espada, a vitória sem bolsa que não gasta o prêmio e "Restaurar mundo", que põe o chefe vencido
## de pé e paga de novo (a chave do andar continua uma só), mesmo no meio da luta; o que ele já deu
## volta ao abrir o jogo mesmo depois de restaurar.

const PLAYER: PackedScene = preload("res://features/player/player.tscn")
const LEDGER_PATH: String = "user://test_boss_prize_progress.cfg"
const RADIUS: float = 12.0

var _fight: BossFight
var _player: PlayerController
var _inventory: Inventory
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
	_fight = BossFight.new()
	add_child_autofree(_fight)
	_fight.set_physics_process(false)
	_fight.setup(&"boss_2", Vector3.ZERO, RADIUS, _player)
	_fight.boss.set_physics_process(false)


func after_each() -> void:
	DirAccess.remove_absolute(LEDGER_PATH)
	BossLedger.path = _real_path


# Regressão de 21/12: o dono venceu o cavaleiro e não viu prêmio nenhum (só o aviso do canto).
func test_the_bar_lists_the_prizes_after_the_win() -> void:
	_enter_arena()
	_beat(_fight.boss)

	assert_string_contains(_fight._bar.prize_text, "Oathbreaker")
	assert_string_contains(_fight._bar.prize_text, "Forsworn Helm")
	assert_string_contains(_fight._bar.prize_text, "Forsworn Cuirass")


func test_the_knight_leaves_his_whole_set_with_the_sword() -> void:
	_enter_arena()
	_beat(_fight.boss)

	for piece in BossPrizes.KNIGHT_SET:
		assert_eq(_inventory.count_of(piece), 1, piece)


# Pedido do dono (21/12): o set cai do chefe e o jogador veste o que caiu, as quatro
# peças de uma vez; a capa vem com o peitoral (22/12).
func test_the_set_he_leaves_goes_on_the_hero() -> void:
	var outfit: PlayerOutfit = _inventory.get_node(^"PlayerOutfit")
	var vitals: Vitals = _player.get_node(^"Vitals")

	_enter_arena()
	_beat(_fight.boss)

	assert_eq(outfit.worn_meshes().size(), 0, "nothing goes on by itself")

	for piece in BossPrizes.KNIGHT_SET + [&"oathbreaker"]:
		_inventory.equip(piece)

		assert_eq(_inventory.equipped_in(ItemCatalog.slot_of(piece)), piece)

	assert_eq(BossPrizes.KNIGHT_SET.size(), 4)
	assert_eq(outfit.worn_meshes().size(), 5, "every piece on the body, and the cape")
	assert_eq(vitals.defense, 91.0)


func test_a_win_without_a_bag_does_not_spend_the_prize() -> void:
	_inventory.remove_from_group(Inventory.GROUP)
	_enter_arena()
	_beat(_fight.boss)

	assert_push_error("No hero bag")
	assert_false(BossLedger.is_defeated(&"boss_2"), "the prize is still there to win")
	assert_eq(_fight._bar.prize_text, "")


func test_restoring_the_world_brings_the_beaten_boss_back_and_he_pays_again() -> void:
	var first: Boss = _fight.boss

	_enter_arena()
	_beat(first)
	Destruction.restore_world(get_tree())

	assert_false(BossLedger.is_defeated(&"boss_2"))
	assert_ne(_fight.boss, first)
	assert_eq(_fight.boss.vitals.share(Vitals.Pool.HEALTH), 1.0)
	_fight.boss.set_physics_process(false)
	_player.position = Vector3(0.0, 0.0, 40.0)
	_fight._physics_process(0.016)
	_enter_arena()
	assert_true(_fight.is_fighting())
	_beat(_fight.boss)

	assert_eq(_inventory.count_of(&"oathbreaker"), 2, "paid again, even twice")
	assert_eq(_inventory.count_of(&"elmo_cavaleiro"), 2)
	assert_true(BossLedger.is_defeated(&"boss_2"))


func test_restoring_in_the_last_phase_brings_him_back_to_the_first() -> void:
	_enter_arena()

	for phase in 2:
		BossVow.start(_fight.boss)
		BossVow.finish(_fight.boss)

	assert_eq(_fight.boss.phase, 3)
	Destruction.restore_world(get_tree())

	assert_eq(_fight.boss.phase, 1)
	assert_eq(_fight.boss.vitals.share(Vitals.Pool.HEALTH), 1.0)
	assert_false((_fight.boss.vitals as BossVitals).is_warded)
	assert_eq(_fight.boss._boss_body()._model.arms().in_hand, KnightArms.DAGGERS)


# Dono, 29/12: a vida do cavaleiro embaixo da tela, como a dos outros, e depois o prêmio.
func test_his_bars_open_with_the_fight_and_tell_the_win() -> void:
	_enter_arena()
	await wait_seconds(BossBar.FADE_SECONDS + 0.2)
	assert_true(_fight._bar.is_shown())
	assert_eq(_fight._bar.rows().size(), 3)
	_beat(_fight.boss)
	await wait_seconds(BossBar.FADE_SECONDS + 0.2)

	assert_true(_fight._bar.is_shown())
	assert_string_contains(_fight._bar.prize_text, "Oathbreaker")


func test_restoring_keeps_a_single_floor_key() -> void:
	BossLedger.pay(&"floor_boss", _inventory)
	BossLedger.pay(&"floor_boss", _inventory)

	assert_eq(_inventory.count_of(BossCatalog.FLOOR_KEY), 1)
	assert_eq(_inventory.count_of(&"crownsplitter"), 2)


# Revisão de 21/12: restaurar tirava o chefe do único registro do give_back, e quem fechava o jogo
# antes de vencer de novo perdia prêmio, set e chave.
func test_what_he_gave_still_comes_back_after_a_restore() -> void:
	var other: Inventory = Inventory.new()

	add_child_autofree(other)
	_enter_arena()
	_beat(_fight.boss)
	Destruction.restore_world(get_tree())
	BossLedger.record(&"floor_boss")
	BossLedger.forget(&"floor_boss")
	BossLedger.give_back(other)

	assert_false(BossLedger.is_defeated(&"boss_2"))
	assert_eq(other.count_of(BossCatalog.FLOOR_KEY), 1)
	assert_eq(other.count_of(&"crownsplitter"), 1)
	assert_eq(other.count_of(&"oathbreaker"), 1)
	assert_eq(other.count_of(&"peitoral_cavaleiro"), 1)


# As joias de chefe (22/12) chegam a quem já o tinha vencido antes de elas existirem, uma vez só.
func test_the_jewels_reach_who_had_already_beaten_their_bosses() -> void:
	var bag: Inventory = Inventory.new()

	add_child_autofree(bag)
	BossLedger.record(&"floor_boss")
	BossLedger.record(&"mini_island")
	bag.add_item(&"crownsplitter", 1)
	bag.add_item(&"tidewarden", 1)
	BossLedger.give_back(bag)

	assert_eq(bag.count_of(&"anel_rei"), 1)
	assert_eq(bag.count_of(&"colar_lago"), 1)

	BossLedger.give_back(bag)

	assert_eq(bag.count_of(&"anel_rei"), 1, "the second time adds nothing")
	assert_eq(bag.count_of(&"colar_lago"), 1)
	assert_eq(bag.count_of(&"crownsplitter"), 1)


# Revisão de 21/12: vencer de novo com a chave na bolsa anunciava a chave sem dar.
func test_a_second_key_is_neither_given_nor_announced() -> void:
	var king: BossFight = _new_fight(&"floor_boss")

	BossLedger.pay(&"floor_boss", _inventory)
	_fight = king
	watch_signals(_inventory)
	_enter_arena()
	_beat(king.boss)

	assert_eq(_inventory.count_of(BossCatalog.FLOOR_KEY), 1)
	assert_false(king._bar.prize_text.contains("First Floor Key"), king._bar.prize_text)
	assert_string_contains(king._bar.prize_text, "Crownsplitter")
	assert_signal_emit_count(_inventory, "item_picked_up", 0, "not before the prize is seen")
	await wait_seconds(BossTriumph.PRIZE_AFTER + 0.5)
	assert_signal_emit_count(_inventory, "item_picked_up", 2, "the axe and the ring in the corner")


func test_restoring_in_the_middle_of_the_fight_puts_everything_back() -> void:
	var sound: Soundscape = Soundscape.new()
	var usual: AudioStream = AudioStreamGenerator.new()
	var first: Boss

	# Keep the hero in ordinary combat even after the arena opens again.
	sound.mood = Soundscape.Mood.BATTLE
	sound.music_by_mood[Soundscape.Mood.BATTLE] = usual
	add_child_autofree(sound)
	sound.set_process(false)
	await wait_seconds(Soundscape.MUSIC_FADE_IN_SECONDS + 0.1)
	assert_same(_playing_music(sound), usual)
	_fight = _new_fight(&"floor_boss")
	first = _fight.boss
	_enter_arena()
	assert_true(_fight.is_fighting())
	assert_eq(_fight._guards.members().size(), 1)
	await wait_seconds(BossScore.FADE_OUT_SECONDS + BossScore.FADE_IN_SECONDS + 0.1)
	assert_same(_playing_music(sound), BossFight.MUSIC)
	assert_same(sound.music_by_mood[Soundscape.Mood.BATTLE], usual)
	_fight.restore()
	await wait_seconds(BossFog.FADE_SECONDS + 0.2)

	assert_false(_fight.is_fighting())
	assert_ne(_fight.boss, first)
	assert_eq(_fight.boss.state(), Boss.State.WAITING)
	assert_eq(_fight._guards.members().size(), 0, "the guards go")
	assert_false(_fight._fog.visible, "the fog lifts")
	assert_false(_fight._bar.is_shown(), "the bar closes")
	assert_false(sound._boss.is_active())
	assert_same(sound.music_by_mood[Soundscape.Mood.BATTLE], usual)
	await wait_seconds(Soundscape.MUSIC_FADE_IN_SECONDS + 0.2)
	assert_same(_playing_music(sound), usual, "the usual music is back")


func _playing_music(sound: Soundscape) -> AudioStream:
	var active: AudioStreamPlayer = sound._music_players[sound._playing_index]

	assert_true(active.playing)
	assert_false(sound._music_players[1 - sound._playing_index].playing)

	return active.stream


func test_aldric_requires_strength_25_for_blows_and_timely_defence_in_each_phase() -> void:
	var combat: PlayerCombat = _player.get_node(^"PlayerCombat")
	var boss: Boss = _fight.boss

	combat.set_level(100)
	_enter_arena()
	boss._physics_process(Boss.RISE_SECONDS + 0.01)
	for phase in range(1, 4):
		if phase > 1:
			for hit in 5:
				boss.vitals.take_damage(99999.0)
			assert_eq(boss.state(), Boss.State.VOW)
			assert_almost_eq(
				boss.vitals.share(Vitals.Pool.HEALTH), 0.7 if phase == 2 else 0.4, 0.001
			)
			boss.break_posture()
			assert_eq(boss.state(), Boss.State.VOW)
			BossVow.finish(boss)

		assert_eq(boss.phase, phase)
		for strength in [24, 25]:
			combat.attributes.set_level(HeroAttributes.Stat.STRENGTH, strength, combat.vitals)
			for source: Node3D in [_player, _player.get_node(^"CleaveSpell")]:
				var health: float = boss.vitals.value(Vitals.Pool.HEALTH)
				var hit := Impact.new(boss.global_position + Vector3.UP, Vector3.BACK, 1.0, 5.0)

				boss._enter(Boss.State.CHASE)
				boss._poise = 1.0
				boss.take_world_impact(hit, source)
				assert_lt(boss.vitals.value(Vitals.Pool.HEALTH), health)
				assert_eq(boss.state() == Boss.State.BROKEN, strength >= 25, source.name)
				if strength < 25:
					assert_eq(boss._poise, 1.0)

			boss._enter(Boss.State.CHASE)
			boss._poise = 1.0
			combat.timely._unbalance(boss, TimelyDefence.POISE_BY_GUARD)
			assert_eq(boss.state() == Boss.State.BROKEN, strength >= 25, "guard")
			if strength < 25:
				assert_eq(boss._poise, 1.0)

			boss._enter(Boss.State.CHASE)
			boss.break_posture()
			assert_eq(boss.state() == Boss.State.BROKEN, strength >= 25, "forced break")


func test_other_bosses_still_lose_poise_at_starting_strength() -> void:
	_fight = _new_fight(&"floor_boss")
	_enter_arena()
	_fight.boss._enter(Boss.State.CHASE)
	_fight.boss.lose_poise(1.0)
	assert_eq(_fight.boss.state(), Boss.State.BROKEN)

	_fight.boss._enter(Boss.State.CHASE)
	_fight.boss.break_posture()
	assert_eq(_fight.boss.state(), Boss.State.BROKEN, "under a falling load (FallingLoad)")


func test_aldric_victory_saves_the_prize_before_the_next_autosave() -> void:
	var keeper := HeroKeeper.new(_player, autofree(DayNightCycle.new()))

	add_child(keeper)
	keeper.open({})
	keeper.keep(true)
	_enter_arena()
	_beat(_fight.boss)
	# Simulate a restart from the files already on disk, before another frame or clean shutdown.
	var saved: Dictionary = HeroLedger.read()
	var items: Dictionary = saved[HeroLedger.BAG]["items"]

	assert_true(BossLedger.is_defeated(&"boss_2"))
	assert_eq(_inventory.count_of(&"oathbreaker"), 1)
	for item in BossCatalog.rewards_of(&"boss_2"):
		assert_eq(items.get(String(item), 0), 1, String(item))
	assert_eq(saved[HeroLedger.HERO]["level"], _player.get_node(^"PlayerCombat").level)
	keeper.free()
	DirAccess.remove_absolute(HeroLedger.file_path())


func _new_fight(id: StringName) -> BossFight:
	var fight: BossFight = BossFight.new()

	add_child_autofree(fight)
	fight.set_physics_process(false)
	fight.setup(id, Vector3.ZERO, RADIUS, _player)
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


func test_the_mire_leaves_the_iron_that_rusted_in_him() -> void:
	var fight: BossFight = BossFight.new()

	add_child_autofree(fight)
	fight.set_physics_process(false)
	fight.setup(&"boss_3", Vector3.ZERO, RADIUS, _player)
	fight.boss.set_physics_process(false)
	_beat(fight.boss)
	assert_eq(_inventory.count_of(&"mireglass"), 1)
	assert_eq(_inventory.count_of(&"chain_iron"), 8)
	assert_string_contains(fight._bar.prize_text, ItemCatalog.info(&"chain_iron")["name"])
