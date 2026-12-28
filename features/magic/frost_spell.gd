class_name FrostSpell
extends QuickSpell
## Frost Spikes, the starter spell of control: the hand comes down and teeth of ice break out of the
## ground one after the other in a line, up to the aim. They hurt more than a dart, once however
## many touch the same body, and whoever they catch goes slow for a while: the wolf that no longer
## reaches you, the brute whose blow gives you time to roll. In a chain the second line snakes from
## side to side and the third, slammed with the body, ends in a great tooth.
##
## Charged: II, taller teeth, further and colder. III, three lines that open. IV, those and a crown
## of ice that closes on the enemy (or at the end of the line) and freezes solid who is in it.

const CAST_SOUND: AudioStream = preload("res://art/audio/frost_rise.tres")
const SLAM: AudioStream = preload("res://art/audio/frost_slam.wav")
const HIT: AudioStream = preload("res://art/audio/frost_hit.tres")
const HUM: AudioStream = preload("res://art/audio/frost_charge.wav")
const LEVEL: AudioStream = preload("res://art/audio/frost_level.wav")
const CAST_DB: float = -3.0
const SLAM_DB: float = 2.0
const HIT_DB: float = -3.0
## The first spike (m from the feet), the time between them and how far each one leans off the line.
const FIRST_AT: float = 1.7
const STEP_SECONDS: float = 0.045
const SWAY: float = 0.22
const SNAKE_SWAY: float = 0.62
## The great tooth at the end of the third cast of a chain.
const GREAT_SIZE: float = 1.75
## How far up and down the ground of the next spike is looked for.
const GROUND_PROBE: float = 1.6
const CHEST: float = 0.7
## The crown: its teeth, how far out they stand (against its radius) and how long after the lines.
const CROWN_TEETH: int = 9
const CROWN_SHARE: float = 0.62
const CROWN_SECONDS: float = 0.34
## Frozen solid: the pace of life and for how long (s).
const FROZEN_PACE: float = 0.04
const FROZEN_SECONDS: float = 1.5
## Shards of ice round the hand at each level of the charge.
const SHARDS: PackedInt32Array = [3, 5, 7, 9]


func _init() -> void:
	dust = SpellDust.Kind.ICE


func charge_look() -> ChargeLook:
	var look: ChargeLook = ChargeLook.new()

	look.mote = FrostSpike._cluster()
	look.mote_size = 0.13
	look.motes = SHARDS
	look.hum = HUM
	look.level_sound = LEVEL

	return look


func _prepare() -> void:
	EffectPrewarm.keep(FrostSpike.sample(), self)


func _strike(_from: Vector3, _way: Vector3) -> void:
	var feet: Vector3 = caster().global_position
	var way: Vector3 = flat_way_from(feet)
	var whole: Impact = Impact.new(feet, way, power.radius, energy_now())
	var end: Vector3 = feet + way * power.reach

	for row in power.repeats:
		var share: float = (
			float(row) / maxi(power.repeats - 1, 1) - 0.5 if power.repeats > 1 else 0.0
		)
		var last: Vector3 = _grow_line(
			feet, way.rotated(Vector3.UP, deg_to_rad(power.spread_degrees) * share), whole
		)

		if is_zero_approx(share):
			end = last

	if power.finale_energy > 0.0:
		_crown(feet, end, way)

	_play(
		SLAM if is_heavy() else CAST_SOUND,
		feet + way * FIRST_AT,
		SLAM_DB if is_heavy() else CAST_DB
	)


## One line of teeth from the feet along way; back comes the ground of the last one.
func _grow_line(feet: Vector3, way: Vector3, whole: Impact) -> Vector3:
	var side: Vector3 = way.cross(Vector3.UP)
	var before: Vector3 = feet
	var sway: float = SNAKE_SWAY if step == 1 and level == 1 else SWAY

	for index in power.count:
		var along: float = lerpf(FIRST_AT, power.reach, float(index) / maxi(power.count - 1, 1))
		var spot: Vector3 = feet + way * along + side * (sway if index % 2 == 0 else -sway)
		var is_great: bool = is_finisher() and index == power.count - 1

		spot.y = before.y
		spot = Destruction.ground_under(spot, GROUND_PROBE, self)

		# A wall or a drop ends the line.
		if not spot.is_finite() or _is_walled(before, spot):
			break

		(
			FrostSpike
			. rise(
				self,
				spot,
				way,
				index * STEP_SECONDS,
				power.size * (GREAT_SIZE if is_great else 1.0)
			)
			. strikes(power, whole)
		)
		before = spot

	return before


## A ring of teeth leaning over whoever is there: one blow, and the cold that stops them.
func _crown(feet: Vector3, end: Vector3, way: Vector3) -> void:
	var middle: Vector3 = end
	var is_near: bool = (
		is_instance_valid(aim_body) and (aim_body.global_position.distance_to(feet) <= power.reach)
	)

	if is_near:
		middle = aim_body.global_position

	for index in CROWN_TEETH:
		var out: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, TAU * index / CROWN_TEETH)
		var spot: Vector3 = Destruction.ground_under(
			middle + out * power.finale_radius * CROWN_SHARE, GROUND_PROBE, self
		)

		if spot.is_finite():
			FrostSpike.rise(
				self, spot, way, CROWN_SECONDS + index * 0.012, power.size * GREAT_SIZE, -out
			)

	middle = Destruction.ground_under(middle, GROUND_PROBE, self)

	if middle.is_finite():
		FrostSpike.rise(self, middle, way, CROWN_SECONDS, power.size * 0.6).freezes(power)


func _is_walled(from: Vector3, to: Vector3) -> bool:
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		from + Vector3.UP * CHEST, to + Vector3.UP * CHEST, Destruction.WORLD_LAYER
	)

	return not get_world_3d().direct_space_state.intersect_ray(query).is_empty()
