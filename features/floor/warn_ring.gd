class_name WarnRing
extends MeshInstance3D
## O aviso no chão de um golpe que vem de cima ou de um barril aceso: um anel do tamanho certo do
## estrago, que se enche até a hora dele. Quem está fora do anel não apanha.

const SHADER: Shader = preload("res://art/shaders/warn_ring.gdshader")
const LIFT: float = 0.07

static var _look: ShaderMaterial


## radius: até onde vai o estrago; seconds: quanto falta para ele.
static func lay(world: Node, spot: Vector3, radius: float, seconds: float) -> WarnRing:
	var ring: WarnRing = WarnRing.new()
	var plane: PlaneMesh = PlaneMesh.new()
	var filling: Tween

	if _look == null:
		_look = ShaderMaterial.new()
		_look.shader = SHADER

	plane.size = Vector2.ONE * radius * 2.0
	plane.material = _look
	ring.mesh = plane
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.top_level = true
	ring.position = spot + Vector3.UP * LIFT
	world.add_child(ring)
	filling = ring.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	filling.tween_method(ring._fill, 0.0, 1.0, seconds)
	filling.tween_callback(ring.queue_free)

	return ring


func _fill(share: float) -> void:
	set_instance_shader_parameter(&"progress", share)
