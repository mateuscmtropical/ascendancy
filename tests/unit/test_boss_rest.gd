extends GutTest
## O chefe que espera longe do herói dorme (BossFight.SLEEPS): nada dele roda até alguém chegar.

const LEDGER_PATH: String = "user://test_boss_rest.cfg"

var _real_path: String
var _hero: Node3D
var _fight: BossFight


func before_each() -> void:
	_real_path = BossLedger.path
	BossLedger.path = LEDGER_PATH
	DirAccess.remove_absolute(LEDGER_PATH)
	_hero = Node3D.new()
	add_child_autofree(_hero)
	_fight = BossFight.new()
	add_child_autofree(_fight)
	_fight.set_physics_process(false)
	_fight.setup(&"mini_south", Vector3.ZERO, 12.0, _hero)


func after_each() -> void:
	DirAccess.remove_absolute(LEDGER_PATH)
	BossLedger.path = _real_path


func test_far_from_the_hero_nothing_of_the_boss_runs() -> void:
	_stand(BossFight.SLEEPS.x + 5.0)

	assert_false(_fight.boss.can_process())


func test_the_hero_comes_and_all_of_it_wakes() -> void:
	_stand(BossFight.SLEEPS.x + 5.0)
	_stand(BossFight.SLEEPS.y - 5.0)

	assert_true(_fight.boss.can_process())
	assert_true(_fight._guards.can_process())
	assert_true(_fight._bar.can_process())


func test_put_back_while_it_slept_it_starts_awake() -> void:
	_stand(BossFight.SLEEPS.x + 5.0)
	_fight.restore()

	assert_true(_fight.boss.can_process())
	assert_true(_fight._guards.can_process())


func _stand(distance: float) -> void:
	_hero.position = Vector3(0.0, 0.0, distance)
	_fight._physics_process(1.0 / 60.0)
