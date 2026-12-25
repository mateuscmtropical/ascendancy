class_name TollRing
extends MeshInstance3D
## O som de uma badalada (GreatBell) correndo pelo chão: um véu de luz que abre em volta e some. Só
## a vista; não fere ninguém, e por isso não se parece com a WaveRing. Números do Claude.

const SHADER: Shader = preload("res://art/shaders/toll_ring.gdshader")
const SECONDS: float = 1.15
const HEIGHT: float = 1.3

static var _veil: CylinderMesh


static func spread(world: Node, spot: Vector3, from: float, reach: float) -> TollRing:
	var ring: TollRing = TollRing.new()
	var run: Tween

	if _veil == null:
		_veil = _make_veil()

	ring.mesh = _veil
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.top_level = true
	ring.position = spot + Vector3.UP * HEIGHT * 0.5
	ring.scale = Vector3(from, HEIGHT, from)
	world.add_child(ring)
	run = ring.create_tween().set_parallel()
	run.tween_property(ring, "scale", Vector3(reach, HEIGHT, reach), SECONDS).set_trans(
		Tween.TRANS_SINE
	)
	run.tween_method(ring._fade, 1.0, 0.0, SECONDS)
	run.chain().tween_callback(ring.queue_free)

	return ring


func _fade(left: float) -> void:
	set_instance_shader_parameter(&"fade", left)


static func _make_veil() -> CylinderMesh:
	var veil: CylinderMesh = CylinderMesh.new()
	var look: ShaderMaterial = ShaderMaterial.new()

	look.shader = SHADER
	veil.top_radius = 1.0
	veil.bottom_radius = 1.0
	veil.height = 1.0
	veil.radial_segments = 64
	veil.rings = 0
	veil.cap_top = false
	veil.cap_bottom = false
	veil.material = look

	return veil
