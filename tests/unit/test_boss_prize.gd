extends GutTest
## O prêmio do chefe com o herói de verdade: a lista na barra, o set do cavaleiro junto com a
## espada, a vitória sem bolsa que não gasta o prêmio e "Restaurar mundo", que põe o chefe vencido
## de pé e paga de novo (a chave do andar continua uma só).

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
	assert_string_contains(_fight._bar.prize_text, "Forsworn Tattered Cape")


func test_the_knight_leaves_his_whole_set_with_the_sword() -> void:
	_enter_arena()
	_beat(_fight.boss)

	for piece in BossPrizes.KNIGHT_SET:
		assert_eq(_inventory.count_of(piece), 1, piece)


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


func test_restoring_keeps_a_single_floor_key() -> void:
	BossLedger.pay(&"floor_boss", _inventory)
	BossLedger.pay(&"floor_boss", _inventory)

	assert_eq(_inventory.count_of(BossCatalog.FLOOR_KEY), 1)
	assert_eq(_inventory.count_of(&"crownsplitter"), 2)


func _enter_arena() -> void:
	_player.position = Vector3(0.0, 0.0, RADIUS * 0.5)
	_fight._physics_process(0.016)


func _beat(boss: Boss) -> void:
	for blow in 40:
		boss.vitals.take_damage(9999.0)
