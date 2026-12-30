class_name CampHouse
extends Node3D
## The house the leader of a bandit camp keeps locked: the lodge of a camp, the hall of the fort. It
## opens with the key he carries (the owner, 23/12: "lá deve ser possível abrir ao pegar uma chave
## com o líder dos bandidos naquele acampamento"): when he falls the key goes to the hero's bag
## (item camp_key), and the lock takes it. The key of another camp does not turn here. Inside is the
## chest with the best of what the band took. The walls are the camp's own (WildsOutlawParts); this
## node stands on them with what moves: the leaves, the lock, the chest and the lamp. If a spell
## brings the house down the leaves go with it, and the lock is left on the chest. "Restore world"
## locks it all again. What the chest holds is Claude's number, the owner did not pick it.

const KEY: StringName = &"camp_key"
const DOOR: PackedScene = preload("res://art/outlaw_camp/camp_door.gltf")
## By part: the hinges of the leaves (the second one, mirrored), how tall the leaves are against
## the model, the lock, the chest, the lamp and what the chest holds. Metres from the foot of the
## house, front toward +Z.
const PLAN_BY_PART: Dictionary[int, Dictionary] = {
	WildsOutlawParts.Part.LODGE:
	{
		"hinges": [Vector3(-2.75, 0.03, 1.1)],
		"stretch": 1.0,
		"lock": Vector3(-1.8, 0.0, 1.9),
		"chest": Vector3(-1.4, 0.05, -1.6),
		"lamp": Vector3(-1.6, 1.9, 0.0),
		"glow": 4.5,
		"energy": 1.6,
		"coins": 120,
		"tier": 3,
		"loot": {&"health_potion": 2, &"stamina_potion": 1, &"mana_crystal": 1},
	},
	WildsOutlawParts.Part.FORT_HALL:
	{
		"hinges": [Vector3(-1.11, 1.01, 4.02), Vector3(1.11, 1.01, 4.02)],
		"stretch": 1.08,
		"lock": Vector3(0.0, 1.0, 4.9),
		"chest": Vector3(0.6, 1.05, -3.1),
		"lamp": Vector3(0.0, 4.0, 0.0),
		"glow": 12.0,
		"energy": 4.0,
		"coins": 350,
		"tier": 4,
		"loot": {&"health_potion": 4, &"stamina_potion": 3, &"mana_crystal": 3},
	},
}
const LEAF: Vector3 = Vector3(1.1, 2.1, 0.12)
const OPEN_DEGREES: float = 96.0
const OPEN_SECONDS: float = 1.1
const SEEN_FROM: float = 380.0
const LOCK_REACH: float = 1.5
const PROMPT: String = "Unlock with the leader's key"
const REFUSAL: String = "Locked. The leader of this camp carries the key"
const REFUSAL_SECONDS: float = 2.5
const LAMP_COLOR: Color = Color(1.0, 0.72, 0.42)
const LAMP_SEEN_FROM: float = 45.0
const SAME_SPOT: float = 0.5

var place: WildsPlace
var part: int
var lock: DungeonSwitch
var chest: DungeonChest

var _leaves: Array[StaticBody3D] = []
var _lamp: OmniLight3D = OmniLight3D.new()
var _is_leader_down: bool = false
var _motion: Tween


## The house of the camp, or null if it has none. `height_at` gives the ground at (x, z).
static func make(camp: WildsPlace, height_at: Callable) -> CampHouse:
	for piece: Array in camp.layout.pieces:
		if PLAN_BY_PART.has(piece[0]):
			var house: CampHouse = CampHouse.new()
			var spot: Vector2 = piece[1]

			house.name = "CampHouse%d" % camp.id
			house.place = camp
			house.part = piece[0]
			house.position = Vector3(spot.x, height_at.call(spot.x, spot.y) + piece[4], spot.y)
			house.rotation.y = piece[2]
			house._furnish(PLAN_BY_PART[piece[0]])

			return house

	return null


func _ready() -> void:
	add_to_group(Destruction.RESTORABLE_GROUP)


func is_open() -> bool:
	return lock.is_used


## The leader of a camp fell: if this is his, the key goes to the hero, once, while the lock is
## still shut (again if he no longer has it).
func take_the_key(site: CreatureRings.Site) -> void:
	var is_his: bool = place.clear().has_point(Vector2(site.spot.x, site.spot.z))
	var has_it: bool = _is_leader_down and _bag() != null and _bag().count_of(KEY) > 0

	if not is_his or is_open() or has_it:
		return

	_is_leader_down = true

	if _bag() != null:
		_bag().pick_up(KEY, 1)


## A part of a camp came down (WildsCampBreakables.felled).
func fall(fallen: int, placed: Transform3D) -> void:
	if fallen != part or placed.origin.distance_to(global_position) > SAME_SPOT:
		return

	_stop()
	_leaves.map(_set_standing.bind(false))
	_lamp.visible = false
	chest.position.y = 0.0

	if not is_open():
		lock.position = chest.position


func restore() -> void:
	var plan: Dictionary = PLAN_BY_PART[part]

	_stop()
	_is_leader_down = false
	_lamp.visible = true
	lock.position = plan["lock"]
	chest.position = plan["chest"]
	chest.switch.set_deferred(&"monitoring", false)
	lock.reset()

	for leaf in _leaves:
		leaf.rotation.y = 0.0
		_set_standing(leaf, true)


func _furnish(plan: Dictionary) -> void:
	for hinge: Vector3 in plan["hinges"]:
		_leaves.append(_make_leaf(hinge, -1.0 if _leaves.size() == 1 else 1.0, plan["stretch"]))
		add_child(_leaves.back())

	lock = DungeonSwitch.make(PROMPT, LOCK_REACH, 1.5)
	lock.position = plan["lock"]
	lock.used.connect(_try_the_key)
	add_child(lock)
	chest = DungeonChest.make(DungeonKit.of(DungeonKit.CASTLE))
	chest.position = plan["chest"]
	chest.coins = plan["coins"]
	chest.loot = _loot_of(plan)
	# Shut until the lock opens: its reach goes through the wall.
	chest.switch.monitoring = false
	add_child(chest)
	_lamp.position = plan["lamp"]
	_lamp.light_color = LAMP_COLOR
	_lamp.omni_range = plan["glow"]
	_lamp.light_energy = plan["energy"]
	_lamp.distance_fade_enabled = true
	_lamp.distance_fade_begin = LAMP_SEEN_FROM
	add_child(_lamp)


## The same for the same camp: the supplies and one piece of gear with the stars of the plan.
func _loot_of(plan: Dictionary) -> Dictionary[StringName, int]:
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	var kinds: Array[StringName] = GearRoll.wearable_kinds()
	var loot: Dictionary[StringName, int] = {}
	var gear: StringName

	random.seed = hash(place.center)
	loot.assign(plan["loot"])
	gear = kinds[random.randi_range(0, kinds.size() - 1)]
	loot[GearRoll.rolled(gear, plan["tier"], random.randf())] = 1

	return loot


## A leaf that turns on its hinge: along +X, or toward -X as the mirror of the first (`side` -1).
static func _make_leaf(hinge: Vector3, side: float, stretch: float) -> StaticBody3D:
	var leaf: StaticBody3D = StaticBody3D.new()
	var model: Node = DOOR.instantiate()
	var shown: MeshInstance3D = MeshInstance3D.new()
	var solid: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()

	shown.mesh = (model.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
	shown.scale = Vector3(side, stretch, 1.0)
	shown.visibility_range_end = SEEN_FROM
	model.free()
	box.size = LEAF * Vector3(1.0, stretch, 1.0)
	solid.shape = box
	solid.position = Vector3(LEAF.x * side, LEAF.y * stretch, 0.0) * 0.5
	leaf.position = hinge
	leaf.set_meta(&"side", side)
	leaf.add_child(shown)
	leaf.add_child(solid)

	return leaf


func _try_the_key() -> void:
	if not _is_leader_down or _bag() == null or _bag().count_of(KEY) == 0:
		lock.refuse(REFUSAL, REFUSAL_SECONDS)

		return

	_bag().remove_item(KEY, 1)
	chest.switch.set_deferred(&"monitoring", true)
	_stop()
	_motion = create_tween().set_parallel()

	for leaf in _leaves:
		var angle: float = deg_to_rad(OPEN_DEGREES) * leaf.get_meta(&"side")

		_motion.tween_property(leaf, "rotation:y", angle, OPEN_SECONDS).set_trans(Tween.TRANS_CUBIC)


func _stop() -> void:
	if _motion != null:
		_motion.kill()


func _bag() -> Inventory:
	return get_tree().get_first_node_in_group(Inventory.GROUP) as Inventory


static func _set_standing(leaf: StaticBody3D, is_standing: bool) -> void:
	leaf.visible = is_standing
	(leaf.get_child(1) as CollisionShape3D).set_deferred(&"disabled", not is_standing)
