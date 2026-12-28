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
const ENERGY: Array[float] = [5.0, 7.0, 10.0, 16.0]

var _author: Node3D
var _victim: Creature
var _left: int = PULSES
var _until_tick: float = PERIOD
var _energy: float = 0.0
var _fire: BlackFire = BlackFire.new(BlackFire.Kind.BURN)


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

	burn._author = author
	burn._energy = ENERGY[stroke]
	burn._left = PULSES
	burn._fire.stoke(1.0)

	return burn


func live_caster() -> Node3D:
	return _author if is_instance_valid(_author) else null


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


func _physics_process(delta: float) -> void:
	if _victim.vitals.is_dead() or live_caster() == null:
		queue_free()
		return

	position = _victim._body.position
	_lie(delta)
	_fire.clear_of(_victim._body.global_position, WINDOW)
	_until_tick -= delta

	if _left == 1:
		_fire.stoke(clampf(_until_tick / PERIOD, 0.0, 1.0))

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
