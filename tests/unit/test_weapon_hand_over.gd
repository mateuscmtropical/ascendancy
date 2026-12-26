extends GutTest
## Na troca de lugar do saque e da guarda a mão pega a arma onde ela está: a pegada no instante
## da troca fica a poucos centímetros do lugar guardado (cintura ou costas) e do lugar na mão.
## Regressão
## de 14/12: o broquel desceu 10 cm nas costas (WeaponMounts.BACK_GRIP_OFFSET) sem reassar o
## melee.glb, e no saque ele escorregava 10 cm até a mão.

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
## O bake mede 0,3 cm na espada e 1,0 cm no broquel (GRAB do build_melee_animations.py); aqui o
## quadro do teste tem a duração do relógio e a troca cai até meio quadro antes ou depois da
## pegada, com a mão andando: 2 a 3,2 cm medidos no saque.
const HAND_OVER_TOLERANCE: float = 0.05
const MAX_SWITCH_FRAMES: int = 120

var _player: PlayerController
var _hands: WeaponHands


func before_each() -> void:
	var floor_body: StaticBody3D = StaticBody3D.new()
	var floor_shape: CollisionShape3D = CollisionShape3D.new()

	floor_shape.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(floor_shape)
	add_child_autofree(floor_body)
	_player = PLAYER_SCENE.instantiate()
	add_child_autofree(_player)
	_hands = _player.get_node("WeaponHands")
	await wait_physics_frames(5)


func test_drawing_takes_each_weapon_where_it_hangs() -> void:
	await _switch_until_armed_is(true)

	_assert_hand_over_gaps("draw")


func test_sheathing_lays_each_weapon_where_it_hangs() -> void:
	await _switch_until_armed_is(true)
	await wait_seconds(1.5)
	await _switch_until_armed_is(false)

	_assert_hand_over_gaps("sheathe")


## Starts the gesture and stops on the frame of the hand-over, before the slide moves anything.
func _switch_until_armed_is(armed: bool) -> void:
	_hands.toggle_drawn()

	for frame in MAX_SWITCH_FRAMES:
		await wait_process_frames(1)
		if _hands.is_armed() == armed:
			return

	fail_test("the hand never took the weapons")


## Each weapon's grip where it was (start of the slide) against where the new bone holds it (end).
func _assert_hand_over_gaps(gesture: String) -> void:
	var settling: Array = _hands._carried._settling

	assert_eq(settling.size(), 2, "%s: the sword and the buckler change place" % gesture)

	for entry in settling:
		var weapon: Node3D = entry[0]
		var grip: Vector3 = (
			(weapon.find_child(WeaponHands.GRIP_MARKER, true, false) as Node3D).position
		)
		var gap: float = ((entry[1] as Transform3D) * grip).distance_to(
			(entry[2] as Transform3D) * grip
		)

		assert_lt(
			gap,
			HAND_OVER_TOLERANCE,
			"%s: %s grip %.1f cm from its new place" % [gesture, weapon.name, gap * 100.0]
		)
