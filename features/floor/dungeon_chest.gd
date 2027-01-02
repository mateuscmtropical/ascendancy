class_name DungeonChest
extends StaticBody3D
## O baú fora do caminho: abre uma vez só e põe o que guarda na bolsa do herói. O que ele dá é
## número do Claude, o dono não escolheu: poções, para chegar inteiro ao chefe. O "Restore world"
## (Destruction.restore_world) o fecha cheio de novo; o que o herói já pegou fica na bolsa. What the
## bag has no room for stays in the chest, which shuts and can be opened again for the rest, as in
## Zelda: Breath of the Wild.

signal opened

const GROUP: StringName = &"dungeon_chests"
const PROMPT: String = "Open the chest"
const REACH: float = 1.6
const LID_SPOT: Vector3 = Vector3(0.0, 0.5, -0.36)
const LID_ANGLE: float = -105.0
const OPEN_SECONDS: float = 0.9
## How long it stays open before it shuts on what did not fit. Number of Claude.
const REFUSED_SECONDS: float = 0.6
const COINS: String = "coins"
const OPEN_SOUND: AudioStream = preload("res://art/audio/hit_wood.tres")
const OPEN_LOUDNESS: float = 60.0
const OPEN_PITCH: float = 0.85
const LOOT: Dictionary[StringName, int] = {&"health_potion": 3, &"stamina_potion": 2}

var switch: DungeonSwitch
var loot: Dictionary[StringName, int] = LOOT
var coins: int = 0
## Which chest this is on the disk (HeroKeeper); empty: where it stands in the world.
var key: String = ""

var _lid: MeshInstance3D = MeshInstance3D.new()
var _motion: Tween
## What was already taken out of it.
var _taken: Dictionary[StringName, bool] = {}
var _are_coins_taken: bool = false


static func make(kit: DungeonKit) -> DungeonChest:
	var chest: DungeonChest = DungeonChest.new()
	var base: MeshInstance3D = MeshInstance3D.new()

	chest.name = "Chest"
	base.mesh = kit.mesh_of("chest")
	chest._lid.mesh = kit.mesh_of("chest_lid")
	chest._lid.position = LID_SPOT
	chest.add_child(base)
	chest.add_child(chest._lid)
	DungeonGate.add_solids(chest, kit.shapes_of("chest"))
	chest.switch = DungeonSwitch.make(PROMPT, REACH, 1.3)
	chest.switch.used.connect(chest._open)
	chest.add_child(chest.switch)
	chest.add_to_group(Destruction.RESTORABLE_GROUP)

	return chest


func _ready() -> void:
	add_to_group(GROUP)
	# Whoever raised it may still be putting it in its place.
	ask_keeper.call_deferred()


func is_open() -> bool:
	return switch.is_used


## What was already taken out of it, by name.
func taken() -> Array:
	var names: Array = _taken.keys().map(func(item: StringName) -> String: return String(item))

	return names + ([COINS] if _are_coins_taken else [])


## Emptied in another session.
func recall(names: Array) -> void:
	# Baús de acampamentos antigos anotavam a raridade sorteada no id.
	for saved in names:
		if saved is String or saved is StringName:
			var item := GearRoll.canonical(saved)
			if loot.has(item):
				_taken[item] = true

	_are_coins_taken = COINS in names

	if _taken.has_all(loot.keys()):
		switch.hush()
		_lid.rotation_degrees.x = LID_ANGLE


func ask_keeper() -> void:
	if not is_inside_tree():
		return

	if key.is_empty():
		key = "%d_%d" % [roundi(global_position.x), roundi(global_position.z)]

	get_tree().call_group(HeroKeeper.GROUP, &"tell_chest", self)


func restore() -> void:
	if _motion != null:
		_motion.kill()

	_lid.rotation_degrees.x = 0.0
	_taken.clear()
	_are_coins_taken = false
	switch.reset()
	_tell_keeper()


func _open() -> void:
	_motion = create_tween()
	_turn_lid(LID_ANGLE)
	if is_inside_tree():
		Destruction.play_sound_at(OPEN_SOUND, global_position, OPEN_LOUDNESS, self).pitch_scale = (
			OPEN_PITCH
		)
	opened.emit()

	for hero in switch.get_overlapping_bodies():
		_give_to(hero.get_node_or_null(^"Inventory") as Inventory)

	if not _taken.has_all(loot.keys()):
		_motion.tween_interval(REFUSED_SECONDS)
		_turn_lid(0.0)
		_motion.tween_callback(switch.reset)


func _turn_lid(angle: float) -> void:
	_motion.tween_property(_lid, "rotation_degrees:x", angle, OPEN_SECONDS).set_trans(
		Tween.TRANS_BACK
	)


func _give_to(bag: Inventory) -> void:
	if bag == null:
		return

	for item in loot.keys().filter(func(held: StringName) -> bool: return not _taken.has(held)):
		if bag.can_take(item, loot[item]):
			_taken[item] = true

		# Refused, it only tells the player that the bag is full.
		bag.pick_up(item, loot[item])

	if coins > 0 and not _are_coins_taken:
		_are_coins_taken = true
		bag.add_coins(coins)

	_tell_keeper()


func _tell_keeper() -> void:
	if is_inside_tree():
		get_tree().call_group(HeroKeeper.GROUP, &"note_chest", self)
