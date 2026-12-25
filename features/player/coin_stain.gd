class_name CoinStain
extends Node3D
## The coins the hero dropped where he fell, as the runes in Elden Ring: a small gold glow on the
## ground that gives them back when he walks into it. Falling again before that leaves a new
## stain and the old one is gone with its coins (PlayerCombat keeps only the last). The fallen body
## itself does not pick them up (PlayerCombat.is_fallen).

## The share of the coins that stays on the ground at a fall (Elden Ring leaves all the runes) and
## how close the hero has to come to take them back, in metres. Claude's numbers, based on Elden
## Ring; the owner did not pick them.
const DROPPED_COIN_SHARE: float = 1.0
const PICK_RADIUS: float = 1.5
const GOLD: Color = Color(1.0, 0.82, 0.4)
const GLOW_HEIGHT: float = 0.35
const GLOW_RADIUS: float = 0.12
const LIGHT_ENERGY: float = 1.2
const LIGHT_RANGE: float = 3.0
## The glow bobs this many metres up and down every BOB_SECONDS.
const BOB_HEIGHT: float = 0.08
const BOB_SECONDS: float = 1.6

var coins: int = 0
var body: Node3D

var _glow: MeshInstance3D = MeshInstance3D.new()


## At a fall: takes DROPPED_COIN_SHARE of the coins of fallen_body and leaves them on the ground
## where it lies; old_stain, not taken back, is gone with its coins. Null if there was nothing.
## old_stain has no type on purpose: taken back, it is already freed, and a typed argument refuses
## a freed object and stopped the fall halfway (the hero never got up).
static func drop_at_fall(fallen_body: Node3D, old_stain: Variant) -> CoinStain:
	var inventory: Inventory = fallen_body.get_node_or_null(^"Inventory") as Inventory
	var amount: int = floori(inventory.coins * DROPPED_COIN_SHARE) if inventory != null else 0

	if is_instance_valid(old_stain):
		old_stain.queue_free()

	if amount <= 0:
		return null

	inventory.add_coins(-amount)

	return lay(fallen_body, amount, fallen_body.global_position)


## Leaves amount coins of hero at a spot of the world.
static func lay(hero: Node3D, amount: int, at: Vector3) -> CoinStain:
	var stain: CoinStain = CoinStain.new()

	stain.coins = amount
	stain.body = hero
	hero.get_parent().add_child(stain)
	stain.global_position = at

	return stain


func _ready() -> void:
	var sphere: SphereMesh = SphereMesh.new()
	var material: StandardMaterial3D = StandardMaterial3D.new()
	var light: OmniLight3D = OmniLight3D.new()
	var bob: Tween = create_tween().set_loops().set_trans(Tween.TRANS_SINE)

	sphere.radius = GLOW_RADIUS
	sphere.height = GLOW_RADIUS * 2.0
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = GOLD
	sphere.material = material
	_glow.mesh = sphere
	_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_glow.position.y = GLOW_HEIGHT
	add_child(_glow)
	light.light_color = GOLD
	light.light_energy = LIGHT_ENERGY
	light.omni_range = LIGHT_RANGE
	light.position.y = GLOW_HEIGHT
	add_child(light)
	bob.tween_property(_glow, "position:y", GLOW_HEIGHT + BOB_HEIGHT, BOB_SECONDS * 0.5)
	bob.tween_property(_glow, "position:y", GLOW_HEIGHT, BOB_SECONDS * 0.5)


func _physics_process(_delta: float) -> void:
	if body == null or PlayerCombat.is_fallen(body):
		return

	if body.global_position.distance_to(global_position) > PICK_RADIUS:
		return

	var inventory: Inventory = body.get_node_or_null(^"Inventory") as Inventory

	if inventory != null:
		inventory.add_coins(coins)

	body = null
	queue_free()
