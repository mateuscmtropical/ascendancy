class_name KnightStormWake
extends Node3D
## The lightning that goes with the forsworn knight through his storm (owner, 2026-12-31, on the
## fight he gave as a model): it crackles along the great sword and trails behind its point, takes
## root in the floor under each cut and sets it on fire (owner, 2027-01-01: "na terceira fase
## combinar os 2"), falls out of the sky with him; where he springs from, his own shape stays
## behind, tied to him by a bolt; he hangs in the air on two legs of it; and the sword he holds up
## is lit by the sky and grows into a blade of light (KnightLance) that breaks where he falls. Read
## off the clip he plays, as KnightWake. Drawing only. Numbers of Claude, the owner chose none.

## Of each clip of the storm, how far (m) the roots go of each strike of it (KnightStormMoves says
## when). 0: there the floor breaks, and the roots and the fire are those of KnightWake.
const BITES: Dictionary[StringName, Array] = {
	&"storm_onset": [1.4, 1.2, 1.2, 1.3, 0.0],
	&"storm_fall": [1.3, 0.0],
	&"storm_step": [1.8, 1.8, 2.1],
	&"storm_snare": [],
	&"storm_verdict": [],
}
## The ones in which he leaves his shape where he springs from, at the start of each step.
const ECHOES: Array[StringName] = [&"storm_step"]
## When lightning falls on the point of the sword.
const SKY: Dictionary[StringName, float] = {&"storm_fall": 1.47, &"storm_verdict": 1.02}
## Between these seconds he stands in the air on two legs of lightning.
const LEGS: Dictionary[StringName, Vector2] = {&"storm_verdict": Vector2(0.5, 1.22)}
## From here to there the sword is a blade of light.
const LANCE: Dictionary[StringName, Vector2] = {&"storm_verdict": Vector2(1.02, 2.1)}
const FEET: Array[StringName] = [&"foot_l", &"foot_r"]
const CHEST_BONE: StringName = &"spine_03"
## Each leg is a bolt and a thinner one that winds round it.
const LEG_WIDTHS: Array[float] = [0.055, 0.03]
## The two go down to one place under him, this far (m) from its middle, and the roots they have
## there.
const LEG_ASIDE: float = 0.16
const LEG_ROOTS: float = 1.2
const TIE_WIDTH: float = 0.07
const TIE_SECONDS: float = 0.4
const CRACKLE_WIDTH: float = 0.022
## Bolts that jump out of the floor where the blade bites, and how wide the fire there is for each
## metre of the roots.
const SPITS: int = 3
const PYRE: float = 1.7
const GLARE: Vector2 = Vector2(6.0, 6.5)
const LOUD: float = 40.0
const SKY_LOUD: float = 260.0

var _model: KnightModel
var _body: Skeleton3D
var _sword: Node3D
var _tip: Node3D
var _color: Color
var _thread: KnightThread
var _crackle: KnightBolt
var _legs: Array[KnightBolt] = []
var _lance: KnightLance


func _init(model: KnightModel, body: Skeleton3D, sword: Node3D, color: Color) -> void:
	name = "KnightStormWake"
	_model = model
	_body = body
	_sword = sword
	_tip = sword.find_child(WeaponHands.BLADE_TIP_MARKER, true, false)
	_color = color
	_thread = KnightThread.new(color)
	sword.add_child(_thread)


## The berserk: all of it is of that colour.
func tint(color: Color) -> void:
	_color = color
	_thread.tint(color)


## A drawn frame later: the clip he is in, where it was and where it is. delta is 0 in the stop of a
## blow that landed.
func follow(clip: StringName, before: float, now: float, delta: float) -> void:
	var is_storm: bool = BITES.has(clip) and _tip.is_inside_tree()

	if _tip.is_inside_tree() and delta > 0.0:
		_thread.follow(_tip.global_position, is_storm and _sword.is_visible_in_tree(), delta)

	_run_along_the_blade(is_storm)
	_stand_on_light(LEGS.get(clip, Vector2.ZERO), before, now)
	_light_the_sword(LANCE.get(clip, Vector2.ZERO), before, now)

	if not is_storm:
		return

	for index: int in BITES[clip].size():
		if KnightWake.passes(KnightMoves.MOVES[clip]["strikes"][index].x, before, now):
			_bite(BITES[clip][index])

	for step: Vector3 in KnightMoves.MOVES[clip]["steps"] if clip in ECHOES else []:
		if KnightWake.passes(step.x, before, now):
			_leave_shape()

	if KnightWake.passes(SKY.get(clip, INF), before, now):
		KnightBolt.from_sky(self, _tip.global_position, _color)
		KnightBolt.flash(self, _under(_tip.global_position), _color)
		_sound(KnightStorm.THUNDER, _tip.global_position, SKY_LOUD)


func _run_along_the_blade(is_on: bool) -> void:
	if is_on and _crackle == null:
		_crackle = KnightBolt.hold(_sword, _along_the_blade, CRACKLE_WIDTH, _color)
	elif not is_on and _crackle != null:
		_crackle.let_go(0.2)
		_crackle = null


func _along_the_blade() -> PackedVector3Array:
	return [_sword.to_global(_tip.position * 0.18), _tip.global_position]


## The floor under a place of his.
func _under(spot: Vector3) -> Vector3:
	return Vector3(spot.x, _model.global_position.y - _model.risen, spot.z)


func _bite(reach: float) -> void:
	var spot: Vector3 = _under(_tip.global_position)

	if reach > 0.0:
		KnightRoots.spread(self, spot, reach, _color)
		KnightPyre.burst(self, spot, _model.global_basis.z, reach * PYRE, true)

	KnightBolt.glare(self, spot + Vector3.UP * 0.7, _color, GLARE)
	KnightBolt.spit(self, spot, _color, SPITS)
	_sound(KnightStorm.SNAP, spot, LOUD)


## His shape stays where he is now, and a bolt ties it to him as he goes.
func _leave_shape() -> void:
	var left: Vector3 = _chest()
	var tie: KnightBolt = KnightBolt.hold(
		self, func() -> PackedVector3Array: return [left, _chest()], TIE_WIDTH, _color
	)

	KnightGhost.leave(self, _body, _sword, _color)
	KnightRoots.spread(self, _under(left), LEG_ROOTS, _color, 1.0)
	_sound(KnightStorm.SNAP, left, LOUD)
	tie.let_go(TIE_SECONDS)


func _chest() -> Vector3:
	return _place_of(CHEST_BONE)


func _place_of(bone: StringName) -> Vector3:
	return _body.to_global(_body.get_bone_global_pose(_body.find_bone(bone)).origin)


func _stand_on_light(span: Vector2, before: float, now: float) -> void:
	if span != Vector2.ZERO and KnightWake.passes(span.x, before, now):
		for foot in FEET:
			for width in LEG_WIDTHS:
				_legs.append(KnightBolt.hold(self, _leg.bind(foot), width, _color))

		KnightRoots.spread(self, _leg(FEET[0])[1], LEG_ROOTS, _color)
		_sound(KnightStorm.SNAP, _under(_chest()), LOUD)

	if not _legs.is_empty() and (now >= span.y or now < span.x):
		for leg in _legs:
			leg.let_go(0.25)

		_legs.clear()


## From his foot to the floor under the middle of the two, a little to that side.
func _leg(foot: StringName) -> PackedVector3Array:
	var middle: Vector3 = (_place_of(FEET[0]) + _place_of(FEET[1])) * 0.5
	var side: float = 1.0 if foot == FEET[0] else -1.0
	var aside: Vector3 = _model.global_basis.x.normalized() * side * LEG_ASIDE

	return [_place_of(foot), _under(middle) + aside]


func _light_the_sword(span: Vector2, before: float, now: float) -> void:
	if span != Vector2.ZERO and KnightWake.passes(span.x, before, now):
		_lance = KnightLance.kindle(_sword, _color)

	if _lance != null and (now >= span.y or now < span.x):
		_lance.shatter(self)
		_lance = null


func _sound(what: AudioStream, spot: Vector3, loud: float) -> void:
	Destruction.play_sound_at(what, spot, loud, self)
