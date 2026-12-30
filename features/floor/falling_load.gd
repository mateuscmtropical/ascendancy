class_name FallingLoad
extends Node3D
## Uma pilha de pedras que os goblins escoraram numa torre de paus. Golpe pesado do chefe no chão ao
## pé dela, estouro de barril ou dois golpes do herói a derrubam: a torre range, o anel no chão diz
## onde cai, e as pedras esmagam quem ficou embaixo. Chefe debaixo dela perde a postura: trazer o
## capataz para lá é o segundo jeito de vencê-lo. Volta com o "Restore world" e a cada recomeço da
## luta. Números do Claude.

signal fallen

const GROUP: StringName = &"falling_loads"
const LOAD_HEIGHT: float = 4.1
const RADIUS: float = 2.7
const ENERGY: float = 58.0
const CREAK_SECONDS: float = 0.75
const DROP_SECONDS: float = 0.42
## O golpe do chefe no chão a menos disto do pé dela a derruba.
const SLAM_REACH: float = 1.6
## Golpes do herói que ela aguenta.
const BLOWS: int = 2
const LEAST_ENERGY: float = 10.0
const HIT_REACH: float = 1.4
const CREAK: AudioStream = preload("res://art/audio/debris_wood.tres")
const CRASH: AudioStream = preload("res://art/audio/break_stone.tres")

var _tower: MeshInstance3D = MeshInstance3D.new()
var _load: MeshInstance3D = MeshInstance3D.new()
var _wreck: MeshInstance3D = MeshInstance3D.new()
var _solid: StaticBody3D = StaticBody3D.new()
var _rubble: StaticBody3D = StaticBody3D.new()
var _sound: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
var _blows: int = 0
var _has_fallen: bool = false
var _motion: Tween


static func make(kit: DungeonKit) -> FallingLoad:
	var pile: FallingLoad = FallingLoad.new()

	pile.name = "FallingLoad"
	pile._tower.mesh = kit.mesh_of("cradle")
	pile._load.mesh = kit.mesh_of("cradle_load")
	pile._wreck.mesh = kit.mesh_of("cradle_wreck")
	DungeonGate.add_solids(pile._solid, kit.shapes_of("cradle"))
	DungeonGate.add_solids(pile._rubble, kit.shapes_of("cradle_wreck"))

	for part: Node3D in [pile._tower, pile._load, pile._wreck, pile._solid, pile._rubble]:
		pile.add_child(part)

	pile._sound.bus = Destruction.SOUND_BUS
	pile._sound.unit_size = 10.0
	pile._sound.volume_db = 2.0
	pile.add_child(pile._sound)

	return pile


func _ready() -> void:
	add_to_group(GROUP)
	add_to_group(Destruction.WORLD_IMPACT_GROUP)
	add_to_group(Destruction.RESTORABLE_GROUP)
	restore()


func is_standing() -> bool:
	return not _has_fallen


func restore() -> void:
	if _motion != null:
		_motion.kill()

	_blows = 0
	_has_fallen = false
	_tower.visible = true
	_tower.rotation = Vector3.ZERO
	_load.visible = true
	_load.position = Vector3.UP * LOAD_HEIGHT
	_load.rotation = Vector3.ZERO
	_wreck.visible = false
	_solid.collision_layer = Destruction.WORLD_LAYER
	_rubble.collision_layer = 0


## Um golpe de chefe bateu no chão em point, ou um barril estourou ali.
func feel_slam(point: Vector3, reach: float) -> void:
	var away: Vector3 = (point - global_position) * Vector3(1, 0, 1)

	if away.length() <= maxf(reach, SLAM_REACH) and absf(point.y - global_position.y) < 4.0:
		topple()


func take_world_impact(impact: Impact, context: Node3D) -> void:
	var middle: Vector3 = global_position + Vector3.UP
	var near: Vector3 = impact.nearest_point_to(middle)

	if _has_fallen or impact.energy < LEAST_ENERGY or context == self:
		return

	if not BlowAuthor.of(context) is PlayerController:
		return

	if Vector2(near.x - middle.x, near.z - middle.z).length() > impact.radius + HIT_REACH:
		return

	_blows += 1
	_play(CREAK)
	_shiver()

	if _blows >= BLOWS:
		topple()


func topple() -> void:
	if _has_fallen:
		return

	_has_fallen = true
	_play(CREAK)
	WarnRing.lay(get_parent(), global_position, RADIUS, CREAK_SECONDS + DROP_SECONDS)
	_motion = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_motion.tween_property(_tower, "rotation:z", 0.09, CREAK_SECONDS).set_trans(Tween.TRANS_BOUNCE)
	_motion.parallel().tween_property(_load, "rotation:z", 0.22, CREAK_SECONDS)
	(
		_motion
		. tween_property(_load, "position:y", 0.35, DROP_SECONDS)
		. set_trans(Tween.TRANS_QUAD)
		. set_ease(Tween.EASE_IN)
	)
	_motion.tween_callback(_crush)


func _shiver() -> void:
	var shake: Tween = create_tween()

	for side in [0.03, -0.025, 0.012, 0.0]:
		shake.tween_property(_tower, "rotation:x", side, 0.05)


func _crush() -> void:
	_tower.visible = false
	_load.visible = false
	_wreck.visible = true
	_solid.collision_layer = 0
	_rubble.collision_layer = Destruction.WORLD_LAYER
	_play(CRASH)
	FallDust.burst(get_parent(), global_position, 3.4)
	Destruction.strike(Impact.new(global_position + Vector3.UP, Vector3.UP, RADIUS, ENERGY), self)
	Destruction.shake_cameras(global_position, ENERGY * 6.0, self)

	for one in get_tree().get_nodes_in_group(Destruction.WORLD_IMPACT_GROUP):
		var boss: Boss = one as Boss

		if boss != null and _is_under(boss):
			boss.break_posture()

	fallen.emit()


func _is_under(boss: Boss) -> bool:
	var away: Vector3 = (boss.global_position - global_position) * Vector3(1, 0, 1)

	return away.length() <= RADIUS + boss.body_size().x


func _play(sound: AudioStream) -> void:
	_sound.stream = sound
	_sound.play()
