class_name WildsCampBreakables
extends Node3D
## Lets the bandits' camps and fort come down with blows and magic (the owner, 21/12: "fui disparar
## magia lá e não destruiu, só o terreno"). Destruction.strike hands every impact to this node
## (WORLD_IMPACT_GROUP): each part of a loaded chunk that gets more energy than it holds leaves the
## scene, and its own planks, logs, stones and cloth (WildsCampWreck) fly as BreakablePiece. In the
## middle of an explosion nothing is left. What fell is kept by chunk while the world lives, and
## stays down when the chunk comes back; restoring the world stands it all up again. As in Zelda
## Breath of the Wild, what the bandits put up falls and the old stone walls of the post they took
## stay; the blow of a creature never wrecks a camp. The loose goods of Glasshaven's back streets
## (WildsAlleyParts.HOLDS) come apart the same way.

## A part came down: which (WildsOutlawParts.Part or WildsPlaceParts.Part) and where it stood.
signal felled(part: int, placed: Transform3D)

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
	WildsOutlawParts.Part.LODGE: 280.0,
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
	WildsOutlawParts.Part.ROCK_TOWER: 1200.0,
	WildsOutlawParts.Part.ROCK_LONG: 1400.0,
	WildsPlaceParts.Part.BANNER_BANDIT: 40.0,
	WildsPlaceParts.Part.FLAME: 40.0,
	WildsPlaceParts.Part.LOG: 60.0,
	WildsPlaceParts.Part.TENT_A: 60.0,
	WildsPlaceParts.Part.TENT_B: 60.0,
	WildsPlaceParts.Part.BARREL: 60.0,
	WildsPlaceParts.Part.CRATE: 60.0,
}
## The parts every place shares: they only fall inside the post the bandits took.
const TAKEN_POST_PARTS: Array[int] = [
	WildsPlaceParts.Part.BANNER_BANDIT,
	WildsPlaceParts.Part.FLAME,
	WildsPlaceParts.Part.LOG,
	WildsPlaceParts.Part.TENT_A,
	WildsPlaceParts.Part.TENT_B,
	WildsPlaceParts.Part.BARREL,
	WildsPlaceParts.Part.CRATE,
]
## What stands on the same spot and goes along (WildsPlaceKit): the tent's collision, the banner on
## its pole, the flame on its logs.
const GOES_WITH: Dictionary[int, Array] = {
	WildsPlaceParts.Part.TENT_A: [WildsPlaceParts.Part.COLLIDER],
	WildsPlaceParts.Part.TENT_B: [WildsPlaceParts.Part.COLLIDER],
	WildsPlaceParts.Part.LOG: [WildsPlaceParts.Part.BANNER_BANDIT, WildsPlaceParts.Part.FLAME],
}
## These leave no wreckage: one is only a collision, the other only fire.
const WITHOUT_WRECKAGE: Array[int] = [WildsPlaceParts.Part.COLLIDER, WildsPlaceParts.Part.FLAME]
const SAME_SPOT: float = 0.05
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
## Shards one blow throws, shared by all it brings down: past the limit of loose pieces the first
## ones would vanish while the last ones fly.
const SHARDS_PER_BLOW: int = 180
const MIN_SHARDS: int = 3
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
	var blow: Blow = Blow.new()

	if BlowAuthor.of(context) is Creature or WildsStreamer.is_underworld(impact.origin):
		return

	blow.hit = hit

	for view in streamer.views_in(hit.area(hit.standing_reach() + PART_REACH)):
		if view.places() != null:
			_hit_places(view, blow)

	set_process(not _jobs.is_empty())


## The energy the part holds; 0 for what never falls.
static func resistance_of(part: int) -> float:
	return RESISTANCE_BY_PART.get(part, WildsAlleyParts.HOLDS.get(part, 0.0))


## How many parts of the chunk are down.
func gone_count(coords: Vector2i) -> int:
	return _gone.get(coords, {}).size()


## Does now what the queue was going to do (tests).
func flush_jobs() -> void:
	_jobs.flush()


func restore() -> void:
	_jobs.clear()

	for coords in _gone:
		for view in _views_of(coords):
			_jobs.push(view.rebuild_places)
			_prepare(view.chunk)

	_gone.clear()
	set_process(not _jobs.is_empty())


## The view of the chunk, or nothing if it is not loaded.
func _views_of(coords: Vector2i) -> Array[WildsChunkView]:
	var middle: Vector2 = (Vector2(coords) + Vector2.ONE * 0.5) * WildsChunk.SIZE

	return streamer.views_in(Rect2(middle, Vector2.ZERO))


func _hit_places(view: WildsChunkView, blow: Blow) -> void:
	for part: int in view.chunk.places:
		if resistance_of(part) > 0.0:
			_hit_copies(view, part, blow)


func _hit_copies(view: WildsChunkView, part: int, blow: Blow) -> void:
	for index in view.places().count_of(part):
		var copy: Vector2i = Vector2i(part, index)
		var placed: Transform3D = view.global_transform * view.places().place_of(part, index)
		var spare: float = _spare_energy(part, placed, blow.hit)

		if spare < 0.0 or is_gone(view.chunk.coords, copy) or not _is_theirs(part, placed.origin):
			continue

		_fell(view, copy, blow, spare)

		for companion in _companions_of(view, copy):
			_fell(view, companion, blow, spare)


func is_gone(coords: Vector2i, copy: Vector2i) -> bool:
	return _gone.has(coords) and _gone[coords].has(copy)


func _fell(view: WildsChunkView, copy: Vector2i, blow: Blow, spare: float) -> void:
	if is_gone(view.chunk.coords, copy):
		return

	var placed: Transform3D = view.global_transform * view.places().place_of(copy.x, copy.y)

	_gone.get_or_add(view.chunk.coords, {})[copy] = true
	blow.felled += 1
	_jobs.push(_break.bind(view.chunk.coords, copy, placed, blow, spare))
	felled.emit(copy.x, placed)


## The camps' own parts always are; the ones other places use too, only in the taken post.
func _is_theirs(part: int, spot: Vector3) -> bool:
	var places: Array[WildsPlace] = streamer.terrain.clearing.pads.places

	return part not in TAKEN_POST_PARTS or places.any(_is_taken_post.bind(spot))


static func _is_taken_post(place: WildsPlace, spot: Vector3) -> bool:
	var is_inside: bool = place.core().has_point(Vector2(spot.x, spot.z))

	return place.kind == WildsPlace.Kind.POST_TAKEN and is_inside


func _companions_of(view: WildsChunkView, copy: Vector2i) -> Array[Vector2i]:
	var foot: Vector3 = view.places().place_of(copy.x, copy.y).origin
	var found: Array[Vector2i] = []

	for part: int in GOES_WITH.get(copy.x, []):
		found.append_array(view.places().copies_at(part, foot, SAME_SPOT))

	return found


## What is left of the energy once the part gives way; negative if it holds.
static func _spare_energy(part: int, placed: Transform3D, hit: WildsFloraHit) -> float:
	var box: AABB = WildsCampWreck.of(part).bounds
	var center: Vector3 = placed * box.get_center()
	var strike: Vector3 = hit.impact.nearest_point_to(center)
	var nearest: Vector3 = placed * (placed.affine_inverse() * strike).clamp(box.position, box.end)
	var spare: float = hit.impact.energy_at(nearest) - resistance_of(part)
	var is_blown_down: bool = resistance_of(part) <= LIGHT_RESISTANCE and hit.fells(center)

	return maxf(spare, 0.0) if hit.vaporizes(center) or is_blown_down else spare


func _break(
	coords: Vector2i, copy: Vector2i, placed: Transform3D, blow: Blow, spare: float
) -> void:
	var is_stone: bool = resistance_of(copy.x) >= STONE_RESISTANCE
	var shards: Array[WildsCampWreck.Shard]

	# The chunk may have left since the blow; it comes back without the part (_on_chunk_loaded).
	for view in _views_of(coords):
		view.places().take_out(copy.x, copy.y)

	if copy.x in WITHOUT_WRECKAGE:
		return

	shards = WildsCampWreck.of(copy.x).shards().slice(0, blow.shards_each())
	shards = shards.filter(blow.spares.bind(placed))

	if shards.is_empty():
		return

	Destruction.play_sound_at(
		Destruction.BREAK_STONE if is_stone else Destruction.BREAK_WOOD,
		placed * WildsCampWreck.of(copy.x).bounds.get_center(),
		spare,
		self
	)

	for shard in shards:
		_jobs.push(_throw.bind(shard, placed, blow.hit, spare, is_stone))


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

	_prepare(chunk)
	set_process(not _jobs.is_empty())


func _prepare(chunk: WildsChunk) -> void:
	for part: int in chunk.places:
		if resistance_of(part) > 0.0 and part not in WITHOUT_WRECKAGE:
			_jobs.push(WildsCampWreck.of.bind(part))


## One blow and how many parts it brought down, known only after all of them were looked at.
class Blow:
	extends RefCounted
	var hit: WildsFloraHit
	var felled: int = 0

	func shards_each() -> int:
		@warning_ignore("integer_division")
		return clampi(SHARDS_PER_BLOW / maxi(felled, 1), MIN_SHARDS, WildsCampWreck.MAX_SHARDS)

	## What was in the middle of the explosion is gone; the end of a long wall outside it flies.
	func spares(shard: WildsCampWreck.Shard, placed: Transform3D) -> bool:
		return not hit.vaporizes(placed * shard.box.get_center())
