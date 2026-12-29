extends GutTest
## A vara de sondagem usa os tempos de acerto da família de lanças.
## A onda é um único acerto mais largo, restrito à mão que a empunha.

const MAIN: UnarmedFighter.Attack = UnarmedFighter.Attack.SLASH
const WEAPON: PackedScene = preload("res://art/weapons/tidewake.glb")
const HERO: PackedScene = preload("res://features/player/character_model.tscn")

var _body: Node3D
var _fighter: UnarmedFighter


func before_each() -> void:
	_body = Node3D.new()
	add_child_autofree(_body)
	_fighter = UnarmedFighter.new()
	# TidewakeSpray looks for him by the name he has in player.tscn.
	_fighter.name = "UnarmedFighter"
	_body.add_child(_fighter)
	_fighter.weapon = WieldedWeapon.of(&"tidewake")


func test_smith_and_hand_markers() -> void:
	var weapon: Node3D = WEAPON.instantiate()
	add_child_autofree(weapon)
	assert_true(ShopCatalog.stock_of(ShopCatalog.Shop.SMITH).has(&"tidewake"))
	assert_true(ShopCatalog.buys(ShopCatalog.Shop.SMITH, &"tidewake"))
	assert_true(ItemCatalog.allows_two_hands(&"tidewake"))
	assert_eq(_fighter.weapon.moveset, FighterMoves.Moveset.THRUST)
	assert_almost_eq(_marker(weapon, "grip_main"), 0.0, 0.001)
	assert_almost_eq(_marker(weapon, "grip_off"), -0.48, 0.001)
	assert_gt(_marker(weapon, "blade_tip"), 1.3)
	assert_gt(_marker(weapon, "blade_base"), 0.7)


func test_the_visor_covers_the_face_but_not_the_sleeves() -> void:
	var pieces: Array[StringName] = [&"elmo_ferro"]
	assert_true(PlayerOutfit.is_covered("Male_Head_Skin", pieces))
	assert_true(PlayerOutfit.is_covered("Female_Eyes", pieces))
	assert_false(PlayerOutfit.is_covered("Male_Ranger_Arms", pieces))
	pieces.clear()
	assert_false(PlayerOutfit.is_covered("Female_Eyes", pieces))


func test_only_the_charged_thrust_spreads_out_to_both_sides() -> void:
	_fighter.request_attack(MAIN)
	assert_true(TidewakeMove.applies(_fighter))
	assert_eq(_impact().half_width, 0.0)
	_hold()
	assert_eq(_impact().half_width, TidewakeMove.FAN_HALF_WIDTH)
	assert_gt(_impact().energy_at(_impact().origin + Vector3.RIGHT), 0.0)
	_fighter.cancel()
	_fighter.weapon = WieldedWeapon.of(&"lanca")
	_fighter.request_attack(MAIN)
	_hold()
	assert_eq(_impact().half_width, 0.0)
	assert_eq(_impact().energy_at(_impact().origin + Vector3.RIGHT), 0.0)


func test_turn_ends_before_the_contact_and_the_trunk_releases() -> void:
	assert_almost_eq(TidewakeMove.spin(0.585), PI, 0.001)
	assert_eq(TidewakeMove.spin(1.0), 0.0)
	var heavy: FighterMoves.Move = FighterMoves.Move.GREAT_THRUST_HEAVY
	assert_lt(TidewakeMove.coil(heavy, 0.53).x, 0.0)
	assert_gt(TidewakeMove.coil(heavy, 1.0).x, 0.0)
	assert_eq(TidewakeMove.coil(heavy, 1.48), Vector3.ZERO)


func test_plunge_waits_for_ground_then_raises_one_wave() -> void:
	var model: CharacterModel = HERO.instantiate()
	var weapon: Node3D = WEAPON.instantiate()
	_body.add_child(model)
	_body.add_child(weapon)
	TidewakeSpray.mount(weapon, model)
	_fighter.request_plunge()
	_fighter.advance(0.8)
	assert_eq(_waves().size(), 0)
	_fighter.land()
	_fighter.advance(0.15)
	assert_eq(_impact().radius, TidewakeMove.PLUNGE_RADIUS)
	assert_eq(_waves().size(), 1)
	await wait_seconds(IronSurge.LIFE + 0.12)
	assert_eq(_waves().size(), 0)


func test_cancel_and_stow_during_charge_leave_no_wave() -> void:
	var model: CharacterModel = HERO.instantiate()
	var weapon: Node3D = WEAPON.instantiate()
	_body.add_child(model)
	_body.add_child(weapon)
	TidewakeSpray.mount(weapon, model)
	_fighter.request_attack(MAIN)
	_hold()
	_fighter.cancel()
	weapon.queue_free()
	await wait_frames(2)
	_fighter.advance(1.5)
	assert_eq(_waves().size(), 0)
	assert_false(TidewakeMove.applies(_fighter))


func _marker(weapon: Node3D, key: String) -> float:
	var node: Node3D = weapon.find_child(key, true, false)
	return node.position.y


func _hold() -> void:
	_fighter.is_slash_held = true
	_fighter.advance(UnarmedFighter.HEAVY_HOLD_SECONDS + 0.015)
	_fighter.is_slash_held = false
	assert_true(TidewakeMove.HEAVY.has(_fighter.current_move()))


func _impact() -> Impact:
	return _fighter.impact_of(_fighter.current_move(), Vector3.ZERO, Vector3.BACK)


func _waves() -> Array:
	return _body.get_children().filter(func(node: Node) -> bool: return node is IronSurge)
