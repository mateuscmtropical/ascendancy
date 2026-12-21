class_name WildsCampBreakables
extends Node3D
## Lets the bandits' camps and fort come down with blows and magic (the owner, 21/12: "fui disparar
## magia lá e não destruiu, só o terreno"). Destruction.strike hands every impact to this node
## (WORLD_IMPACT_GROUP): each part of a loaded chunk that gets more energy than it holds leaves the
## scene, and its own planks, logs, stones and cloth (WildsCampWreck) fly as BreakablePiece. In the
## middle of an explosion nothing is left. What fell is kept by chunk while the world lives, and
## stays down when the chunk comes back; restoring the world stands it all up again.

## Energy (Impact.energy_at) each part holds. A blade tears cloth; walls ask for a heavy blow or
## magic, and the rocks only for a big explosion. Claude's numbers, the owner did not pick them.
const RESISTANCE_BY_PART: Dictionary[int, float] = {
	WildsOutlawParts.Part.CLOTH_HEAP: 40.0,
	WildsOutlawParts.Part.BONES: 40.0,
	WildsOutlawParts.Part.STOOLS: 40.0,
	WildsOutlawParts.Part.TORCH: 40.0,
	WildsOutlawParts.Part.TENT_RIDGE: 60.0,
	WildsOutlawParts.Part.TENT_ROUND: 60.0,
	WildsOutlawParts.Part.AWNING: 60.0,
	WildsOutlawParts.Part.MEAT_RACK: 60.0,
	WildsOutlawParts.Part.WEAPON_RACK: 60.0,
	WildsOutlawParts.Part.SADDLES: 60.0,
	WildsOutlawParts.Part.LOOT_PILE: 80.0,
	WildsOutlawParts.Part.STAKES: 90.0,
	WildsOutlawParts.Part.WOODPILE: 90.0,
	WildsOutlawParts.Part.CAGE: 110.0,
	WildsOutlawParts.Part.LOOT_CART: 120.0,
	WildsOutlawParts.Part.WAGON_WRECK: 140.0,
	WildsOutlawParts.Part.PALISADE: 140.0,
	WildsOutlawParts.Part.FIRE: 140.0,
	WildsOutlawParts.Part.WATCH_TOWER: 220.0,
	WildsOutlawParts.Part.GATE: 260.0,
	WildsOutlawParts.Part.RANCHO: 280.0,
	WildsOutlawParts.Part.FORT_SHED: 280.0,
	WildsOutlawParts.Part.FORT_CORRAL: 200.0,
	WildsOutlawParts.Part.FORT_BRIDGE: 400.0,
	WildsOutlawParts.Part.FORT_WALL: 400.0,
	WildsOutlawParts.Part.FORT_WALL_LADDER: 400.0,
	WildsOutlawParts.Part.FORT_FORGE: 400.0,
	WildsOutlawParts.Part.FORT_TOWER: 450.0,
	WildsOutlawParts.Part.FORT_GATEHOUSE: 500.0,
	WildsOutlawParts.Part.FORT_HALL: 500.0,
	WildsOutlawParts.Part.ROCK_SLAB: 1000.0,
	WildsOutlawParts.Part.ROCK_SHORT: 1200.0,
	WildsOutlawParts.Part.ROCK_GOBLET: 1200.0,
	WildsOutlawParts.Part.ROCK_TOWER: 1200.0,
	WildsOutlawParts.Part.ROCK_LONG: 1400.0,
}
## Up to this the wind of an explosion blows the part down past the fire.
const LIGHT_RESISTANCE: float = 90.0
## From here up the part is stone.
const STONE_RESISTANCE: float = 1000.0
## No part reaches further than this from its middle (metres).
const PART_REACH: float = 12.0
## The box of a shard, inside it: shards that touch would push each other apart.
const SHARD_FIT: float = 0.7
const MIN_SHARD_SIDE: float = 0.06
const SCORCH: float = 0.8
const JOB_BUDGET_USEC: int = 1500

var streamer: WildsStreamer

## Chunk -> Vector2i(part, index) of what fell there.
var _gone: Dictionary[Vector2i, Dictionary] = {}
var _jobs: FrameJobs = FrameJobs.new()


func _ready() -> void:
	add_to_group(Destruction.WORLD_IMPACT_GROUP)
	add_to_group(Destruction.RESTORABLE_GROUP)
	streamer.chunk_loaded.connect(_on_chunk_loaded)
	set_process(false)


func _exit_tree() -> void:
	_jobs.clear()


func _process(delta: float) -> void:
	_jobs.run(FrameJobs.share_of(JOB_BUDGET_USEC, delta))
	set_process(not _jobs.is_empty())


func take_world_impact(impact: Impact, context: Node3D) -> void:
	var hit: WildsFloraHit = WildsFloraHit.of_spell(impact, context)

	for view in streamer.views_in(hit.area(hit.standing_reach() + PART_REACH)):
		if view.places() != null:
			_hit_places(view, hit)

	set_process(not _jobs.is_empty())


## How many parts of the chunk are down.
func gone_count(coords: Vector2i) -> int:
	return _gone.get(coords, {}).size()


## Does now what the queue was going to do (tests).
func flush_jobs() -> void:
	_jobs.flush()


func restore() -> void:
	_jobs.clear()

	for coords in _gone:
		var spot: Vector2 = (Vector2(coords) + Vector2.ONE * 0.5) * WildsChunk.SIZE

		for view in streamer.views_in(Rect2(spot, Vector2.ZERO)):
			view.rebuild_places()

	_gone.clear()


func _hit_places(view: WildsChunkView, hit: WildsFloraHit) -> void:
	for part: int in view.chunk.places:
		if RESISTANCE_BY_PART.has(part):
			_hit_copies(view, part, hit)


func _hit_copies(view: WildsChunkView, part: int, hit: WildsFloraHit) -> void:
	var gone: Dictionary = _gone.get_or_add(view.chunk.coords, {})

	for index in view.places().count_of(part):
		var placed: Transform3D = view.global_transform * view.places().place_of(part, index)
		var spare: float = _spare_energy(part, placed, hit)

		if gone.has(Vector2i(part, index)) or spare < 0.0:
			continue

		gone[Vector2i(part, index)] = true
		_jobs.push(_break.bind(view, Vector2i(part, index), placed, hit, spare))


## What is left of the energy once the part gives way; negative if it holds.
static func _spare_energy(part: int, placed: Transform3D, hit: WildsFloraHit) -> float:
	var box: AABB = WildsCampWreck.of(part).bounds
	var center: Vector3 = placed * box.get_center()
	var strike: Vector3 = hit.impact.nearest_point_to(center)
	var nearest: Vector3 = placed * (placed.affine_inverse() * strike).clamp(box.position, box.end)
	var spare: float = hit.impact.energy_at(nearest) - RESISTANCE_BY_PART[part]
	var is_blown_down: bool = RESISTANCE_BY_PART[part] <= LIGHT_RESISTANCE and hit.fells(center)

	return maxf(spare, 0.0) if hit.vaporizes(center) or is_blown_down else spare


func _break(
	view: WildsChunkView, copy: Vector2i, placed: Transform3D, hit: WildsFloraHit, spare: float
) -> void:
	var is_stone: bool = RESISTANCE_BY_PART[copy.x] >= STONE_RESISTANCE
	var center: Vector3 = placed * WildsCampWreck.of(copy.x).bounds.get_center()

	if is_instance_valid(view) and view.places() != null:
		view.places().take_out(copy.x, copy.y)

	if hit.vaporizes(center):
		return

	Destruction.play_sound_at(
		Destruction.BREAK_STONE if is_stone else Destruction.BREAK_WOOD, center, spare, self
	)

	for shard in WildsCampWreck.of(copy.x).shards():
		_throw(shard, placed, hit, spare, is_stone)


func _throw(
	shard: WildsCampWreck.Shard,
	placed: Transform3D,
	hit: WildsFloraHit,
	spare: float,
	is_stone: bool
) -> void:
	var piece: BreakablePiece = BreakablePiece.new()
	var collision: CollisionShape3D = CollisionShape3D.new()
	var shape: BoxShape3D = BoxShape3D.new()
	var shown: MeshInstance3D = MeshInstance3D.new()
	var size: Vector3 = shard.box.size * placed.basis.get_scale()

	shape.size = (size * SHARD_FIT).max(Vector3.ONE * MIN_SHARD_SIDE)
	collision.shape = shape
	shown.mesh = shard.mesh()
	shown.scale = placed.basis.get_scale()
	piece.substance = Destruction.Substance.STONE if is_stone else Destruction.Substance.WOOD
	piece.mass = maxf(shape.size.x * shape.size.y * shape.size.z * BreakablePiece.DENSITY, 1.0)
	piece.set_bounds(AABB(-size * 0.5, size))
	piece.add_child(collision)
	piece.add_child(shown)
	piece.transform = Transform3D(placed.basis.orthonormalized(), placed * shard.box.get_center())
	add_child(piece)
	piece.burst_along(hit.impact, spare, hit.impact.push_direction_at(piece.global_position))

	if hit.burns(piece.global_position):
		piece.scorch(SCORCH)


## A chunk that comes in: what fell there stays down, and the wreckage of its parts is split ahead
## of the first blow, one part at a time.
func _on_chunk_loaded(chunk: WildsChunk, view: WildsChunkView) -> void:
	for copy: Vector2i in _gone.get(chunk.coords, {}):
		view.places().take_out(copy.x, copy.y)

	for part: int in chunk.places:
		if RESISTANCE_BY_PART.has(part):
			_jobs.push(WildsCampWreck.of.bind(part))

	set_process(not _jobs.is_empty())
