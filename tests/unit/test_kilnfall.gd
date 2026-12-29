extends GutTest
## O selo do forno pertence ao machado na mão direita. É efeito de contato,
## não aumenta o alcance nem a contagem de golpes.

const AXE: PackedScene = preload("res://art/weapons/machado.glb")
const HERO: PackedScene = preload("res://features/player/character_model.tscn")
const MAIN: UnarmedFighter.Attack = UnarmedFighter.Attack.SLASH

var _body: Node3D
var _fighter: UnarmedFighter
var _weapon: Node3D


func before_each() -> void:
	_body = Node3D.new()
	add_child_autofree(_body)
	_fighter = UnarmedFighter.new()
	_fighter.name = &"UnarmedFighter"
	_body.add_child(_fighter)
	_fighter.weapon = WieldedWeapon.of(&"machado")
	_weapon = AXE.instantiate()
	var model: CharacterModel = HERO.instantiate()
	_body.add_child(model)
	_body.add_child(_weapon)
	Kilnfall.mount(_weapon, model)


func test_grips_edge_and_stats() -> void:
	assert_eq(_fighter.weapon.moveset, FighterMoves.Moveset.SMASH)
	assert_eq(_fighter.weapon.power, 1.3)
	assert_eq(_fighter.weapon.speed, 0.85)
	assert_eq(_fighter.weapon.reach, 0.0)
	assert_eq(_fighter.weapon.weight, 5.0)
	assert_almost_eq(_marker("grip_main").y, 0.0, 0.001)
	assert_almost_eq(_marker("grip_off").y, -0.0875, 0.001)
	assert_gt(_marker("coal_tip").x, 0.15)
	assert_gt(_marker("coal_tip").y - _marker("coal_heel").y, 0.2)


func test_lift_opposes_the_last_chop_then_settles() -> void:
	var lift: FighterMoves.Move = FighterMoves.Move.SLASH_RISING
	var chop: FighterMoves.Move = FighterMoves.Move.GREAT_CHOP_HIGH
	assert_gt(Kilnfall.coil(lift, 0.5).x, 0.0)
	assert_lt(Kilnfall.coil(lift, 1.0).x, 0.0)
	assert_lt(Kilnfall.coil(chop, 0.5).x, 0.0)
	assert_gt(Kilnfall.coil(chop, 1.0).x, 0.0)
	assert_eq(Kilnfall.coil(chop, 1.6), Vector3.ZERO)


func test_opener_cuts_without_breaking_the_floor() -> void:
	_fighter.request_attack(MAIN)
	assert_true(Kilnfall.applies(_fighter))
	_advance(0.69)
	assert_eq(_count(), 0)
	_fighter.cancel()
	_fighter.weapon = WieldedWeapon.of(&"lanca")
	_fighter.request_attack(MAIN)
	assert_false(Kilnfall.applies(_fighter))


func test_heavy_opens_one_seam_at_contact_then_fades() -> void:
	_charge()
	assert_eq(_count(), 0)
	_advance(1.27)
	assert_eq(_count(), 1)
	await wait_seconds(KilnFracture.LIFE + 0.16)
	assert_eq(_count(), 0)


func test_cancel_and_unequip_before_contact() -> void:
	_charge()
	_fighter.cancel()
	_weapon.queue_free()
	await wait_frames(2)
	_advance(1.5)
	assert_false(Kilnfall.applies(_fighter))
	assert_eq(_count(), 0)


func test_plunge_waits_for_landing() -> void:
	_fighter.request_plunge()
	_advance(0.95)
	assert_eq(_count(), 0)
	_fighter.land()
	_advance(0.24)
	assert_eq(_count(), 1)


func _charge() -> void:
	_fighter.request_attack(MAIN)
	_fighter.is_slash_held = true
	_advance(UnarmedFighter.HEAVY_HOLD_SECONDS + 0.02)
	_fighter.is_slash_held = false
	assert_eq(_fighter.current_move(), FighterMoves.Move.SMASH_HEAVY)


func _advance(seconds: float) -> void:
	for i in ceili(seconds * 60.0):
		_fighter.advance(1.0 / 60.0)


func _marker(key: String) -> Vector3:
	var node: Node3D = _weapon.find_child(key, true, false)
	return node.position


func _count() -> int:
	return _body.get_children().filter(func(n: Node) -> bool: return n is KilnFracture).size()
