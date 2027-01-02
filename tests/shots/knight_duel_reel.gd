extends Node3D
## One blow of the forsworn knight filmed in his own hall with sound (Movie Maker): he runs from
## RUN_FROM metres at a hero who stands still and gives the blow asked for, once for each camera.
## The same run in any version of him: what a change did to the blow is seen side by side.
## Arguments: --blow=<move> [--then=<move>,...: what runs into it], [--takes=side,close,hero,miss,
## wide,eyes,lock,far,over] (hero: over the shoulder of the hero, both in the picture, as with the
## aim locked on him; wide: from the side of what is between the two, for what he throws; for who
## goes round the hero: eyes, the camera of the game itself with the aim locked on him, lock, over
## the shoulder and turning with him, far, with all of it, and over, from above, where what runs on
## the floor is seen),
## [--from=2.8: metres at which the blow starts, if not up close or in the middle of its reach],
## [--phase=2: that phase, the sword in his hands; 3: and burning].
## [--press=1.2: once he strikes, the hero walks up to that far from him, as who fights close].
## --duel começa à distância de --from e repete a semente do ritmo a cada tomada.
## --vow mostra a passagem da fase inicial para a seguinte antes da sequência (uma tomada).
## --phrases=cross_cuts,low_reap+wide_spin: several in one go instead of --blow and --then, each one
## for every camera and for as long as it takes ("CUES low_reap+wide_spin-side ...").
## [--after=2.5: how long he is still watched once the last blow of a phrase is over].
## --also: what comes after it is filmed next, in the same run, with arguments of its own; --name=x
## goes before the name of each of its takes ("CUES x_low_reap+wide_spin-side ...").
## Only his keep is raised, under the sky and the graphics of the game: it fits in a machine without
## a video card, and nothing is drawn between the takes.
## Prints "CUES take first_frame last_frame", "MARK what frame" for every blow that lands and "NEAR
## metres frame" for the closest the bones of the two came: less than two limbs is one in the other;
## "MARK walks frame" when he walks again after the last blow and "MARK rested frame" when his time
## open after it is over.

const OWNER_GRAPHICS: Dictionary = preload("res://tests/shots/action_bench.gd").OWNER_GRAPHICS
const TIME_OF_DAY: float = 0.18
const RUN_FROM: float = 13.0
const TAKE_SECONDS: float = 5.5
## How long he is still watched once the last blow of a phrase is over.
const AFTER_SECONDS: float = 0.7
## Seconds of standing before he comes, and the pause that keeps him from choosing a blow himself.
const STILL_SECONDS: float = 0.4
const LIGHT_SETTLES_SECONDS: float = 0.5
## A phrase that takes longer than this got stuck, and would be filmed for ever.
const LONGEST_SECONDS: float = 45.0
const NEVER: int = 1000
const CLOSE_BY: float = 2.8
const MISSES_BY: float = 6.0
const PRESS_SPEED: float = 3.0
## Farther than this (m) from bone to bone they do not touch.
const CLOSE: float = 0.6
## Faster than this (m/s) he is walking.
const WALKS_AT: float = 0.5
const HERO_SPOT: Vector3 = Vector3(156, 0, 298)
## The eye beside the way of the run: metres to the side and up, and how fast it goes after him.
const EYES_BY_TAKE: Dictionary[String, Vector3] = {
	"side": Vector3(6.6, 1.5, 48.0),
	"miss": Vector3(6.6, 1.5, 48.0),
	"close": Vector3(3.6, 1.3, 52.0),
	"wide": Vector3(9.5, 2.3, 68.0),
}
const EYE_EASE: float = 7.0
## Over the hero's shoulder: metres behind him, up and to the side, and how much of the way to the
## boss the eye looks at.
const SHOULDER: Vector4 = Vector4(3.6, 2.5, 1.5, 0.55)
const SHOULDER_VIEW: float = 62.0
## From afar: metres to the side of the hero and up, and the view with the two this near each other
## and this far apart (AFAR_GAPS).
const AFAR_BY_TAKE: Dictionary[String, Vector4] = {
	"far": Vector4(11.0, 3.8, 60.0, 60.0), "over": Vector4(8.5, 8.0, 34.0, 50.0)
}
const AFAR_GAPS: Vector2 = Vector2(2.5, 7.0)
## The takes seen with the eyes of the hero: in the others nobody sees the red of who is hit.
const TAKES_OF_THE_HERO: Array[String] = ["hero", "lock", "eyes"]

## The arguments of each round of takes, and of the one that is being filmed.
var _rounds: Array[Dictionary] = [{}]
var _arguments: Dictionary = {}
var _keep: Dungeon
var _boss: Boss
var _lens: Camera3D = Camera3D.new()
var _take: String = ""
var _way: Vector3
## Where the eye is turned to, for the takes that turn with him.
var _turned: Vector3
var _seen: Vector3
var _blow: StringName
var _next: PackedStringArray = []
var _vow_pending: bool
var _is_coming: bool = false
var _nearest: float = CLOSE
var _was_at: Vector3
var _has_walked: bool = false
var _has_rested: bool = false

@onready var _player: PlayerController = $Player
@onready var _aim: TargetLock = $Player/TargetLock


func _ready() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument == "--also":
			_rounds.append({})
		else:
			_rounds[-1][argument.get_slice("=", 0)] = argument.substr(argument.find("=") + 1)

	for setting: GameSettings.Setting in OWNER_GRAPHICS:
		GameSettings.choose(setting, OWNER_GRAPHICS[setting])

	get_viewport().disable_3d = true
	AudioServer.set_bus_mute(AudioServer.get_bus_index(&"Music"), true)
	(_player.find_children("*", "Vitals", true, false)[0] as Vitals).god_mode = true
	_player.is_input_enabled = false
	add_child(_lens)
	_raise_keep()
	_run.call_deferred()


## His place alone, at its spot of the world, with the day of the game standing still.
func _raise_keep() -> void:
	var places: Array[WildsPlace] = WildsPlace.all_of(FloorLayout.of_floor(1))
	var day: DayNightCycle = $DayNight

	_keep = Dungeon.make(
		places[places.find_custom(func(one: WildsPlace) -> bool: return one.boss_id == &"boss_2")],
		ArmorKeepPlan
	)
	add_child(_keep)
	_keep.follow_sky(day)
	day.time_scale = 0.0
	day.set_time_of_day(TIME_OF_DAY)
	add_child(WorldCompositor.new($WorldEnvironment, $Sun))


func _run() -> void:
	await _wake_him()

	for layer: CanvasLayer in find_children("*", "CanvasLayer", true, false):
		layer.visible = false

	for one in _rounds:
		_arguments = one
		_enter_phase(_asked("--phase", "1").to_int())

		for phrase in _asked("--phrases", _one_phrase()).split(","):
			for take in _asked("--takes", "side,close,hero").split(","):
				await _film(take, phrase.split("+"))

	get_tree().quit()


func _asked(argument: String, usual: String) -> String:
	return _arguments.get(argument, usual)


func _one_phrase() -> String:
	return "+".join([_asked("--blow", "")] + Array(_asked("--then", "").split(",", false)))


## He sits until the hero is inside; then he rises, and from then on he only does what he is told.
func _wake_him() -> void:
	_player.global_position = _keep.to_global(HERO_SPOT)
	_boss = _keep.station_boss(_player).boss
	_way = (_boss.room.middle - _player.global_position).normalized() * Vector3(1.0, 0.0, 1.0)
	_boss.landed.connect(_mark)

	while _boss.state() != Boss.State.CHASE:
		_player.global_position = _boss.room.middle - _way * RUN_FROM * 0.5
		await get_tree().physics_frame


func _enter_phase(phase: int) -> void:
	_boss.phase = phase
	_boss._weapon = KnightArms.DAGGERS if phase == 1 else KnightArms.SWORD
	_boss._boss_body().arm(_boss._weapon)

	var knight: KnightModel = _boss._boss_body()._model

	if phase == 3 and not knight.is_kindled():
		knight.kindle()


func _film(take: String, blows: PackedStringArray) -> void:
	var name_of_it: String = take
	var first: int

	if _arguments.has("--phrases"):
		name_of_it = "%s-%s" % ["+".join(blows), take]

	if _arguments.has("--name"):
		name_of_it = "%s_%s" % [_arguments["--name"], name_of_it]

	_is_coming = false
	_boss._enter(Boss.State.CHASE)
	_boss._boss_body().settle()
	_boss._pause = NEVER
	# straight at the hero: going round him, as he does while he waits, he never gets near enough
	_boss._footing.way = BossFooting.Way.PRESS
	_vow_pending = _arguments.has("--vow")
	var distance := RUN_FROM
	if _arguments.has("--duel"):
		# De perto, o chefe rodearia o herói sem nunca atingir a distância pedida.
		distance = _starts_from(StringName(blows[0])) - 0.05
		_boss._random.seed = 3012
	_boss.global_position = _boss.room.middle + _way * distance * 0.5
	_boss.global_rotation.y = atan2(-_way.x, -_way.z)
	_player.global_position = _boss.room.middle - _way * distance * 0.5
	_player.get_node("CharacterModel").global_rotation.y = atan2(_way.x, _way.z)
	_blow = StringName(blows[0])
	_next = blows.slice(1)
	_take = take
	(_player.get_node(^"HurtFlash") as HurtFlash)._edge.visible = take in TAKES_OF_THE_HERO
	_boss.set_physics_process(false)
	_turned = _way

	_place_eye(1.0)

	if take == "eyes":
		_player.make_camera_current()
		_aim._lock_on(_boss._boss_body())
	else:
		_lens.make_current()

	await get_tree().create_timer(1.2 - LIGHT_SETTLES_SECONDS).timeout
	get_viewport().disable_3d = false
	await get_tree().create_timer(LIGHT_SETTLES_SECONDS).timeout
	first = Engine.get_process_frames()
	await get_tree().create_timer(STILL_SECONDS).timeout
	_boss.set_physics_process(true)
	_is_coming = true
	_has_walked = false
	_has_rested = false
	await _played()
	print("CUES %s %d %d" % [name_of_it, first, Engine.get_process_frames()])
	_nearest = CLOSE
	_aim.release()
	get_viewport().disable_3d = true


## The seconds asked for, or until the last blow of the phrase is over and he stands again.
func _played() -> void:
	if _arguments.has("--seconds") or not _arguments.has("--phrases"):
		await (get_tree().create_timer(_asked("--seconds", str(TAKE_SECONDS)).to_float()).timeout)

		return

	var ticks_left: int = roundi(LONGEST_SECONDS * Engine.physics_ticks_per_second)

	while _blow != &"" or not _next.is_empty() or _boss.state() != Boss.State.CHASE:
		await get_tree().physics_frame
		ticks_left -= 1

		if ticks_left == 0:
			print("MARK stuck %d" % Engine.get_process_frames())

			return

	await get_tree().create_timer(_asked("--after", str(AFTER_SECONDS)).to_float()).timeout


func _physics_process(delta: float) -> void:
	if not _is_coming:
		return

	_measure()
	_watch_feet(delta)

	if _boss.state() == Boss.State.MOVE and _arguments.has("--press"):
		var short: float = maxf(_gap() - _asked("--press", "0").to_float(), 0.0)

		_player.global_position += _way * minf(short, PRESS_SPEED * delta)

	if _boss.state() == Boss.State.CHASE:
		_boss._pause = NEVER

		var ready_to_strike: bool = _arguments.has("--duel") or _gap() <= _starts_from(_blow)
		if _blow != &"" and ready_to_strike:
			if _vow_pending:
				_vow_pending = false
				BossVow.start(_boss)
				print("MARK phase %d %d" % [_boss.phase, Engine.get_process_frames()])
				return

			print("MARK %s starts %d" % [_blow, Engine.get_process_frames()])
			_boss._start_move(_blow)
			_blow = &""

			# he strikes the air: the hero is ahead of him still, out of reach
			if _take == "miss":
				_player.global_position -= _way * MISSES_BY

		return

	if _boss.state() == Boss.State.MOVE and _boss._strikes_done >= _boss._move["strikes"].size():
		_go_on()
	elif _boss.state() == Boss.State.OPEN and not _next.is_empty():
		_chain_next()


## How far from the hero (m) he gives that blow: up close, or in the middle of the reach of one that
## is thrown from afar.
func _starts_from(blow: StringName) -> float:
	var reach: Vector2 = KnightMoves.MOVES[blow]["range"] if blow != &"" else Vector2.ZERO
	var usual: float = CLOSE_BY if reach.x == 0.0 else (reach.x + reach.y) * 0.5

	return _asked("--from", str(usual)).to_float()


## Out of the blow into the next one asked for, when its own time comes; with none, he stops.
func _go_on() -> void:
	var stop: float = _boss._move["strikes"][-1].x + _boss._move.get("carry", Boss.CUT_SPAN.y)
	# his clock runs faster than the one of the game, and more so once the blow has landed
	var a_frame: float = maxf(_boss._tempo.step, 1.0 / Engine.physics_ticks_per_second)

	# no chain of his own choosing
	_boss._chain = NEVER

	if not _next.is_empty() and _boss.move_seconds() >= stop - 1.5 * a_frame:
		_chain_next()


func _chain_next() -> void:
	print("MARK %s chained %d" % [_next[0], Engine.get_process_frames()])
	_boss._start_move(StringName(_next[0]), true)
	_next.remove_at(0)


func _process(delta: float) -> void:
	if _take != "":
		_place_eye(minf(EYE_EASE * delta, 1.0))


func _place_eye(share: float) -> void:
	if _take == "eyes":
		return

	if _take == "hero":
		_look_over_shoulder(_way, share)

		return

	if _take == "lock" or AFAR_BY_TAKE.has(_take):
		_go_round_with_him(share)

		return

	var eye: Vector3 = EYES_BY_TAKE[_take]
	var ahead: float = 0.7 if _take != "wide" else _gap() * 0.5
	var seen: Vector3 = _boss.global_position - _way * ahead
	var spot: Vector3 = seen + _way.cross(Vector3.UP) * eye.x + Vector3.UP * eye.y

	_lens.fov = eye.z
	_lens.global_position = _lens.global_position.lerp(spot, share)
	_lens.look_at(_lens.global_position - _way.cross(Vector3.UP) * eye.x + Vector3.DOWN * 0.35)


func _gap() -> float:
	return _boss.global_position.distance_to(_player.global_position)


## The closest any bone of the trunk, the head and the legs of one comes to those of the other.
func _measure() -> void:
	for one in _joints(_player.get_node(^"CharacterModel")):
		for other in _joints(_boss):
			if one.distance_to(other) < _nearest:
				_nearest = one.distance_to(other)
				print("NEAR %.2f %d" % [_nearest, Engine.get_process_frames()])


## When he walks again, once the last blow asked for is over.
func _watch_feet(delta: float) -> void:
	var is_over: bool = _blow == &"" and _next.is_empty() and _boss.state() != Boss.State.MOVE
	var speed: float = _boss.global_position.distance_to(_was_at) / delta

	_was_at = _boss.global_position

	if is_over and not _has_walked and speed > WALKS_AT:
		_has_walked = true
		print("MARK walks %d" % Engine.get_process_frames())

	if is_over and not _has_rested and _boss.state() == Boss.State.CHASE:
		_has_rested = true
		print("MARK rested %d" % Engine.get_process_frames())


func _joints(root: Node) -> PackedVector3Array:
	var spots: PackedVector3Array = []

	for skeleton: Skeleton3D in root.find_children("*", "Skeleton3D", true, false):
		for bone in ["pelvis", "spine_03", "Head", "calf_l", "calf_r", "foot_l", "foot_r"]:
			if skeleton.find_bone(bone) >= 0:
				spots.append(
					(
						skeleton.global_transform
						* skeleton.get_bone_global_pose(skeleton.find_bone(bone)).origin
					)
				)

	return spots


func _mark(_strike: Vector4) -> void:
	print("MARK lands %d" % Engine.get_process_frames())


func _look_over_shoulder(way: Vector3, share: float) -> void:
	var hero: Vector3 = _player.global_position
	var spot: Vector3 = (
		hero - way * SHOULDER.x + Vector3.UP * SHOULDER.y + way.cross(Vector3.UP) * SHOULDER.z
	)

	_lens.fov = SHOULDER_VIEW
	_lens.global_position = _lens.global_position.lerp(spot, share)
	_lens.look_at(hero.lerp(_place_of_his(), SHOULDER.w) + Vector3.UP * 1.1)


## He goes round the hero and over him: the eye turns after him, or stands off and looks at both.
func _go_round_with_him(share: float) -> void:
	var hero: Vector3 = _player.global_position
	var offset: Vector3 = (_boss.global_position - hero) * Vector3(1.0, 0.0, 1.0)

	_turned = _turned.slerp(offset.normalized(), share) if offset.length() > 0.5 else _turned

	if _take == "lock":
		_look_over_shoulder(_turned, share)

		return

	var afar: Vector4 = AFAR_BY_TAKE[_take]
	var apart: float = inverse_lerp(AFAR_GAPS.x, AFAR_GAPS.y, hero.distance_to(_place_of_his()))

	_seen = _seen.lerp(hero.lerp(_place_of_his(), 0.45) + Vector3.UP * 1.3, share)
	_lens.fov = lerpf(_lens.fov, lerpf(afar.z, afar.w, clampf(apart, 0.0, 1.0)), pow(share, 1.5))
	_lens.global_position = hero + _way.cross(Vector3.UP) * afar.x + Vector3.UP * afar.y
	_lens.look_at(_seen)


## Where he is, with his leap.
func _place_of_his() -> Vector3:
	return _boss.global_position + Vector3.UP * (_boss._boss_body()._model as KnightModel).risen
