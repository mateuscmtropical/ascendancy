class_name BlackSkin
extends Node
## Who draws Eclipse is turned: ink runs over him from where his hands met and closes on him, a
## white light cuts him out of it and his eyes burn (black_skin.gdshader). It is laid over his body,
## clothes and what he carries, whoever he is, and gives them back when the sword goes.

const LOOK: Shader = preload("res://art/shaders/black_skin.gdshader")
const EYES: String = "Eyes"
## How far the ink has to run to have covered him (m).
const WHOLE: float = 2.6

var _ink: ShaderMaterial = _dye(0.0)
var _eyes: ShaderMaterial = _dye(1.0)
var _worn: Array[GeometryInstance3D] = []


static func _dye(burning: float) -> ShaderMaterial:
	var dye: ShaderMaterial = ShaderMaterial.new()

	dye.shader = LOOK
	dye.set_shader_parameter(&"noise", BlackFire.NOISE)
	dye.set_shader_parameter(&"burning", burning)

	return dye


## Goes over the body and what hangs from it. Again when either changes.
func wear(skeleton: Skeleton3D) -> void:
	take_off()

	for part: MeshInstance3D in skeleton.find_children("*", "MeshInstance3D", true, false):
		if part.material_overlay != null or part is PowerWisps:
			continue

		part.material_overlay = _eyes if part.name.begins_with(EYES) else _ink
		_worn.append(part)


func take_off() -> void:
	for part in _worn:
		if is_instance_valid(part) and part.material_overlay in [_ink, _eyes]:
			part.material_overlay = null

	_worn.clear()


## share: 0 is himself, 1 is all ink. from: where it runs from, in the world.
func spread(share: float, from: Vector3) -> void:
	for dye: ShaderMaterial in [_ink, _eyes]:
		dye.set_shader_parameter(&"reached", share * WHOLE - 0.1)
		dye.set_shader_parameter(&"heart", from)


func _exit_tree() -> void:
	take_off()
