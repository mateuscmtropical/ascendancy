class_name BlackFireHit
extends Impact
## Uncharged swings burn too. The released thrust goes through who takes it (entry) and the two
## released cuts part him along their plane (through).

enum Stroke { SWING, THRUST, CRESCENT, SUNDER }

const WIDTH: Array[float] = [0.79, 0.15, 4.3, 2.6]
const ROLL: Array[float] = [0.0, PI * 0.27, 0.0, PI * 0.5]
const HEIGHT: Array[float] = [0.97, 1.13, 0.86, 1.06]
## The farthest from his middle he is opened, of his height: a giant is not cut at the ankles.
const OFF_THE_MIDDLE: float = 0.12
## The bone in the middle of the trunk, whatever the skeleton calls it: he is opened there, as he
## stands at that moment.
const TRUNKS: Array[StringName] = [&"spine_02", &"spine", &"Torso"]
## How high the flesh is on who has no such bone, or not where he is seen: he crawls, hangs in the
## air or is a head under a cap (m, for size 1).
const FLESH: Dictionary[Creature.Species, float] = {
	Creature.Species.SLIME: 0.45,
	Creature.Species.LINKMITE: 0.4,
	Creature.Species.BRINEBELL: 1.45,
	Creature.Species.HOARSKULL: 1.65,
	Creature.Species.MURKCAP: 0.62,
}

var stroke: Stroke = Stroke.SWING


## The edge may only graze a capsule. Keep the offset, but inside the visible flesh.
func through(creature: Creature) -> Plane:
	var blade: Plane = blade_plane()
	var size: Vector2 = creature.body_size()
	var center: Vector3 = _middle(creature)
	var offset: float = blade.distance_to(center)
	var is_lying: bool = creature.species in CreatureShape.LYING_SPECIES
	var low: float = size.x * 0.2 if is_lying else size.y * OFF_THE_MIDDLE
	var high: float = size.x * 0.15 if is_lying else size.y * OFF_THE_MIDDLE

	if stroke == Stroke.CRESCENT:
		return Plane(
			blade.normal, center + Vector3.UP * clampf(-offset * blade.normal.y, -low, high)
		)

	return Plane(
		blade.normal, center - blade.normal * clampf(offset, -size.x * 0.48, size.x * 0.48)
	)


## Where it goes into him: on its own line, but never past the visible flesh.
func entry(creature: Creature) -> Vector3:
	var size: Vector2 = creature.body_size()
	var center: Vector3 = _middle(creature)
	var aside: Vector3 = (origin - center).slide(direction)
	var high: float = size.y * OFF_THE_MIDDLE * 0.5
	var flat: Vector3 = aside.slide(Vector3.UP).limit_length(size.x * 0.3)

	if creature.species in CreatureShape.LYING_SPECIES:
		# On four legs all there is over the middle is his back.
		high = 0.0
	elif creature.species not in FLESH:
		# Into the ribs, not the belt.
		center.y += size.y * 0.06

	return center + flat + Vector3.UP * clampf(aside.y, -size.y * OFF_THE_MIDDLE * 0.5, high)


## Of what is seen of him, as he stands at that moment.
static func _middle(creature: Creature) -> Vector3:
	var body: CreatureBody = creature._body
	var feet: Vector3 = body.global_position

	if creature.species in FLESH:
		return feet + Vector3.UP * FLESH[creature.species] * creature.size

	for skeleton: Skeleton3D in body.find_children("*", "Skeleton3D", true, false):
		for called in TRUNKS:
			var bone: int = skeleton.find_bone(called)

			if bone >= 0:
				var place: Transform3D = (
					skeleton.global_transform * skeleton.get_bone_global_pose(bone)
				)
				var is_lying: bool = creature.species in CreatureShape.LYING_SPECIES
				var under: float = creature.body_size().x * 0.25 if is_lying else 0.0

				return Vector3(feet.x, place.origin.y - under, feet.z)

	if creature.species == Creature.Species.GLOAMWING:
		return feet + Vector3.UP * _drawn_height(body)

	return feet + Vector3.UP * creature.body_size().y * 0.5


## The moth hangs in the air and drops when it is hit: its pieces say where it is.
static func _drawn_height(body: CreatureBody) -> float:
	var pieces: Array[Node] = body._model.find_children("*", "MeshInstance3D", true, false)
	var high: float = 0.0

	for piece: MeshInstance3D in pieces:
		high += (piece.global_transform * piece.get_aabb().get_center()).y - body.global_position.y

	return high / maxi(pieces.size(), 1)


static func launch(spell: QuickSpell, kind: Stroke, way: Vector3) -> BlackFireHit:
	var power: QuickSpellNumbers = spell.power
	var origin: Vector3 = spell.caster().global_position + Vector3.UP * HEIGHT[kind] + way * 0.49
	var hit: BlackFireHit = BlackFireHit.new(
		origin, way, power.radius, spell.energy_now(), power.reach
	)

	hit.is_spell = true
	hit.is_edged = true
	hit.stroke = kind
	hit.half_width = WIDTH[kind]
	hit.roll = ROLL[kind]
	Destruction.strike(hit, spell)

	if kind != Stroke.SWING:
		var wave: EclipseWave = EclipseWave.new()
		wave.release(spell, hit)

	return hit
