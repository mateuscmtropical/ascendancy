class_name HeroMotion
extends RefCounted
## The hero's body on the move, over whatever clip plays: the trunk leans, twists and bobs with the
## stride (RunLean), the head looks where he goes or at the locked enemy (HeadLook) and the feet
## stand on slopes (SlopeFeet, TwoBoneIK3D, SoleTilt). The controller tells it each physics step
## how the body moves; without that (roll, mount, flight, a blow taken) every layer lets go by
## itself. The legs step by the real speed (StrideTree). Numbers in MotionTuning.
##
## Order in the skeleton: RunLean before the feet of HeroFeet, which keep the ground under it; the
## head and the slopes right after them; the blows of the trunk, the gestures, the spells and the
## grip of the left hand (CharacterModel, TwoHandGrip) stay last.

const TUNING: MotionTuning = preload("res://features/player/motion_tuning.tres")

## The holds with a buckler in the left hand alone.
const BUCKLER_HOLDS: Array[WeaponPoses.Hold] = [
	WeaponPoses.Hold.SHIELD, WeaponPoses.Hold.SHIELD_ONLY
]

## The moves between two steps lean the body themselves.
var shift: MoveShift = MoveShift.new()

var _skeleton: Skeleton3D
var _lean: RunLean
var _head: HeadLook
var _feet: SlopeFeet
var _fade: PoseFade
var _stride: StrideTree
var _hands: WeaponHands
var _step_speed: float = 0.0
var _fighter: UnarmedFighter
var _caster: SpellCaster


## After BodySway.follow: its tilt is shared between the whole body and the trunk. asked_speed is
## what the keys ask now (0 released), stance what the body shows.
func follow(
	player: PlayerController,
	model: CharacterModel,
	sway: BodySway,
	asked_speed: float,
	stance: PlayerController.Stance,
	delta: float
) -> void:
	if _skeleton != model.skeleton() or not is_instance_valid(_lean):
		_build(player, model)

	var is_acting: bool = _fighter.is_attacking() or _caster.is_casting() or shift.has_lean()
	var is_grounded: bool = player.is_on_floor()
	var front: Basis = model.global_basis
	var speed: float = Vector2(player.velocity.x, player.velocity.z).length()

	_lean.asked_speed = asked_speed
	_lean.has_buckler = _hands.is_armed() and _hands.hold() in BUCKLER_HOLDS
	_lean.follow(player.velocity, front, sway.lean, is_grounded, is_acting, delta)
	_head.follow(speed, front.z, _lean.turn_rate, _fighter.aim_point, is_acting)
	_feet.follow(player, is_grounded)

	var stride_speed: float = GroundGait.travelled_velocity(player).length()
	_step_speed = lerpf(
		_step_speed, stride_speed, 1.0 - exp(-delta / maxf(TUNING.speed_smoothing, 0.001))
	)
	_stride.follow(stance, _step_speed, _hands, _fade, TUNING.stride_blend)

	sway.body_share = 1.0 - _lean.weight
	sway.dip_seconds = TUNING.landing_seconds
	sway.dip_depth = TUNING.landing_depth


## The body takes these seconds from the pose it shows to the one that comes now, for a clip that is
## held on one of its frames: the player blends nothing into it.
func ease_pose(seconds: float) -> void:
	if is_instance_valid(_fade):
		_fade.start(seconds)


func _build(player: PlayerController, model: CharacterModel) -> void:
	var feet: Footwork = HeroFeet.of(model)

	_fighter = player.get_node(^"UnarmedFighter")
	_caster = player.get_node(^"SpellCaster")
	_hands = player.get_node(^"WeaponHands")

	if _stride == null:
		_stride = StrideTree.new()
		_stride.setup(model)

	_skeleton = model.skeleton()
	_lean = RunLean.new(TUNING)
	_head = HeadLook.new(TUNING)
	_feet = SlopeFeet.new(TUNING)
	_fade = PoseFade.new()

	_skeleton.add_child(_lean)
	_skeleton.move_child(_lean, 0)
	_skeleton.add_child(_fade)
	_skeleton.move_child(_fade, 0)
	feet.add_sibling(_head)
	feet.add_sibling(_feet.soles)
	feet.add_sibling(_feet.legs)
	feet.add_sibling(_feet)
	_feet.bind_legs()
