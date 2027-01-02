class_name StrideTree
extends AnimationTree
## The legs on the ground by the real speed of the body and not by the key: a BlendSpace1D goes from
## the rest to the walk, the run and the sprint, each point at the speed (m/s) its clip shows best,
## and a TimeScale on each one gives all of them the same cycle, as long as the ground the
## blended step covers takes. So the foot on the ground does not slide, and between two speeds there
## is a step in between instead of a cut from one clip to the other.
## It only shows while the AnimationPlayer has a step clip: the player keeps the clock (pace, phase,
## hit freeze) and everything that asks for another clip (blow, roll, jump) gets the body at once,
## PoseFade easing the change.

enum Point { REST, WALK, RUN, SPRINT }

const SPACE: StringName = &"stride"
const SPACE_PARAMETER: StringName = &"parameters/stride/blend_position"
const PARAMETER: String = "parameters/stride/%s/%s"
const POINT_NAMES: Array[String] = ["rest", "walk", "run", "sprint"]
const POINT_BY_STANCE: Dictionary[PlayerController.Stance, Point] = {
	PlayerController.Stance.WALK: Point.WALK,
	PlayerController.Stance.RUN: Point.RUN,
	PlayerController.Stance.SPRINT: Point.SPRINT,
}
const STANCE_BY_POINT: Array[PlayerController.Stance] = [
	PlayerController.Stance.IDLE,
	PlayerController.Stance.WALK,
	PlayerController.Stance.RUN,
	PlayerController.Stance.SPRINT,
]
## The speed (m/s) where each clip shows alone: the hero's in each gait.
const SPEEDS: Array[float] = [0.0, 1.6, 5.2, 8.2]
## Where the run and the sprint of the same name are, with the steps of a runner
## (tools_src/hero_strides.py): as long as the old ones and in the same step, so the player goes on
## with those and only the legs shown are these.
const OWN: String = "moves/"
## Cycle (s) of each clip and the ground (m) its feet cover in it, the same in every grip but for
## the walk with two weapons (ground_of): at his speeds a stride takes 0.7 s in the run and 0.58 s
## in the sprint.
const CYCLES: Array[float] = [0.0, 4.0 / 3.0, 14.0 / 15.0, 2.0 / 3.0]
const GROUNDS: Array[float] = [0.0, 1.373, 3.64, 4.76]
## Where in its cycle each clip has the left foot furthest ahead.
const PHASES: Array[float] = [0.0, 0.053, 0.89, 0.913]
## Against a wall the body stands with the keys down: the cycle is that of the slowest step.
const SLOWEST: float = 0.01

var _model: CharacterModel
var _player: AnimationPlayer
var _fade: PoseFade
var _clip: StringName
var _clips: Array[AnimationNodeAnimation] = []
var _speed: float = 0.0
## The physics step of the last follow.
var _told_at: int = -1


func _init() -> void:
	var root: AnimationNodeBlendTree = AnimationNodeBlendTree.new()
	var space: AnimationNodeBlendSpace1D = AnimationNodeBlendSpace1D.new()

	name = &"StrideTree"
	active = false
	# The last to pose the body in a frame: a clip asked in it (the hands put the sword away) has the
	# player pose it on the spot.
	process_priority = 1
	callback_mode_process = ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	space.min_space = 0.0
	space.max_space = SPEEDS[-1]
	space.sync_mode = AnimationNodeBlendSpace1D.SYNC_MODE_INDEPENDENT

	for point in SPEEDS.size():
		var step: AnimationNodeBlendTree = AnimationNodeBlendTree.new()
		var clip: AnimationNodeAnimation = AnimationNodeAnimation.new()

		step.add_node(&"clip", clip)
		step.add_node(&"seek", AnimationNodeTimeSeek.new())
		step.add_node(&"pace", AnimationNodeTimeScale.new())
		step.connect_node(&"seek", 0, &"clip")
		step.connect_node(&"pace", 0, &"seek")
		step.connect_node(&"output", 0, &"pace")
		space.add_blend_point(step, SPEEDS[point], -1, StringName(POINT_NAMES[point]))
		_clips.append(clip)

	root.add_node(SPACE, space)
	root.connect_node(&"output", 0, SPACE)
	tree_root = root


## Beside the AnimationPlayer of model, after it.
func setup(model: CharacterModel) -> void:
	_model = model
	_player = model.get_node(^"AnimationPlayer")
	model.add_child(self)
	root_node = get_path_to(_player.get_node(_player.root_node))
	anim_player = get_path_to(_player)
	model.body_built.connect(stop)


## The legs show the step for speed (m/s, already smoothed) if the player is on the step of stance
## of these hands. fade: the pose layer of the skeleton of now, fade_seconds: how long to come in.
func follow(
	stance: PlayerController.Stance,
	speed: float,
	hands: WeaponHands,
	fade: PoseFade,
	fade_seconds: float
) -> void:
	var clip: StringName = _model.current_animation()
	var is_step: bool = POINT_BY_STANCE.has(stance) and not _model.is_held

	_fade = fade
	_speed = speed
	_told_at = Engine.get_physics_frames()

	# Between two steps (MoveShift) the body is in a clip that is played once.
	is_step = is_step and MoveShift.is_passing(_model, clip)

	if not is_step or clip != hands.clip_for(PlayerController.ANIMATION_BY_STANCE[stance]):
		stop()

		return

	if not active or clip != _clip:
		_start(clip, POINT_BY_STANCE[stance], hands, fade_seconds)

	set(SPACE_PARAMETER, speed)
	_pace(POINT_BY_STANCE[stance])


func _process(delta: float) -> void:
	if not active:
		return

	# Another clip between two physics steps may be another step: the next one says it (follow).
	if _model.current_animation() != _clip and Engine.get_physics_frames() > _told_at:
		stop()

		return

	# A hit freeze holds the player: the legs wait with it.
	if _player.active:
		advance(delta)


## The body goes back to the player (whatever clip it has now).
func stop() -> void:
	if not active:
		return

	active = false

	if is_instance_valid(_fade):
		_fade.start(HeroMotion.TUNING.stride_release)


## The pace of the clip of stance (against its own time) at which the feet do not slide with the
## body at speed (m/s); 0 = a stance without steps. clip: the one the player has, for its weapons.
static func pace_at(stance: PlayerController.Stance, speed: float, clip: StringName = &"") -> float:
	if not POINT_BY_STANCE.has(stance):
		return 0.0

	return CYCLES[POINT_BY_STANCE[stance]] / cycle_at(speed, clip)


## Seconds of a whole cycle (two steps) of the blended step at speed (m/s).
static func cycle_at(speed: float, clip: StringName = &"") -> float:
	var next: int = 1

	speed = maxf(speed, SLOWEST)

	while next < SPEEDS.size() - 1 and speed > SPEEDS[next]:
		next += 1

	var share: float = clampf(inverse_lerp(SPEEDS[next - 1], SPEEDS[next], speed), 0.0, 1.0)
	var slower: float = ground_of(next - 1 as Point, clip)

	return lerpf(slower, ground_of(next as Point, clip), share) / speed


## The ground (m) a cycle of point covers for who has this clip: with two weapons, or a great sword,
## he walks in longer steps.
static func ground_of(point: Point, clip: StringName) -> float:
	if point == Point.WALK and clip.begins_with(TwinPoses.LIBRARY):
		return TwinPoses.WALK_GROUND

	if point == Point.WALK and clip.begins_with(GreatPoses.LIBRARY):
		return GreatPoses.WALK_GROUND

	return GROUNDS[point]


## Where (s) the clip of stance starts so the feet go on from the step of previous; 0 from anything
## that is not a step.
static func carried_seconds(
	model: CharacterModel, previous: PlayerController.Stance, stance: PlayerController.Stance
) -> float:
	if not POINT_BY_STANCE.has(previous) or not POINT_BY_STANCE.has(stance):
		return 0.0

	return seconds_at(
		POINT_BY_STANCE[stance], model.animation_phase() - PHASES[POINT_BY_STANCE[previous]]
	)


## Seconds into the clip of point with the stride at stride_phase (0 = left foot furthest ahead).
static func seconds_at(point: Point, stride_phase: float) -> float:
	return fposmod(stride_phase + PHASES[point], 1.0) * CYCLES[point]


func _start(clip: StringName, point: Point, hands: WeaponHands, fade_seconds: float) -> void:
	var stride_phase: float = _model.animation_phase() - PHASES[point]

	_clip = clip
	_fade.start(fade_seconds)

	for index in POINT_NAMES.size():
		_clips[index].animation = _shown(
			hands.clip_for(PlayerController.ANIMATION_BY_STANCE[STANCE_BY_POINT[index]])
		)

		if index != Point.REST:
			set(
				PARAMETER % [POINT_NAMES[index], "seek/seek_request"],
				seconds_at(index as Point, stride_phase)
			)

	active = true


## The steps with a great sword are all its own, though its sprint has the name of the one with
## empty hands.
func _shown(clip: StringName) -> StringName:
	if clip.begins_with(GreatPoses.LIBRARY):
		return clip

	var own: StringName = StringName(OWN + clip.get_file())

	return own if _player.has_animation(own) else clip


func _pace(point: Point) -> void:
	var cycles_a_second: float = _player.speed_scale / CYCLES[point]

	for index in range(1, POINT_NAMES.size()):
		set(PARAMETER % [POINT_NAMES[index], "pace/scale"], cycles_a_second * CYCLES[index])
