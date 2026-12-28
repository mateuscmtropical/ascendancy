class_name BlackSkin
extends Node
## Who draws Eclipse is turned: ink runs over him from where his hands met and closes on him, a
## white light cuts him out of it and his eyes burn (black_skin.gdshader). It is laid over his body,
## and clothes, whoever he is, swallows what he carries, and gives it all back when the sword goes.

const LOOK: Shader = preload("res://art/shaders/black_skin.gdshader")
const EYES: String = "Eyes"
## How far the ink has to run to have covered him (m).
const WHOLE: float = 2.6
## From this share on what he carries is gone in it.
const CLOSED: float = 0.6

var _ink: ShaderMaterial = _dye(0.0)
var _eyes: ShaderMaterial = _dye(1.0)
var _worn: Array[GeometryInstance3D] = []
## What he carries, which the ink swallows: [part, whether it was in sight].
var _swallowed: Array[Array] = []
var _skeleton: Skeleton3D
var _is_closed: bool = false


static func _dye(burning: float) -> ShaderMaterial:
	var dye: ShaderMaterial = ShaderMaterial.new()

	dye.shader = LOOK
	dye.set_shader_parameter(&"noise", BlackFire.NOISE)
	dye.set_shader_parameter(&"burning", burning)

	return dye


## Goes over the body and what hangs from it. Again when either changes.
func wear(skeleton: Skeleton3D) -> void:
	take_off()
	_skeleton = skeleton

	for part: MeshInstance3D in skeleton.find_children("*", "MeshInstance3D", true, false):
		if part.material_overlay != null or part is PowerWisps:
			continue

		part.material_overlay = _eyes if part.name.begins_with(EYES) else _ink
		_worn.append(part)

		if part.get_parent() != skeleton:
			_swallowed.append([part, part.visible])

	_close(_is_closed)


func take_off() -> void:
	for part in _worn:
		if is_instance_valid(part) and part.material_overlay in [_ink, _eyes]:
			part.material_overlay = null

	_close(false)
	_swallowed.clear()
	_worn.clear()


## share: 0 is himself, 1 is all ink. from: where it runs from, in the world.
func spread(share: float, from: Vector3) -> void:
	for dye: ShaderMaterial in [_ink, _eyes]:
		dye.set_shader_parameter(&"reached", share * WHOLE - 0.1)
		dye.set_shader_parameter(&"heart", from)

	if _is_closed != (share > CLOSED):
		_is_closed = share > CLOSED
		# The weapons were put away since: what hangs from him now is what is swallowed.
		wear(_skeleton)


## Sheath, sword and shield are not seen while he is all ink.
func _close(is_closed: bool) -> void:
	for carried in _swallowed:
		if is_instance_valid(carried[0]):
			(carried[0] as GeometryInstance3D).visible = carried[1] and not is_closed


func _exit_tree() -> void:
	take_off()
