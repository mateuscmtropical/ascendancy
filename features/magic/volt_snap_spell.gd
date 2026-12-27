class_name VoltSnapSpell
extends QuickSpell
## A single instant discharge. Only the first contact carries energy.
## Provisional tuning in volt_snap.tres, including the aim tolerance below.

const SOUND: AudioStream = preload("res://art/audio/volt_snap.wav")
const SEEK_DEGREES: float = 15.0
const TRACE_RADIUS: float = 0.055


func _prepare() -> void:
	EffectPrewarm.keep(VoltArc.sample(), self)


func _strike(from: Vector3, way: Vector3) -> void:
	var target: Node3D = aim_body

	if not is_instance_valid(target):
		target = SpellTouch.nearest_to_line(from, way, numbers.reach, SEEK_DEGREES, get_tree())

	if is_instance_valid(target):
		var point: Vector3 = target.global_position + Vector3.UP * SpellTouch.AIM_HEIGHT
		if not point.is_equal_approx(from):
			way = from.direction_to(point)

	var end: Vector3 = from + way * numbers.reach
	var hit: Dictionary = FireballPath.first_hit(
		get_world_3d().direct_space_state, get_tree(), from, end, TRACE_RADIUS, caster()
	)

	if not hit.is_empty():
		end = hit.position
		var impact: Impact = Impact.new(end, way, numbers.radius, numbers.energy)

		impact.is_spell = true
		Destruction.strike(impact, self)

	VoltArc.flash(self, from, end, not hit.is_empty())
	_play(SOUND, from, -5.0)
