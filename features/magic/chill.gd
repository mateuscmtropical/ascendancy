class_name Chill
extends Node
## The cold on a creature: it lives slower (Creature.life_pace: its steps, its warnings and its
## blows) and its clips with it, under a thin skin of frost, until it thaws. A new touch starts the
## time again.

const NODE: StringName = &"Chill"
const SKIN: Shader = preload("res://art/shaders/frost_skin.gdshader")
const THAW_SECONDS: float = 0.5

static var _skin_material: ShaderMaterial

var _creature: Creature
var _pace: float = 1.0
var _seconds_left: float = 0.0
var _whole_seconds: float = 1.0
## The speed the clips would have with no cold, and the one left on them.
var _clip_speed: float = 1.0
var _slowed_speed: float = -1.0


static func take(creature: Creature, pace: float, seconds: float) -> Chill:
	var cold: Chill = of(creature)

	if cold == null:
		cold = Chill.new()
		cold.name = NODE
		cold._creature = creature
		creature.add_child(cold)

	cold._pace = pace
	cold._whole_seconds = seconds
	cold._seconds_left = seconds
	creature.life_pace = pace

	return cold


static func of(creature: Creature) -> Chill:
	return creature.get_node_or_null(NodePath(NODE)) as Chill


func seconds_left() -> float:
	return _seconds_left


## The skin every chilled creature wears: one material.
static func skin() -> ShaderMaterial:
	if _skin_material == null:
		_skin_material = ShaderMaterial.new()
		_skin_material.shader = SKIN

	return _skin_material


## Runs after the creature (its child), which sets the pace of its clips every step.
func _physics_process(delta: float) -> void:
	if HitFreeze.is_held(_creature):
		return

	_seconds_left -= delta

	if _seconds_left <= 0.0 or _creature.vitals.is_dead():
		_thaw()

		return

	# Thaws little by little: back to the usual pace with no jerk.
	_creature.life_pace = lerpf(1.0, _pace, clampf(_seconds_left / THAW_SECONDS, 0.0, 1.0))
	_slow_clips(_creature.life_pace)
	_wear(skin())


func _thaw() -> void:
	_creature.life_pace = 1.0
	_slow_clips(1.0)
	_wear(null)
	name = &"Thawed"
	queue_free()


func _slow_clips(share: float) -> void:
	var player: AnimationPlayer = _creature.pose_player()

	if player == null:
		return

	if not is_equal_approx(player.speed_scale, _slowed_speed):
		_clip_speed = player.speed_scale

	_slowed_speed = _clip_speed * share
	player.speed_scale = _slowed_speed


## The white of a blow and its mark come first: the frost only goes where nothing is.
func _wear(material: Material) -> void:
	for mesh: GeometryInstance3D in _creature._body._meshes:
		var is_free: bool = mesh.material_overlay == null or mesh.material_overlay == _skin_material

		if is_free and mesh.material_overlay != material:
			mesh.material_overlay = material
