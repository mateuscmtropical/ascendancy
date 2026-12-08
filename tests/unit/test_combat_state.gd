extends GutTest
## Em combate (PlayerCombat.is_fighting): quando começa, quando acaba e a estamina só nele.

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const STAMINA: Vitals.Pool = Vitals.Pool.STAMINA

var _player: PlayerController
var _combat: PlayerCombat
var _vitals: Vitals


func before_each() -> void:
	var floor_body: StaticBody3D = StaticBody3D.new()
	var floor_shape: CollisionShape3D = CollisionShape3D.new()

	floor_shape.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(floor_shape)
	add_child_autofree(floor_body)
	_player = PLAYER_SCENE.instantiate()
	add_child_autofree(_player)
	_combat = _player.get_node("PlayerCombat")
	_vitals = _player.get_node("Vitals")


func test_combat_ends_three_seconds_after_the_last_hunt() -> void:
	_combat.feel_fight(_combat)
	_combat._physics_process(PlayerCombat.FIGHT_HOLD_SECONDS - 0.5)

	assert_true(_combat.is_fighting(), "still hunted")

	_combat._physics_process(1.0)

	assert_false(_combat.is_fighting(), "out of the hunt for 3 s: the fight is over")


func test_killing_the_hunter_ends_the_fight_at_once() -> void:
	var hunter: Node = Node.new()

	add_child_autofree(hunter)
	_combat.feel_fight(hunter)
	hunter.queue_free()
	await wait_frames(1)
	_combat._physics_process(0.01)

	assert_false(_combat.is_fighting())


func test_out_of_combat_strikes_and_rolls_cost_no_stamina() -> void:
	_combat._physics_process(0.01)

	assert_true(_vitals.spend(STAMINA, 30.0))
	assert_eq(_vitals.value(STAMINA), 100.0, "the stamina is only for the fight (owner request)")
