class_name SpellTouch
extends RefCounted
## What the starter spells do to the creatures they meet, past the damage (which goes through
## Destruction.strike like every blow): the shove of the wind and the cold. Who is a boss takes the
## damage and nothing else: his body is not pushed about and his blows keep the time the player
## learnt.

## Height (m) a creature is aimed at, from its feet.
const AIM_HEIGHT: float = 0.6
const UNIT_SIZE: float = 9.0


## The living creatures around point, up to reach metres.
static func living_near(point: Vector3, reach: float, tree: SceneTree) -> Array[Creature]:
	var found: Array[Creature] = []

	for node: Node in tree.get_nodes_in_group(Destruction.WORLD_IMPACT_GROUP):
		var creature: Creature = node as Creature

		if creature == null or creature.vitals.is_dead():
			continue

		if creature.global_position.distance_to(point) <= reach + creature.body_size().x:
			found.append(creature)

	return found


## Of the lockable ones, the one closest to the line from `from` along way: inside the cone (whole
## angle) and reach. The spell goes to it by itself when nobody is locked.
static func nearest_to_line(
	from: Vector3, way: Vector3, reach: float, cone_degrees: float, tree: SceneTree
) -> Node3D:
	var best: Node3D = null
	var best_angle: float = deg_to_rad(cone_degrees * 0.5)

	for node: Node in tree.get_nodes_in_group(TargetLock.GROUP):
		var body: Node3D = node as Node3D

		if body == null or not body.is_visible_in_tree():
			continue

		var to_body: Vector3 = body.global_position + Vector3.UP * AIM_HEIGHT - from

		if to_body.length() <= reach:
			var angle: float = way.angle_to(to_body)

			if angle < best_angle:
				best = body
				best_angle = angle

	return best


## Pushes creature along way for that many metres, sliding along the walls it meets.
static func shove(creature: Creature, way: Vector3, metres: float) -> void:
	if creature is Boss or metres <= 0.0 or creature.vitals.is_dead():
		return

	var step: Vector3 = CreatureShape.slide_past_walls(creature, way * metres)

	creature.global_position += creature._body.slid(step)


static func chill(creature: Creature, pace: float, seconds: float) -> void:
	if creature is Boss or seconds <= 0.0 or creature.vitals.is_dead():
		return

	Chill.take(creature, pace, seconds)


## Breaks the blow of creature and leaves it open that long, even if it was hit a moment ago.
static func daze(creature: Creature, seconds: float) -> void:
	if creature is Boss or seconds <= 0.0 or creature.vitals.is_dead():
		return

	if not ArmorGuard.keeps_turn(creature):
		creature._stagger(false, seconds)


static func play(
	sound: AudioStream, point: Vector3, volume_db: float, context: Node, pitch: float = 1.0
) -> void:
	var player: AudioStreamPlayer3D = AudioStreamPlayer3D.new()

	player.stream = sound
	player.pitch_scale = pitch
	player.bus = Destruction.SOUND_BUS
	player.volume_db = volume_db
	player.unit_size = UNIT_SIZE
	player.finished.connect(player.queue_free)
	context.get_tree().root.add_child(player)
	player.global_position = point
	player.play()
