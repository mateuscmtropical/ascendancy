class_name LockDot
extends MeshInstance3D
## The one sign of the locked target (owner, 13/12: a white dot on the chest, as in Elden Ring):
## a small white disc in a dark ring at the chest of the target, the same size on screen at any
## distance and drawn over everything (lock_dot.gdshader). Several animals with the same green
## crystal could not tell which one was locked; the crystal no longer changes when locked.

## Chest height, as a share of the body's height (CreatureBody.height).
const CHEST_SHARE: float = 0.55
const SHADER: Shader = preload("res://features/player/lock_dot.gdshader")


func _init() -> void:
	var quad: QuadMesh = QuadMesh.new()
	var material: ShaderMaterial = ShaderMaterial.new()

	material.shader = SHADER
	quad.material = material
	mesh = quad
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	top_level = true
	visible = false


## On the chest of body (lifted with it in a leap: the dot stayed on the ground under the jumping
## wolf), or hidden with null.
func follow(body: CreatureBody) -> void:
	visible = body != null

	if body != null:
		global_position = (
			body.global_transform
			* (body.lift_offset() + Vector3(0.0, body.height() * CHEST_SHARE, 0.0))
		)
