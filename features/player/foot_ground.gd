class_name FootGround
extends RefCounted
## What the planted feet stand on (Footwork): the world, or a surface that moves (a platform, Old
## Barrow's hull). Their places are kept on it and go with it.

var _surface: Node3D = null
var _was_at: Transform3D = Transform3D.IDENTITY


## Where it is now; a surface that is gone, where it was last.
func place() -> Transform3D:
	if is_instance_valid(_surface) and _surface.is_inside_tree():
		return _surface.global_transform

	return _was_at if _surface != null else Transform3D.IDENTITY


## Stands on surface from now on (null, the world; untyped, because one that was freed in this frame
## is no Node3D any more). Gives what turns a place on the one of before into the same place on this
## one.
func stand_on(surface: Variant) -> Transform3D:
	var live: Node3D = surface if is_instance_valid(surface) and surface.is_inside_tree() else null
	var before: Transform3D = place()

	_surface = live
	_was_at = live.global_transform if live != null else Transform3D.IDENTITY

	return _was_at.affine_inverse() * before
