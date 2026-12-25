extends "res://tests/shots/fight_video.gd"
## One film per fighter, for the owner to judge every blow, legs and feet in the picture: the hero
## alone (--who=hero), the hero on a target that never strikes back (--who=target), or a creature
## (its name in Creature.Species, --role=<ArmorTactics role>, --archer) or a boss (its id in
## BossCatalog) that gives each blow it knows once, one after the other, then fights a few seconds
## as in the game. Recorded and cut as FightVideo's; --title=<name on the screen>, --only=<blows>.

const HERO_TAKES: Array[Dictionary] = [
	{
		"name": "still",
		"caption": "Parado: 12 golpes seguidos",
		"seconds": 7.4,
		"camera": Vector3(4.6, 1.15, 0.4),
		"presses": Vector3(0.5, 6.6, 0.15),
	},
	{
		"name": "front",
		"caption": "Parado, de frente",
		"seconds": 7.4,
		"camera": Vector3(2.6, 1.15, 3.8),
		"presses": Vector3(0.5, 6.6, 0.15),
	},
	{
		"name": "run",
		"caption": "Correndo",
		"seconds": 6.0,
		"camera": Vector3(4.9, 1.2, 0.5),
		"keys": "0.1:+move_forward 5.8:-move_forward",
		"presses": Vector3(0.7, 5.6, 0.15),
	},
	{
		"name": "walk",
		"caption": "Andando",
		"seconds": 5.6,
		"camera": Vector3(4.7, 1.2, 0.5),
		"keys": "0.1:+walk 0.1:+move_forward 5.3:-move_forward 5.3:-walk",
		"presses": Vector3(1.5, 4.0, 0.15),
	},
]
const TARGET_TAKES: Array[Dictionary] = [
	{
		"name": "close",
		"caption": "De perto: 12 golpes seguidos",
		"seconds": 7.4,
		"camera": Vector3(4.8, 1.2, 0.0),
		"away": 1.5,
		"presses": Vector3(0.5, 6.6, 0.15),
	},
	{
		"name": "charge",
		"caption": "Chega correndo e golpeia",
		"seconds": 6.4,
		"camera": Vector3(5.0, 1.25, 0.0),
		"away": 7.0,
		"keys": "0.1:+move_forward 1.6:-move_forward",
		"presses": Vector3(1.0, 5.2, 0.15),
	},
	{
		"name": "three",
		"caption": "De três quartos",
		"seconds": 7.4,
		"camera": Vector3(3.6, 1.3, -3.2),
		"away": 1.5,
		"presses": Vector3(0.5, 6.6, 0.15),
	},
]
const TARGET: String = "bandit_chief"
const PEOPLE_HEIGHT: float = 1.8
## A blow starts from this part of the way between its shortest and longest distance (m).
const REACH_SHARE: float = 0.35
const NEAREST: float = 1.3
const FURTHEST: float = 6.5
## Steps in before a blow at most this long (s); rest after it; no blow lasts longer.
const APPROACH_SECONDS: float = 0.9
const REST_SECONDS: float = 0.45
const BLOW_LIMIT: float = 9.0
const MOB_BLOW_LIMIT: float = 4.0
const FREE_SECONDS: float = 9.0
const HERO_HEALTH: float = 100000.0

## How fast (per second) the camera goes round to keep both fighters side on.
const ROUND_FOLLOW: float = 3.0
const VIEW_ALONE: float = 28.0
const VIEW_OF_TWO: float = 31.0
const WIDEST_VIEW: float = 62.0
const FAR_APART: float = 7.0
## Of the metres between the two, in views; the furthest (m) the camera stands.
const FRAME_SHARE: float = 0.31
const FURTHEST_EYE: float = 5.8
## Of the height of the foe, in views, with its weapon up.
const HEAD_ROOM: float = 0.45

var _is_free: bool = false
var _side_yaw: float = 0.0
## How much of the size of a big foe the view takes instead of the distance.
var _bigger: float = 1.0


func _process(delta: float) -> void:
	super(delta)

	if _foe == null or not is_instance_valid(_foe) or _is_free:
		return

	# It keeps its guard until it is told which blow to give.
	if _foe is Boss:
		(_foe as Boss)._pause = 1.0
		(_foe as Boss)._chain = 99
	else:
		_foe._cooldown = 1.0
		_foe._artist.longest = 1


func _run_takes(_wanted: PackedStringArray) -> void:
	var who: String = _argument("--who=", "hero")
	var combat: PlayerCombat = _player.get_node(^"PlayerCombat")

	combat.vitals.set_base_maximum(Vitals.Pool.HEALTH, HERO_HEALTH)

	if who in ["hero", "target"]:
		for take in HERO_TAKES if who == "hero" else TARGET_TAKES:
			await _play(_with_presses(take, who == "target"))

		return

	await _show_every_blow(who)


func _with_presses(take: Dictionary, has_target: bool) -> Dictionary:
	var played: Dictionary = take.duplicate()
	var keys: String = take.get("keys", "")
	var presses: Vector3 = take.get("presses", Vector3.ZERO)
	var at: float = presses.x

	while presses.z > 0.0 and at < presses.y:
		keys += " %.2f:*attack_punch" % at
		at += presses.z

	played["keys"] = keys
	played["fov"] = VIEW_OF_TWO if has_target else VIEW_ALONE
	played["caption"] = "%s\n%s" % [_argument("--title=", "Herói"), take["caption"]]

	if has_target:
		played["foe"] = TARGET

	return played


func _show_every_blow(who: String) -> void:
	var is_boss: bool = BossCatalog.BOSSES.has(StringName(who))
	var stage: Dictionary = {"boss" if is_boss else "foe": who, "away": 5.0}
	var ahead: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, _yaw)
	var phases: int = BossCatalog.of(StringName(who))["phases"] if is_boss else 1
	var shown: Array[StringName] = []

	_stand_a_foe(stage, _spot + ahead * 5.0)
	_widest = 1.0
	_take = {"camera": _camera_for(_foe.body_size())}
	_open_view(1.0)
	_foe_share = 0.6
	await _wait(Boss.RISE_SECONDS + 0.5 if is_boss else 2.5)

	for phase in range(1, phases + 1):
		if phase > 1:
			await _change_phase(phase)

		for move: StringName in _moves_of(phase):
			if move in shown or not _is_asked(move):
				continue

			shown.append(move)
			await _show_blow(move, shown.size())

	_is_free = true
	_set_apart(4.0)
	await _film("Lutando solto", "free", func() -> bool: return _seconds >= FREE_SECONDS)


func _is_asked(move: StringName) -> bool:
	var only: String = _argument("--only=", "")

	return only.is_empty() or String(move) in only.split(",")


func _moves_of(phase: int) -> Dictionary:
	if _foe is Boss:
		return BossCatalog.moves_in_phase((_foe as Boss).boss_id, phase)

	return _foe._artist._moves


func _change_phase(phase: int) -> void:
	var boss: Boss = _foe as Boss

	_set_apart(4.5)
	BossVow.start(boss)
	await _film(
		"Entra na fase %d" % phase,
		"phase%d" % phase,
		func() -> bool: return boss.state() != Boss.State.VOW
	)


func _show_blow(move: StringName, number: int) -> void:
	var info: Dictionary = _moves_of(99 if _foe is Boss else 1).get(move, {})
	var reach: Vector2 = info.get("range", Vector2(1.5, 1.5))
	var unit: float = 1.0 if _foe is Boss else _foe.size
	var away: float = clampf(lerpf(reach.x, reach.y, REACH_SHARE) * unit, NEAREST, FURTHEST)
	var begun: Array[float] = [INF]
	var ended: Array[float] = [INF]
	var limit: float = BLOW_LIMIT if _foe is Boss else MOB_BLOW_LIMIT

	_set_apart(away + 0.7)
	await _film(
		"%d. %s" % [number, String(move).replace("_", " ")],
		"%02d_%s" % [number, move],
		func() -> bool:
			var distance: float = _foe.global_position.distance_to(_player.global_position)

			if begun[0] == INF and (distance <= away or _seconds > APPROACH_SECONDS):
				begun[0] = _seconds
				_give(move)
			elif begun[0] < INF and ended[0] == INF and not _is_giving():
				ended[0] = _seconds

			return _seconds > minf(ended[0] + REST_SECONDS, limit)
	)


func _give(move: StringName) -> void:
	if _foe is Boss:
		(_foe as Boss)._start_move(move)

		return

	_foe._artist._chain = 0
	_foe._artist._begin(move)


func _is_giving() -> bool:
	if _foe is Boss:
		return (_foe as Boss).state() in [Boss.State.MOVE, Boss.State.OPEN]

	return _foe._artist.is_busy()


func _set_apart(away: float) -> void:
	var spot: Vector3 = _spot + Vector3.FORWARD.rotated(Vector3.UP, _yaw) * away

	_player.velocity = Vector3.ZERO
	_player.global_position = _spot
	spot.y = _terrain.height_at(spot.x, spot.z)
	_foe.global_position = spot
	_foe.look_at(_spot * Vector3(1, 0, 1) + Vector3.UP * spot.y, Vector3.UP, true)
	_focus = _spot.lerp(spot, _foe_share)
	_open_view(1.0)
	_side_yaw = _yaw


## Films until is_over says so; the cut leaves the setting up out.
func _film(caption: String, cut: String, is_over: Callable) -> void:
	var first: int

	_caption.text = "%s\n%s" % [_argument("--title=", "?"), caption]
	_seconds = 0.0
	await get_tree().process_frame
	first = Engine.get_process_frames()

	while not is_over.call():
		await get_tree().process_frame

	print("CUT %d %d %s" % [first, Engine.get_process_frames(), cut])


func _stand_a_foe(take: Dictionary, spot: Vector3) -> void:
	super(take, spot)
	_is_free = false
	_side_yaw = _yaw


## Circling, the two never hide each other: the side of the pair is the camera's.
func _place_camera() -> void:
	var course: float = _yaw
	var way: Vector3

	if _foe != null and is_instance_valid(_foe):
		way = _foe.global_position - _player.global_position
		_side_yaw = lerp_angle(
			_side_yaw,
			Vector3.FORWARD.signed_angle_to(way * Vector3(1, 0, 1), Vector3.UP),
			1.0 - exp(-ROUND_FOLLOW * get_process_delta_time())
		)
		_yaw = _side_yaw

	super()
	_yaw = course

	if _widest == 1.0:
		_open_view(1.0 - exp(-ROUND_FOLLOW * get_process_delta_time()))


## Behind the camera there are lamps and flower beds: the view opens instead of going further back.
func _open_view(share: float) -> void:
	var apart: float = (
		_foe.global_position.distance_to(_player.global_position) + _foe.body_size().x
	)
	var tall: float = _foe.body_size().y * HEAD_ROOM / _bigger
	var wide: float = maxf(maxf(minf(apart, FAR_APART) * FRAME_SHARE, tall), 1.0)
	var asked: float = 2.0 * rad_to_deg(atan(tan(deg_to_rad(VIEW_OF_TWO) * 0.5) * wide * _bigger))

	_camera.fov = lerpf(_camera.fov, minf(asked, WIDEST_VIEW), share)
	# too far apart for one picture, the one that strikes stays in it
	_foe_share = clampf(0.6 + (apart - FAR_APART) * 0.07, 0.6, 0.95)


func _dress(foe: Creature) -> void:
	var role: String = _argument("--role=", "")

	foe.is_archer = "--archer" in OS.get_cmdline_user_args()

	if role != "":
		foe.tactics = ArmorTactics.of_role(role, "")


## Side on, far enough for the whole of the bigger of the two.
func _camera_for(body: Vector2) -> Vector3:
	var tallest: float = maxf(body.y, PEOPLE_HEIGHT) / PEOPLE_HEIGHT
	var far: float = maxf(tallest, 0.8 + body.x * 0.5)

	_bigger = maxf(5.2 * far / FURTHEST_EYE, 1.0)

	return Vector3(minf(5.2 * far, FURTHEST_EYE), 1.35 * minf(tallest, 1.4), 0.3)
