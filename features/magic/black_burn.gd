class_name BlackBurn
extends Node3D
## One fire per creature. A new contact renews the duration, never the tick timer.
## Ticks go through the victim's usual defences, ward, phase boundaries and kill credit.

const NODE: StringName = &"BlackBurn"
const PERIOD: float = 0.5
const PULSES: int = 6
## How much of who burns is still seen through the fire in front.
const WINDOW: float = 0.35
## How high it burns on who lies, of what it does on who stands, and how fast it sinks (1/s).
const LOW: float = 0.4
const LOWERS: float = 2.2
## How high the limbs of who burns do.
const HEAT: float = 0.8
const LYING_HEAT: float = 0.32
const ENERGY: Array[float] = [5.0, 7.0, 10.0, 16.0]

var _author: Node3D
var _victim: Creature
var _left: int = PULSES
var _until_tick: float = PERIOD
var _energy: float = 0.0
var _fire: BlackFire = BlackFire.new(BlackFire.Kind.BURN)
## Who is built as a man burns limb by limb, as the hero does: it goes with every pose.
var _mantle: BlackMantle
var _heat: float = 1.0
var _low: float = 1.0


static func kindle(victim: Creature, author: Node3D, stroke: BlackFireHit.Stroke) -> BlackBurn:
	var burn: BlackBurn = victim.get_node_or_null(NodePath(NODE)) as BlackBurn

	if victim.vitals.is_dead():
		return null

	if burn == null:
		burn = BlackBurn.new()
		burn.name = NODE
		burn._victim = victim
		victim.add_child(burn)
		burn.add_child(burn._fire)
		burn._fire.resize(clampf(victim._body._top * victim.size / 1.7, 0.52, 2.2))
		burn._wrap()

	burn._author = author
	burn._energy = ENERGY[stroke]
	burn._left = PULSES
	burn._stoke(1.0)

	return burn


func live_caster() -> Node3D:
	return _author if is_instance_valid(_author) else null


func _wrap() -> void:
	var skeleton: Skeleton3D = _victim._body._head_skeleton

	if skeleton == null or skeleton.find_bone(BlackMantle.TO[0]) < 0:
		_fire.cling()

		return

	_mantle = BlackMantle.new(false, _victim.size)
	skeleton.add_child(_mantle)
	tree_exiting.connect(_mantle.queue_free)
	_fire.strip()
	skeleton.skeleton_updated.connect(_mantle.follow.bind(skeleton))


func _stoke(heat: float) -> void:
	_fire.stoke(heat)

	_heat = heat


## Who is thrown on the ground burns low, all along him.
func _lie(delta: float) -> void:
	var body: CreatureBody = _victim._body
	var is_down: bool = CreatureFlinch.is_down(body._animation_player)

	_fire.scale.y = move_toward(_fire.scale.y, LOW if is_down else 1.0, LOWERS * delta)

	if is_down and body._head_bone >= 0:
		var head: Vector3 = (
			body._head_skeleton.global_transform
			* body._head_skeleton.get_bone_global_pose(body._head_bone).origin
		)

		position += (_victim.to_local(head) - body.position).slide(Vector3.UP) * 0.5


## Where the body is on this very frame: it is dragged between two steps of the world.
func _process(delta: float) -> void:
	position = _victim._body.position

	if _mantle == null:
		_lie(delta)

		return

	var is_down: bool = CreatureFlinch.is_down(_victim._body._animation_player)

	_low = move_toward(_low, LYING_HEAT if is_down else HEAT, LOWERS * delta)
	_mantle.stoke(_heat * _low)


func _physics_process(delta: float) -> void:
	if _victim.vitals.is_dead() or live_caster() == null:
		queue_free()
		return

	_fire.clear_of(_victim._body.global_position, WINDOW)
	_until_tick -= delta

	if _left == 1:
		_stoke(clampf(_until_tick / PERIOD, 0.0, 1.0))

	if _until_tick > 0.0:
		return

	_until_tick += PERIOD
	_left -= 1
	var point: Vector3 = _victim.global_position + Vector3.UP * _victim.body_size().y * 0.5
	var tick: Impact = Impact.new(point, Vector3.UP, _victim.body_size().y, _energy)

	tick.is_spell = true
	_victim.take_world_impact(tick, self)

	if _left <= 0:
		name = &"Extinguished"
		queue_free()
