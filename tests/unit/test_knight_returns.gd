extends GutTest
## Out of the last blow of a chain the forsworn knight does not stay in the pose it left him in
## (KnightReturns, BossFooting): he comes back to his guard as the clip draws it and
## walks. Owner, 2027-01-01: "talvez o boss demore demais na pose do ataque (...) na pose do ataque
## final de cada combo" and "não é encurtar a pose, e sim o tempo dela".

const STEP: float = 1.0 / 60.0
const CHAIN_ENDS: int = 99
## From the blow he is still (the hands and the hips slower than SLOW, m/s) for this long at most,
## and in so long he is walking (s). Before: up to 0.92 and 1.03, and 2.2 in his berserk.
const STILL: float = 0.3
const WALKS_BY: float = 0.8
const SLOW: float = 0.8
## He does not jump from one pose to the other: no hand goes faster than this as he walks off (m/s;
## it was 18).
const FASTEST_HAND: float = 5.0
const BONES: Array[StringName] = [&"hand_r", &"hand_l", &"pelvis"]

var _boss: Boss
var _hero: Node3D
var _player: AnimationPlayer
var _skeleton: Skeleton3D


func before_each() -> void:
	_hero = add_child_autofree(Node3D.new())
	_hero.position = Vector3(0.0, 0.0, 3.0)
	_boss = Boss.new(&"boss_2")
	_boss.prey = _hero
	_boss.ground = func(_x: float, _z: float) -> float: return 0.0
	_boss.seed_random(3)
	add_child_autofree(_boss)
	_boss.set_physics_process(false)
	_player = _boss._boss_body()._animation_player
	_skeleton = _boss._boss_body()._model._body.get_node(CharacterModel.SKELETON_PATH)


func test_every_blow_that_may_be_the_last_has_a_way_back() -> void:
	for blow: StringName in KnightMoves.MOVES:
		var move: Dictionary = KnightMoves.MOVES[blow]
		var clip: StringName = KnightMoves.clip_of(blow)

		if move.has("leads"):
			continue

		assert_true(KnightReturns.BY_CLIP.has(clip), blow)

		var back: Vector2 = KnightReturns.BY_CLIP.get(clip, Vector2.ZERO)

		assert_gt(back.x, move["strikes"][-1].x, "%s: after its last strike" % blow)
		assert_between(back.y, back.x + 0.1, _player.get_animation(clip).length, blow)


func test_he_leaves_the_pose_of_his_last_blow_at_once(
	blow: StringName = use_parameters(KnightMoves.MOVES.keys().filter(_may_be_the_last))
) -> void:
	for phase: int in KnightMoves.MOVES[blow]["phases"]:
		var seen: Dictionary = _after(blow, phase)

		assert_lt(seen["still"], STILL, "%s, phase %d: still for so long" % [blow, phase])
		assert_lt(seen["walks"], WALKS_BY, "%s, phase %d: walking by" % [blow, phase])
		assert_lt(seen["fastest"], FASTEST_HAND, "%s, phase %d: a hand" % [blow, phase])


func _may_be_the_last(blow: StringName) -> bool:
	return not KnightMoves.MOVES[blow].has("leads")


## He gives the blow as the last one of a chain: for how long he is still after it, when he walks
## and the fastest a hand goes as he walks off.
func _after(blow: StringName, phase: int) -> Dictionary:
	var move: Dictionary = KnightMoves.MOVES[blow]
	var last: float = move["strikes"][-1].x
	var was: Array = []
	var still: float = 0.0
	var longest: float = 0.0
	var walks: float = INF
	var fastest: float = 0.0
	var since: float = 0.0

	_boss.global_position = Vector3.ZERO
	_boss.phase = phase
	_boss._weapon = move["with"]
	_boss._boss_body().arm(_boss._weapon)
	_boss._enter(Boss.State.CHASE)
	_boss._start_move(blow)
	_boss._chain = CHAIN_ENDS

	while since < 1.5:
		_boss._physics_process(STEP)
		_player.advance(STEP)
		_boss._boss_body()._model._process(STEP)

		if _boss._boss_body()._fade != null:
			_boss._boss_body()._fade._process_modification_with_delta(STEP)

		if _boss._clock < last and _boss.state() == Boss.State.MOVE:
			continue

		var now: Array = BONES.map(_place_of)
		var speeds: Array = range(was.size()).map(
			func(index: int) -> float: return (now[index] as Vector3).distance_to(was[index]) / STEP
		)

		was = now
		since += STEP

		if speeds.is_empty():
			continue

		if walks == INF and String(_player.current_animation) == "Walk":
			walks = since

		still = still + STEP if speeds.max() < SLOW and walks == INF else 0.0
		longest = maxf(longest, still)

		if since >= walks and since < walks + 0.25:
			fastest = maxf(fastest, maxf(speeds[0], speeds[1]))

	return {"still": longest, "walks": walks, "fastest": fastest}


func _place_of(bone: StringName) -> Vector3:
	return _skeleton.get_bone_global_pose(_skeleton.find_bone(bone)).origin * _boss.size
