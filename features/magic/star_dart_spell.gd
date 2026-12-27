class_name StarDartSpell
extends QuickSpell
## Star Darts, the starter spell from afar: a flick of the left hand looses a few darts of light
## that open like a fan and close on the enemy (the locked one, or the closest to the middle of the
## screen). Weak one by one and cheap: the shot to keep up while running, rolling and jumping.

const THROW: AudioStream = preload("res://art/audio/star_dart_throw.tres")
const THROW_DB: float = -7.0
## How wide the fan opens (degrees, end to end) at FULL_FAN_METRES or more; closer, less, or the
## outer darts would go round the enemy.
const FAN_DEGREES: float = 46.0
const FULL_FAN_METRES: float = 9.0
const FAN_LIFT_DEGREES: float = 9.0
## With nobody locked, the cone (degrees) round the aim where a dart finds an enemy by itself.
const SEEK_CONE_DEGREES: float = 24.0


func _prepare() -> void:
	EffectPrewarm.keep(StarDart.sample(numbers.color), self)


func _strike(from: Vector3, way: Vector3) -> void:
	var target: Node3D = aim_body

	if not is_instance_valid(target):
		target = SpellTouch.nearest_to_line(from, way, numbers.reach, SEEK_CONE_DEGREES, get_tree())

	var goal: Vector3 = from + way * numbers.reach

	if target != null:
		goal = target.global_position + Vector3.UP * SpellTouch.AIM_HEIGHT
		way = from.direction_to(goal)

	var opening: float = clampf(from.distance_to(goal) / FULL_FAN_METRES, 0.0, 1.0)
	var side: Vector3 = way.cross(Vector3.UP).normalized()

	for index in numbers.count:
		var share: float = 0.0

		if numbers.count > 1:
			share = float(index) / (numbers.count - 1) - 0.5

		var turned: Vector3 = way.rotated(Vector3.UP, deg_to_rad(FAN_DEGREES * opening) * share)
		var lift: float = deg_to_rad(FAN_LIFT_DEGREES * opening) * (1.0 - absf(share))

		turned = turned.rotated(side, lift)
		StarDart.loose(self, from, turned, goal, target)

	_play(THROW, from, THROW_DB)
