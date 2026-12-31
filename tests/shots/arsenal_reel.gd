extends "res://tests/shots/hand_to_hand_reel.gd"
## Revisão das armas. Mesmas entradas e mesmo intervalo de ligação do ensaio
## desarmado. Para o arco, o tempo de soltar a corda vem de QuickCast.

var _hands: WeaponHands
var _inventory: Inventory


func _run() -> void:
	seed(3112)
	var stage: Node3D = preload("res://tests/shots/creature_fight.tscn").instantiate()
	stage.set_script(null)
	DuskGrove.plant(stage, true)
	add_child(stage)
	_player = stage.get_node("Player")
	add_child(_side)
	_player.make_camera_current()
	_home = _player.global_position
	_fighter = _player.get_node("UnarmedFighter")
	_fighter.strike_reached.connect(_contact)
	_player.get_node("BlowFeel").blow_felt.connect(_impact)
	_hands = _player.get_node("WeaponHands")
	_inventory = _player.get_node("Inventory")
	await _wait(0.7)
	await _demonstrate()
	print("REEL ", "FAILED" if _failed else "COMPLETE")
	get_tree().quit(1 if _failed else 0)


func _demonstrate() -> void:
	_arm(&"adaga", &"alphas_fang")
	await _combo("scissors", WeaponHands.BLOCK_ACTION, 3)
	await _combo("contact", WeaponHands.BLOCK_ACTION, 3, true)
	await _charge("dagger_charge", WeaponHands.BLOCK_ACTION)
	_arm(&"alphas_fang")
	await _combo("dagger", PUNCH, 4)
	_arm(&"machado", &"adaga")
	await _combo("left", WeaponHands.BLOCK_ACTION, 4)
	_arm(&"lanca")
	await _combo("spear", PUNCH, 3)
	await _charge("spear_charge", PUNCH)
	_arm(&"tidewarden")
	_hands._set_grip(true, false)
	await _combo("pike", PUNCH, 3)
	_arm(&"tidewarden", &"lanca")
	await _combo("spears", WeaponHands.BLOCK_ACTION, 3)
	_arm(&"crownsplitter")
	await _combo("axe", PUNCH, 4)
	_hands._set_grip(true, false)
	await _combo("greataxe", PUNCH, 4)
	await _charge("axe_charge", PUNCH)
	_arm(&"machado", &"crownsplitter")
	await _combo("axes", WeaponHands.BLOCK_ACTION, 3)
	_arm(&"maca")
	await _combo("mace", PUNCH, 4)
	_arm(&"maca", &"foremans_maul")
	await _combo("maces", WeaponHands.BLOCK_ACTION, 3)
	_arm(&"foremans_maul")
	_hands._set_grip(true, false)
	await _combo("maul", PUNCH, 4)
	await _charge("maul_charge", PUNCH)
	_arm(&"tuskbreaker")
	await _combo("club", PUNCH, 4)
	await _clear()
	await _arrows()


func _arm(main: StringName, off: StringName = &"") -> void:
	_hands.set_armed(false)
	for slot in [ItemCatalog.Slot.OFF_HAND, ItemCatalog.Slot.MAIN_HAND]:
		_inventory.unequip(_inventory.equipped_in(slot), slot)
	_inventory.add_item(main, 1)
	_inventory.equip(main)
	if off != &"":
		_inventory.add_item(off, 1)
		_inventory.equip(off, ItemCatalog.Slot.OFF_HAND)
	_hands.set_armed(true)


func _combo(label: String, action: StringName, size: int, contact := false) -> void:
	var actions: Array[StringName] = []
	actions.resize(size)
	actions.fill(action)
	await _sequence(label, actions, contact)


func _charge(label: String, action: StringName) -> void:
	_take = label
	_count = 0
	await _clear()
	_player.global_position = _home
	_player.velocity = Vector3.ZERO
	_player._model.rotation.y = 0.0
	_side.make_current()
	await _wait(0.55)
	_first = _frame()
	await _wait(0.32)
	_send_action(action, true)
	await _wait(0.75)
	_send_action(action, false)
	await _wait(1.85)
	if _count != 1 or not FighterMoves.HEAVY_MOVES.has(_fighter.current_move()):
		_failed = true
		push_error("Missing charged strike in %s" % label)
	print("CUES %s %d %d" % [label, _first, _frame()])


func _process(_delta: float) -> void:
	if _player == null or not _side.current:
		return
	var center := _player.global_position + AHEAD * 0.5 + Vector3.UP * 1.08
	var eye := Vector3(-3.8, 0.62, -1.8)
	if _take in ["scissors", "maces", "left", "axes", "spears", "dagger_charge"]:
		eye = Vector3(2.15, 0.48, 3.1)
	_side.look_at_from_position(center + eye, center)
	_side.fov = 44.0


func _arrows() -> void:
	_hands.set_armed(false)
	var bow: BowSpell = _player.get_node("BowSpell")
	var combat: PlayerCombat = _player.get_node("PlayerCombat")
	var vitals: Vitals = _player.get_node("Vitals")
	combat.attributes.set_level(HeroAttributes.Stat.INTELLIGENCE, 21, vitals)
	vitals.refill()
	_player.get_node("QuickCast").cast_struck.connect(_shot)
	_take = "bow"
	_count = 0
	bow.take_out()
	await _wait(1.6)
	_first = _frame()
	for shot in QuickSpell.CHAIN:
		await _tap(PUNCH)
		await _wait(0.62)
	await _wait(0.8)
	for level in range(2, bow.level_count() + 1):
		vitals.refill()
		_send_action(PUNCH, true)
		await _wait(bow.numbers.at(level).charge_seconds + 0.4)
		_send_action(PUNCH, false)
		await _wait(1.9)
	print("CUES bow %d %d" % [_first, _frame()])
	if _count != 6:
		_failed = true


func _shot(spell: QuickSpell) -> void:
	var bow := spell as BowSpell
	_count += 1
	print("STRIKE bow %s %d" % [bow._dance.gesture.clip, _frame() - _first])
