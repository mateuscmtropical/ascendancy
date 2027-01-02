class_name KnightStorm
extends RefCounted
## What the forsworn knight does in his storm besides cutting (KnightStormMoves, "storm"; owner,
## 2026-12-31, on the fight he gave as a model): he is gone in a flash of lightning and there again
## at another side of the hero ("blinks"); plants his blade at three places round him, and what is
## between them bursts ("snare"); marks the floor under him and falls on the mark ("mark"). One for
## each blow, for as long as it lasts (BossHazards). Numbers of Claude, the owner chose none.

const CHEST: float = 1.15
## He comes back this far (m) from walls at least, and where there is no room at that side of the
## hero, at the first of these many degrees from it where there is.
const ROOM: float = 1.0
const TURNS: Array[float] = [0.0, 35.0, -35.0, 70.0, -70.0, 110.0, -110.0, 145.0, -145.0, 180.0]
## The bolt he goes in, and the roots he leaves and comes back on: metres and seconds.
const BOLT_WIDTH: float = 0.085
const BOLT_SECONDS: float = 0.42
const ROOTS_LEFT: Vector2 = Vector2(1.1, 0.8)
const ROOTS_BACK: Vector2 = Vector2(1.9, 1.4)
## Behind a corner of the snare, looking into it (m); the roots of the blade there, how wide the
## floor breaks round it, and the bolt that falls on it.
const BEHIND: float = 0.6
const CORNER_ROOTS: float = 1.7
const CORNER_CRATER: float = 0.75
const CORNER_BOLT: float = 0.085
## He stops this far (m) short of the middle of the mark: the point of the blade is on it.
const SHORT: float = 1.5
## The roots that grow on the mark outlive it so many seconds once he is down.
const MARK_COOLS: float = 2.4
const MARK_CRATER: float = 1.45
## Bolts that come down round where he falls, and how far (m) from the point.
const SKY_BOLTS: int = 2
const SKY_ASIDE: float = 1.3
const GLARE: Vector2 = Vector2(7.0, 6.0)
## How wide (m) the fire is that bursts out of the middle of the snare.
const SNARE_PYRE: float = 5.6
const SNAP: AudioStream = preload("res://art/audio/volt_snap.tres")
const STRIKE: AudioStream = preload("res://art/audio/volt_strike.wav")
const THUNDER: AudioStream = preload("res://art/audio/volt_thunder.wav")
const SNAP_LOUD: float = 40.0
const BURST_LOUD: float = 400.0

var _boss: Boss
var _world: Node3D
var _model: KnightModel
var _color: Color
var _blinks: Array
var _plants: Array
## Seconds of the mark: it shows, it stays, he leaves the air, he is down.
var _mark: Vector4 = Vector4.INF
var _plan: Dictionary
## How many times he has gone and when he is back from the last one (INF: he is here).
var _gone: int = 0
var _back: float = INF
var _snare: KnightSnare
var _planted: int = 0
var _roots: KnightRoots
var _ring: WarnRing
var _spot: Vector3
var _from: Vector3 = Vector3.INF
var _is_over: bool = false


func _init(boss: Boss, world: Node3D, plan: Dictionary, color: Color) -> void:
	_boss = boss
	_world = world
	_plan = plan
	_color = color
	_model = boss._boss_body()._model as KnightModel
	_blinks = plan.get("blinks", [])
	_plants = plan.get("snare", {}).get("plants", [])
	_mark = plan.get("mark", {}).get("seconds", Vector4.INF)


## Each look of it, and of the fire of his sword, drawn once under the hero as the place loads: the
## first bolt of the fight would stop the game while the card learns it (EffectPrewarm).
static func warm(hero: Node3D) -> void:
	var sample: Node3D = Node3D.new()

	if hero.has_node(^"KnightStormSample"):
		sample.free()

		return

	sample.name = "KnightStormSample"

	for part: Node3D in [
		KnightBolt.sample(),
		KnightRoots.sample(),
		KnightSnare.sample(),
		KnightLance.sample(),
		KnightCrater.sample(),
		KnightGhost.sample(),
		KnightPyre.sample(),
		KnightImpact.sample(),
		KnightCrescent.sample(),
		KnightArms.sample(),
		KnightBlaze.sample(),
		WaveRing.sample(),
	]:
		part.top_level = false
		sample.add_child(part)

	EffectPrewarm.keep(sample, hero)


## A frame of the blow, with so many seconds of it gone.
func advance(clock: float) -> void:
	if clock >= _back:
		_come_back()

	if _gone < _blinks.size() and clock >= _blinks[_gone].x:
		var blink: Vector4 = _blinks[_gone]

		_go_to(place_round(_boss, _floor_of(_boss.prey), blink.z, blink.w), blink.y - clock)
		_back = blink.y
		_gone += 1

	if not _plants.is_empty():
		_weave(clock)

	if clock >= _mark.x:
		_condemn(clock)


## The blow is over or was cut short: he is seen, and what he had not done goes out.
func lift() -> void:
	_model.vanish(false)

	if is_instance_valid(_snare):
		_snare.let_go()

	if not _is_over and is_instance_valid(_roots):
		_roots.flare(0.3)

	if not _is_over and is_instance_valid(_ring):
		_ring.queue_free()


## A free place so many metres from `hub`, so many degrees round it from where he is, or the first
## one that is free round there; none, where he is.
static func place_round(boss: Boss, hub: Vector3, away: float, degrees: float) -> Vector3:
	var out: Vector3 = ((boss.global_position - hub) * Vector3(1.0, 0.0, 1.0)).normalized()

	if out.is_zero_approx():
		out = -boss.global_basis.z

	for turn in TURNS:
		var spot: Vector3 = hub + out.rotated(Vector3.UP, deg_to_rad(degrees + turn)) * away

		spot.y = _ground_at(boss, spot)

		if _is_free(boss, hub, spot):
			return spot

	return boss.global_position


static func _ground_at(boss: Boss, spot: Vector3) -> float:
	return boss.ground.call(spot.x, spot.z) if boss.ground.is_valid() else boss.global_position.y


## There is floor, it is of his room and nothing stands between the hub and there.
static func _is_free(boss: Boss, hub: Vector3, spot: Vector3) -> bool:
	var chest: Vector3 = Vector3.UP * CHEST
	var beyond: Vector3 = (spot - hub).normalized() * ROOM
	var way: PhysicsRayQueryParameters3D

	if is_nan(spot.y):
		return false

	if boss.room != null and not boss.room.held(spot, ROOM).is_equal_approx(spot):
		return false

	way = PhysicsRayQueryParameters3D.create(
		hub + chest, spot + chest + beyond, CreatureShape.WALL_MASK
	)

	return boss.get_world_3d().direct_space_state.intersect_ray(way).is_empty()


## The floor under who is there, jumping or not.
func _floor_of(body: Node3D) -> Vector3:
	var height: float = _ground_at(_boss, body.global_position)

	return Vector3(
		body.global_position.x,
		body.global_position.y if is_nan(height) else height,
		body.global_position.z
	)


## Gone in a bolt, and nobody is there until he is back, but the roots that grow where he will be.
func _go_to(spot: Vector3, seconds: float) -> void:
	var from: Vector3 = _boss.global_position
	var chest: Vector3 = Vector3.UP * CHEST * _boss.size

	_model.vanish(true)
	KnightRoots.spread(_world, from, ROOTS_LEFT.x, _color, ROOTS_LEFT.y)
	KnightRoots.spread(_world, spot, ROOTS_BACK.x, _color, ROOTS_BACK.y, maxf(seconds, 0.05))
	KnightBolt.strike(_world, from + chest, spot + chest, BOLT_WIDTH, BOLT_SECONDS, _color)
	KnightBolt.glare(_world, from + chest, _color, GLARE)
	Destruction.play_sound_at(SNAP, spot, SNAP_LOUD, _boss)
	_boss.global_position = spot
	_face(_boss.prey.global_position)


func _come_back() -> void:
	_back = INF
	_model.vanish(false)
	KnightBolt.glare(_world, _boss.global_position + Vector3.UP * CHEST, _color, GLARE)
	if _boss.is_inside_tree():
		Destruction.play_sound_at(SNAP, _boss.global_position, SNAP_LOUD, _boss).pitch_scale = 1.2


func _face(spot: Vector3) -> void:
	var way: Vector3 = spot - _boss.global_position

	_boss.global_rotation.y = atan2(way.x, way.z)


## The three places, and he falls on one after the other.
func _weave(clock: float) -> void:
	if _snare == null and not _is_over and clock >= _plants[0].x:
		_snare = KnightSnare.new(_corners(_plan["snare"]["reach"]), _color)
		_world.add_child(_snare)

	if _gone < _plants.size() and clock >= _plants[_gone].x:
		var corner: Vector3 = _snare.corners[_gone]
		var out: Vector3 = (corner - _snare.middle()).normalized()

		_go_to(corner + out * BEHIND, _plants[_gone].y - clock)
		_face(_snare.middle())
		_back = _plants[_gone].y
		_gone += 1

	if _planted < _plants.size() and clock >= _plants[_planted].z:
		_plant(_plan["snare"]["bursts"] - clock)

	if not _is_over and clock >= _plan["snare"]["bursts"]:
		_burst()


## Round the hero, with room for all three: near a wall he may be out of it.
func _corners(reach: float) -> PackedVector3Array:
	var middle: Vector3 = _floor_of(_boss.prey)
	var out: Vector3
	var corners: PackedVector3Array = []

	if _boss.room != null:
		middle = _boss.room.held(middle, reach + BEHIND + ROOM)

	out = ((_boss.global_position - middle) * Vector3(1.0, 0.0, 1.0)).normalized() * reach

	for side: float in [60.0, 180.0, 300.0]:
		var corner: Vector3 = middle + out.rotated(Vector3.UP, deg_to_rad(side))
		var height: float = _ground_at(_boss, corner)

		corners.append(Vector3(corner.x, middle.y if is_nan(height) else height, corner.z))

	return corners


## The blade is in the floor: a light of its shape stays there when he goes.
func _plant(until_burst: float) -> void:
	var corner: Vector3 = _snare.corners[_planted]
	var sword: Node3D = _model.sword()

	_planted += 1
	_snare.plant(until_burst)
	KnightLance.plant(_world, sword, sword.global_transform, _color)
	KnightRoots.spread(_world, corner, CORNER_ROOTS, _color)
	KnightCrater.open(_world, corner, CORNER_CRATER)
	KnightBolt.from_sky(_world, corner, _color, CORNER_BOLT)
	KnightBolt.glare(_world, corner + Vector3.UP, _color, GLARE)
	Destruction.play_sound_at(SNAP, corner, SNAP_LOUD, _boss)


func _burst() -> void:
	var middle: Vector3 = _snare.middle()

	_is_over = true

	if _snare.holds(_boss.prey.global_position):
		_hurt(_plan["snare"]["energy"], Vector3.UP)

	_snare.burst()
	_snare = null
	KnightPyre.burst(_world, middle, _boss.global_basis.z, SNARE_PYRE, true)
	KnightBolt.flash(_world, middle, _color)
	Destruction.shake_cameras(middle, KnightWake.SHAKE, _boss)
	Destruction.play_sound_at(STRIKE, middle, BURST_LOUD, _boss)


## The mark goes under the hero, stays, and he comes down on it.
func _condemn(clock: float) -> void:
	var radius: float = _plan["mark"]["radius"]

	if _is_over:
		return

	if _roots == null:
		_spot = _floor_of(_boss.prey)
		_roots = KnightRoots.spread(_world, _spot, radius, _color, INF, _mark.w - clock)
		_ring = WarnRing.lay(_world, _spot, radius, _mark.w - clock)
	elif clock < _mark.y:
		_spot = _floor_of(_boss.prey)
		_roots.move_to(_spot)
		_ring.global_position = _spot + Vector3.UP * WarnRing.LIFT

	if clock >= _mark.z:
		_fall(inverse_lerp(_mark.z, _mark.w, clock))

	if clock >= _mark.w:
		_land()


## Along a straight line to the mark, faster and faster.
func _fall(share: float) -> void:
	var goal: Vector3
	var place: Vector3

	if not _from.is_finite():
		_from = _boss.global_position

	goal = _spot + ((_from - _spot) * Vector3(1.0, 0.0, 1.0)).normalized() * SHORT
	place = _from.lerp(goal, ease(minf(share, 1.0), 1.4))
	_boss.global_position = Vector3(place.x, _boss.global_position.y, place.z)


func _land() -> void:
	var offset: Vector3 = (_boss.prey.global_position - _spot) * Vector3(1.0, 0.0, 1.0)
	var radius: float = _plan["mark"]["radius"]

	_is_over = true
	_roots.flare(MARK_COOLS)
	KnightCrater.open(_world, _spot, MARK_CRATER)
	KnightBolt.flash(_world, _spot, _color)

	for bolt in SKY_BOLTS:
		var way: Vector3 = Vector3.BACK.rotated(Vector3.UP, TAU * (bolt + randf()) / SKY_BOLTS)

		KnightBolt.from_sky(_world, _spot + way * SKY_ASIDE, _color)

	if offset.length() <= radius:
		_hurt(_plan["mark"]["energy"], offset)

	Destruction.play_sound_at(STRIKE, _spot, BURST_LOUD, _boss)
	Destruction.play_sound_at(THUNDER, _spot, BURST_LOUD, _boss)


## The hero alone, wherever he is, with the strength of the berserk.
func _hurt(energy: float, way: Vector3) -> void:
	var hero: Node3D = _boss.prey
	var chest: Vector3 = hero.global_position + Vector3.UP * BossStrike.STRIKE_HEIGHT
	var strike: Vector4 = Vector4(0.0, energy, 0.0, 0.0)

	if PlayerCombat.is_fallen(hero):
		return

	strike = BossStrike.angered(strike, BossCatalog.rage_of(_boss.boss_id, _boss.phase))
	Destruction.strike(
		Impact.new(
			chest,
			Vector3.UP if way.is_zero_approx() else way.normalized(),
			BossStrike.HIT_RADIUS,
			strike.y
		),
		_boss
	)
