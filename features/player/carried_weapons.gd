class_name CarriedWeapons
extends Node
## The weapons on the hero's body, one for each hand: in the fist or stowed (WeaponMounts), the
## slide of a weapon from one place to the other, the scabbards that swing out of the legs' way and
## the ribbon each blade leaves. WeaponHands decides the grip; this only shows it.

## At the hand-over a weapon keeps the place and turn it had and slides into its new grip over this
## time: the buckler's boards turned 45 degrees in one frame (the hand reaches it from below).
const SETTLE_SECONDS: float = 0.15
## the bones a weapon can hang from and the legs the sheathed ones swing away from (SheathSwing)
const FOLLOWED_BONES: Array[StringName] = [
	WeaponHands.MAIN_BONE,
	WeaponHands.OFF_BONE,
	WeaponMounts.SHEATH_BONE,
	WeaponMounts.BACK_BONE,
	&"thigh_l",
	&"calf_l",
	&"foot_l",
	&"thigh_r",
	&"calf_r",
	&"foot_r",
]
## which hand the weapon on an attachment is for: the same sword can be in both
const HAND_META: StringName = &"hand"

## The arc the hero's blade leaves: wide, past the point, white where the blade is and golden where
## it was, thinner and fainter until it is gone in 0.3 s (the owner's reference video, 26/12: the
## feel, not its drawings). See-through toward the guard, or it is a white plate on the body.
## Numbers of Claude.
const TRAIL_COLOR: Color = Color(1.0, 0.97, 0.9, 0.7)
const TRAIL_AGED_COLOR: Color = Color(1.0, 0.5, 0.04)
const TRAIL_TAPER: float = 0.35
const TRAIL_INNER_SHARE: float = 0.35
const TRAIL_SECONDS: float = 0.28
const TRAIL_GLOW: float = 1.35
## The ribbon says which cut it was: (inner share, seconds, glow, how far past the point) of the
## last cut of a combo, of a held or running one, of a quick one and of a thrust. The held one is
## gone sooner: running, the hero went through it and it whitened his face.
const TRAIL_LAST: Vector4 = Vector4(0.3, 0.32, 1.7, 0.35)
const TRAIL_HEAVY: Vector4 = Vector4(0.3, 0.2, 1.7, 0.2)
const TRAIL_QUICK: Vector4 = Vector4(TRAIL_INNER_SHARE, TRAIL_SECONDS, TRAIL_GLOW, 0.1)
const TRAIL_THIN: Vector4 = Vector4(0.7, 0.16, 1.5, 0.0)
## The thin arcs that run beside the last cut of a combo (BladeTrail.echoes): two outside of the
## ribbon and one inside.
const LAST_ECHOES: Array[Vector3] = [
	Vector3(1.45, 1.5, 0.9), Vector3(1.6, 1.63, 0.6), Vector3(-0.05, 0.02, 0.7)
]
const NO_ECHOES: Array[Vector3] = []
const THRUSTS: Array[FighterMoves.Move] = [
	FighterMoves.Move.THRUST,
	FighterMoves.Move.THRUST_LONG,
	FighterMoves.Move.STAB_QUICK,
	FighterMoves.Move.THRUST_RUNNING,
	FighterMoves.Move.GREAT_THRUST,
	FighterMoves.Move.GREAT_THRUST_LONG,
	FighterMoves.Move.GREAT_STAB,
	FighterMoves.Move.GREAT_THRUST_RUNNING,
	FighterMoves.Move.TWIN_THRUST,
	FighterMoves.Move.TWIN_JAB,
	FighterMoves.Move.TWIN_LUNGE,
	FighterMoves.Move.TWIN_STAB,
	FighterMoves.Move.DRIVING_THRUST,
]

var main_trail: BladeTrail = BladeTrail.new()
var off_trail: BladeTrail = BladeTrail.new()
var _trails: Dictionary[ItemCatalog.Slot, BladeTrail] = {
	ItemCatalog.Slot.MAIN_HAND: main_trail, ItemCatalog.Slot.OFF_HAND: off_trail
}

var _model: CharacterModel
var _held: Array[Node3D] = []
## The power that comes off the blades that have it: [BladeEnergy, its ribbon, whether in the hand].
var _energies: Array[Array] = []
## The right hand's weapon hangs at the left hip, the left hand's at the right one.
var _main_swing: SheathSwing = SheathSwing.new()
var _off_swing: SheathSwing = SheathSwing.new(SheathSwing.RIGHT_LEG)
## Weapons sliding into their new place: [weapon, local transform it started from, grip transform].
var _settling: Array[Array] = []
var _settle_progress: float = 1.0
## The hands with a sword that burns (SwordFire).
var _burning: Array[ItemCatalog.Slot] = []
## One empty attachment per bone a weapon can hang from: where that bone was after the modifiers
## (the overlay of draw and sheathe) in the last frame; the skeleton's own pose comes before them.
var _anchors: Dictionary[StringName, BoneAttachment3D] = {}


func setup(model: CharacterModel) -> void:
	_model = model

	for trail: BladeTrail in [main_trail, off_trail]:
		trail.color = TRAIL_COLOR
		trail.aged_color = TRAIL_AGED_COLOR
		trail.taper = TRAIL_TAPER
		trail.inner_share = TRAIL_INNER_SHARE
		trail.life_seconds = TRAIL_SECONDS
		trail.is_soft_inside = true
		trail.shine(TRAIL_GLOW)

	add_child(main_trail)
	add_child(off_trail)


## Whether the body has none of the weapons on it: not placed yet, or gone with an old skeleton.
func are_missing() -> bool:
	return _held.is_empty() or not _held.all(is_instance_valid)


## Puts both weapons ("" for none) where they go, in place of the ones there.
func place(
	main_weapon: String,
	is_main_in_hand: bool,
	off_weapon: String,
	is_off_in_hand: bool,
	is_off_a_shield: bool
) -> void:
	var off_stow: Callable = WeaponMounts.sling if is_off_a_shield else WeaponMounts.sheathe_right
	var off_grip: Basis = (
		WeaponHands.OFF_GRIP_BASIS if is_off_a_shield else WeaponHands.MAIN_GRIP_BASIS
	)
	var main: Node3D
	var off: Node3D

	# Changing body takes the skeleton and the weapons with it: nothing to let go of then.
	for attachment in _held.filter(is_instance_valid):
		attachment.queue_free()

	_held.clear()

	# made ahead of the first hand-over, so they already follow their bones when it comes
	FOLLOWED_BONES.map(_anchor)

	off = _mount(off_weapon, is_off_in_hand, off_stow, WeaponHands.OFF_BONE, off_grip)
	main = _mount(
		main_weapon,
		is_main_in_hand,
		WeaponMounts.sheathe,
		WeaponHands.MAIN_BONE,
		WeaponHands.MAIN_GRIP_BASIS
	)
	_watch_points(
		main if is_main_in_hand else null, off if is_off_in_hand and not is_off_a_shield else null
	)
	_hang(_main_swing, main_weapon, null if is_main_in_hand else main, false)
	_hang(
		_off_swing,
		"" if is_off_a_shield else off_weapon,
		null if is_off_in_hand or is_off_a_shield else off,
		true
	)
	var has_tide: bool = is_main_in_hand and main_weapon == "tidewake"
	main_trail.color = TidewakeSpray.SURF if has_tide else TRAIL_COLOR
	main_trail.aged_color = TidewakeSpray.DEEP if has_tide else TRAIL_AGED_COLOR

	if has_tide and main != null:
		TidewakeSpray.mount(main, _model)

	_light_up(main_trail, main_weapon, main if is_main_in_hand else null)
	_light_up(off_trail, off_weapon, off if is_off_in_hand else null)

	_draw_ribbon_of(main_trail, main if is_main_in_hand else null)
	_draw_ribbon_of(off_trail, off if is_off_in_hand and not is_off_a_shield else null)
	(
		_energies
		. assign(
			[
				[BladeEnergy.of(main), main_trail, is_main_in_hand],
				[BladeEnergy.of(off), off_trail, is_off_in_hand],
			]
		)
	)


## The sword that burns does it in his hand too, and its cut is of fire (SwordFire).
func _light_up(trail: BladeTrail, weapon_name: String, weapon: Node3D) -> void:
	var hand: ItemCatalog.Slot = _trails.find_key(trail)
	var is_burning: bool = weapon != null and SwordFire.is_on(weapon_name)

	_burning.erase(hand)
	SwordFire.wrap_ribbon(trail, is_burning)

	if is_burning and SwordFire.mount(weapon, _model, hand) != null:
		_burning.append(hand)


## The weapons change place: `place_again` puts them there and each one slides in from where it was.
func hand_over(place_again: Callable) -> void:
	var before: Dictionary[String, Transform3D] = {}

	for attachment in _held.filter(_is_weapon):
		# Trocado o corpo neste quadro, as armas do antigo já não estão em lugar nenhum.
		if attachment.is_inside_tree():
			before[_name_of(attachment)] = WeaponMounts.weapon_of(attachment).global_transform

	place_again.call()
	_settling.clear()
	_settle_progress = 0.0

	for attachment in _held.filter(_is_weapon):
		_start_settle(attachment as BoneAttachment3D, before)


func advance(delta: float, is_switching: bool) -> void:
	var step: StringName = &"" if is_switching else _model.current_animation()
	var is_held: bool = HitFreeze.is_held(_model.get_parent())
	var is_rider_free: bool

	# The blow that landed holds the arm: what its blades left in the air (the ribbons) waits too.
	process_mode = PROCESS_MODE_DISABLED if is_held else PROCESS_MODE_INHERIT
	_advance_settle(delta)
	is_rider_free = is_switching or _settle_progress < 1.0
	_main_swing.advance(_anchor, delta, is_rider_free)
	_off_swing.advance(_anchor, delta, is_rider_free)
	_model.body_accents().left_arm_out = _main_swing.arm_out(step, delta)
	_model.body_accents().right_arm_out = _off_swing.arm_out(step, delta)


## The ribbons run while the blow cuts, each on the blade that strikes in it, and its power flares.
func cut(fighter: UnarmedFighter, is_cutting: bool) -> void:
	var blades: Array = UnarmedFighter.BLADES_BY_ATTACK.get(fighter.current_attack(), [])

	if is_cutting and not (main_trail.is_cutting_now() or off_trail.is_cutting_now()):
		_shape_ribbons(ribbon_of(fighter))

	if is_cutting and TidewakeMove.applies(fighter):
		main_trail.inner_share = 0.21
		main_trail.life_seconds = 0.18
		main_trail.shine(1.75)

	for hand in _burning:
		SwordFire.shape_ribbon(_trails[hand])

	for hand in _trails:
		if is_cutting and blades.has(hand):
			_trails[hand].lag_seconds = _lag_of(fighter, hand)
			_trails[hand].start_cut()
		else:
			_trails[hand].stop_cut()

	for entry in _energies:
		if is_instance_valid(entry[0]):
			entry[0].power = BladeEnergy.power_of(entry[2], entry[1].is_cutting_now())


## How long (s) after the first blade of this blow that of `hand` is on its way.
static func _lag_of(fighter: UnarmedFighter, hand: ItemCatalog.Slot) -> float:
	var move: FighterMoves.Move = fighter.current_move()
	var pace: float = maxf(fighter.animation_speed_of(move), 0.01)

	return FlowClips.lag_of(fighter.animation_of(move), hand) / pace


## How the ribbon of the blow of now looks.
static func ribbon_of(fighter: UnarmedFighter) -> Vector4:
	if fighter.is_combo_end:
		return TRAIL_LAST

	if FighterMoves.HEAVY_MOVES.has(fighter.current_move()):
		return TRAIL_HEAVY

	return TRAIL_THIN if THRUSTS.has(fighter.current_move()) else TRAIL_QUICK


func _shape_ribbons(look: Vector4) -> void:
	for trail: BladeTrail in [main_trail, off_trail]:
		trail.inner_share = look.x
		trail.life_seconds = look.y
		trail.shine(look.z)
		trail.overreach = look.w
		trail.echoes = LAST_ECHOES if look == TRAIL_LAST else NO_ECHOES


## The power of the right hand's blade, null if it has none.
func main_energy() -> BladeEnergy:
	return _energies[0][0] if not _energies.is_empty() else null


## The blade at the start of this cut and now (BladeTrail.sweep), the right one's if both cut.
func blade_sweep() -> PackedVector3Array:
	var sweep: PackedVector3Array = main_trail.sweep()

	return off_trail.sweep() if sweep.is_empty() else sweep


func _mount(
	weapon: String, is_in_hand: bool, stow: Callable, bone: StringName, grip: Basis
) -> Node3D:
	var mounted: Node3D = WeaponMounts.mount(_model, weapon, is_in_hand, stow, bone, grip)

	if mounted != null:
		_held.append(mounted.get_parent())
		mounted.get_parent().set_meta(HAND_META, bone)

	return mounted


## The blades in the hands stay over the ground (PointGuard).
func _watch_points(main: Node3D, off: Node3D) -> void:
	var points: PointGuard = HeroFeet.of(_model).points

	points.watch(WeaponHands.MAIN_BONE, main)
	points.watch(WeaponHands.OFF_BONE, off)


## The scabbard on the belt for a sword, in the hand or sheathed; the swing moves both.
func _hang(swing: SheathSwing, weapon: String, sheathed: Node3D, is_right_hip: bool) -> void:
	var scabbard: BoneAttachment3D

	if not WeaponHands.SCABBARD_WEAPONS.has(weapon):
		swing.follow(null if WeaponMounts.BACK_WEAPONS.has(weapon) else sheathed)
		return

	scabbard = WeaponMounts.scabbard(_model, weapon, is_right_hip)
	_held.append(scabbard)
	swing.follow(
		WeaponMounts.weapon_of(scabbard),
		WeaponMounts.SCABBARD_MARKERS[WeaponHands.GRIP_MARKER],
		WeaponMounts.SCABBARD_MARKERS[WeaponHands.BLADE_TIP_MARKER]
	)

	if sheathed != null:
		swing.carry(sheathed)


func _draw_ribbon_of(trail: BladeTrail, weapon: Node3D) -> void:
	if weapon == null:
		trail.follow(null, null)
		return

	trail.follow(
		weapon.find_child(WeaponHands.BLADE_BASE_MARKER, true, false),
		weapon.find_child(WeaponHands.BLADE_TIP_MARKER, true, false)
	)


## A weapon's attachment, not the scabbard's (which never changes place).
func _is_weapon(attachment: Node3D) -> bool:
	return (
		is_instance_valid(attachment)
		and not WeaponMounts.weapon_of(attachment).has_meta(WeaponMounts.SCABBARD_META)
	)


## Which weapon of which hand: the one that slides from its old place to the new one.
func _name_of(attachment: Node3D) -> String:
	var weapon: Node3D = WeaponMounts.weapon_of(attachment)

	return "%s %s" % [attachment.get_meta(HAND_META), weapon.scene_file_path]


## The weapon starts where it was (read on the bone's pose now, before the attachment follows it).
func _start_settle(attachment: BoneAttachment3D, before: Dictionary[String, Transform3D]) -> void:
	var weapon: Node3D = WeaponMounts.weapon_of(attachment)
	var bone: Transform3D = _anchor(attachment.bone_name).global_transform

	if not before.has(_name_of(attachment)):
		return

	var start: Transform3D = bone.affine_inverse() * before[_name_of(attachment)]

	_settling.append([weapon, start, _nearest_look(weapon, start)])
	weapon.transform = start


## The grip transform, or for the buckler (round, its boards the same either way up) the same turned
## half round its face if that is nearer: settling the long way, it spun 135 degrees on the back.
func _nearest_look(weapon: Node3D, start: Transform3D) -> Transform3D:
	var grip: Vector3 = weapon.find_child(WeaponHands.GRIP_MARKER, true, false).position
	var half_turn: Transform3D = (
		Transform3D(Basis.IDENTITY, grip)
		* Transform3D(Basis(Vector3.BACK, PI), Vector3.ZERO)
		* Transform3D(Basis.IDENTITY, -grip)
	)
	var turned: Transform3D = weapon.transform * half_turn
	var start_turn: Quaternion = start.basis.get_rotation_quaternion()
	var is_buckler: bool = weapon.find_child(WeaponHands.BLADE_TIP_MARKER, true, false) == null
	var is_nearer: bool = (
		start_turn.angle_to(turned.basis.get_rotation_quaternion())
		< start_turn.angle_to(weapon.transform.basis.get_rotation_quaternion())
	)

	return turned if is_buckler and is_nearer else weapon.transform


func _anchor(bone: StringName) -> BoneAttachment3D:
	# Trocado o corpo, as âncoras do esqueleto antigo ainda valem até o fim do quadro.
	if (
		not is_instance_valid(_anchors.get(bone))
		or _anchors[bone].get_parent() != _model.skeleton()
	):
		_anchors[bone] = BoneAttachment3D.new()
		_anchors[bone].bone_name = bone
		_model.skeleton().add_child(_anchors[bone])

	return _anchors[bone]


func _advance_settle(delta: float) -> void:
	if _settle_progress >= 1.0:
		return

	_settle_progress = minf(_settle_progress + delta / SETTLE_SECONDS, 1.0)

	for entry in _settling.filter(func(item: Array) -> bool: return is_instance_valid(item[0])):
		var weapon: Node3D = entry[0]
		weapon.transform = (entry[1] as Transform3D).interpolate_with(
			entry[2], smoothstep(0.0, 1.0, _settle_progress)
		)
