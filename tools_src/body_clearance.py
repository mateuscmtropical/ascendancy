"""The trunk as the sword rig sees it, so that no hand, forearm or hilt is posed inside the body (the owner, on the
two-handed hold: "as posições não podem entrar no personagem"; measured then, both hands of the rest pose sat 17 cm
inside the belly). Each trunk bone carries the slice of skin weighted to it, read once from the character's meshes
in the rest pose: an ellipse across the bone, from the lowest to the highest vertex along it. A point inside a
slice is pushed out through the ellipse's rim, away from its centre."""

import math

from mathutils import Vector

# trunk bone: the next bone up, which gives the way the slice runs
TRUNK = {"pelvis": "spine_01", "spine_01": "spine_02", "spine_02": "spine_03", "spine_03": "neck_01"}
# what the blade must also stay out of (only measured, never pushed): the neck and head and both thighs; None runs the
# slice along the bone itself
HEAD_AND_THIGHS = {"neck_01": "Head", "Head": None, "thigh_l": "calf_l", "thigh_r": "calf_r"}
# a slice thins out to nothing this far past its ends, so a hand going above the shoulders or below the hips never
# meets a step
FADE = 0.08


class Slice:
    def __init__(self, armature, bone: str, points: list, toward: str | None) -> None:
        rest = armature.data.bones[bone].matrix_local
        local = [rest.inverted() @ point for point in points]
        end = armature.data.bones[toward].head_local if toward else armature.data.bones[bone].tail_local

        self.bone = bone
        self.along = (rest.inverted() @ end).normalized()
        # the ellipse lies as the body does: one axis from side to side, the other from back to front
        sideways = rest.inverted().to_3x3() @ Vector((1.0, 0.0, 0.0))
        self.across = (sideways - self.along * sideways.dot(self.along)).normalized()
        self.other = self.along.cross(self.across)
        self.ends = self.span(local, self.along)
        spans = [self.span(local, axis) for axis in (self.across, self.other)]
        self.centre = [(low + high) / 2.0 for low, high in spans]
        self.reach = [(high - low) / 2.0 for low, high in spans]

    @staticmethod
    def span(points: list, axis: Vector) -> tuple:
        along = [point.dot(axis) for point in points]

        return min(along), max(along)

    def push_out(self, bone_now, point: Vector, radius: float) -> Vector:
        """How far to move the point (in the armature's space) for a ball of `radius` round it to clear the slice."""
        local = bone_now.inverted() @ point
        height = local.dot(self.along)
        share = 1.0 - max(self.ends[0] - height, height - self.ends[1], 0.0) / FADE

        if share <= 0.0:
            return Vector()

        share = share * share * (3.0 - 2.0 * share)
        off = [local.dot(axis) - centre for axis, centre in zip((self.across, self.other), self.centre)]
        inside = math.hypot(*(offset / ((reach + radius) * share) for offset, reach in zip(off, self.reach)))

        if inside >= 1.0:
            return Vector()

        # a point on the centre itself has no way out of its own: it leaves along the second axis
        grow = 1.0 / max(inside, 1e-3) - 1.0
        out = self.across * off[0] * grow + self.other * (off[1] if inside > 1e-3 else 1e-3) * grow

        return bone_now.to_3x3().normalized() @ out


class Trunk:
    def __init__(self, armature, parts: dict = TRUNK) -> None:
        to_armature = armature.matrix_world.inverted()
        points = {bone: [] for bone in parts}

        for mesh in (item for item in armature.children_recursive if item.type == "MESH"):
            names = {group.index: group.name for group in mesh.vertex_groups}
            place = to_armature @ mesh.matrix_world
            heaviest = ((vertex, max(vertex.groups, key=lambda item: item.weight, default=None)) for vertex in mesh.data.vertices)
            owned = ((vertex, names[group.group]) for vertex, group in heaviest if group is not None)

            for vertex, bone in owned:
                points.get(bone, []).append(place @ vertex.co)

        self.slices = [Slice(armature, bone, own, parts[bone]) for bone, own in points.items() if own]

    def push_out(self, world: dict, point: Vector, radius: float) -> Vector:
        """The longest push any slice asks for; nothing when the point is clear of the trunk."""
        pushes = [piece.push_out(world[piece.bone], point, radius) for piece in self.slices]

        return max(pushes, key=lambda push: push.length, default=Vector())
