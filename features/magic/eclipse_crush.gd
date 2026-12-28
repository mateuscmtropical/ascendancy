class_name EclipseCrush
extends Node3D
## Where the last blow of the sword of black fire goes into the ground: it cracks with white light
## (eclipse_crush.gdshader), a ring of black fire runs out of it and what it leaves goes on burning
## a while.

const LOOK: Shader = preload("res://art/shaders/eclipse_crush.gdshader")
## How far it goes (m), for how long the ring runs, and for how long the ground burns (s).
const REACH: float = 3.6
const RUN: float = 0.42
const BURNS: float = 1.7
const FIRES: int = 7

static var _sheet: PlaneMesh

var _ground: MeshInstance3D = MeshInstance3D.new()
var _fires: Array[BlackFire] = []
var _seconds: float = 0.0


func _init() -> void:
	if _sheet == null:
		var paint: ShaderMaterial = ShaderMaterial.new()

		paint.shader = LOOK
		paint.set_shader_parameter(&"noise", BlackFire.NOISE)
		paint.set_shader_parameter(&"fire", BlackFire.FIRE)
		_sheet = PlaneMesh.new()
		_sheet.size = Vector2.ONE * REACH * 2.0
		_sheet.material = paint

	_ground.mesh = _sheet
	_ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ground.position.y = 0.04
	add_child(_ground)


static func open(spell: Node3D, point: Vector3, who: Node3D) -> void:
	var crush: EclipseCrush = EclipseCrush.new()

	crush.top_level = true
	spell.add_child(crush)
	crush.global_position = point
	BlackFire.burst(spell, point + Vector3.UP * 0.2, 2.1, who)

	for index in FIRES:
		var away: Vector3 = Vector3.BACK.rotated(Vector3.UP, TAU * index / FIRES + 0.4)
		var fire: BlackFire = BlackFire.new(BlackFire.Kind.GROUND)

		crush.add_child(fire)
		fire.position = away * lerpf(0.6, 1.9, fposmod(index * 0.618, 1.0))
		fire.resize(0.7)
		crush._fires.append(fire)


func _process(delta: float) -> void:
	_seconds += delta
	_ground.set_instance_shader_parameter(&"run", _seconds / RUN)
	_ground.set_instance_shader_parameter(&"gone", clampf(_seconds / BURNS, 0.0, 1.0))

	for index in _fires.size():
		var away: float = _fires[index].position.length() / REACH

		_fires[index].stoke(
			(
				smoothstep(away * RUN, away * RUN + 0.1, _seconds)
				* smoothstep(BURNS, BURNS * 0.4, _seconds)
			)
		)

	if _seconds > BURNS + 0.9:
		queue_free()
