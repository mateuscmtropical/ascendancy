class_name EclipseMotion
extends Node3D
## The invocation, the two coils and the follow-through of the hand. The last stroke
## may spend the last drop of mana at impact. Its blade still finishes the arc.

const CALL: AudioStream = preload("res://art/audio/fireball_over_throw.wav")
const DRAW: AudioStream = preload("res://art/audio/cleave_slash.tres")
const FADE: float = 0.55
const AFTER: float = 0.52
## When the hands part and the steel shows.
const TOUCH: float = EclipsePose.MET + EclipsePose.GATHER
## The end of a charged blow is held this much longer (s): the arm out, the point to the ground.
const HELD: Array[float] = [0.0, 0.16, 0.16, 0.42]
## The light the sword throws: at rest, what the charge adds, and how far (m).
const LIGHT: Vector2 = Vector2(0.9, 1.7)
const LIGHT_REACH: float = 6.5
## How fast the strokes of ink wind round him (rad/s) and how far they open with the charge.
const SWIRL_SPEED: float = 0.55
const SWIRL_OPENS: float = 0.3
## How much of him is seen through the fire that stands between him and the eye.
const WINDOW: float = 0.95
## What is left of the fire round him while the end of a blow is held: the blow is what is seen.
const CALM: float = 0.45
const ARC_AT_HIT: Array[float] = [0.57, 0.91, 0.56, 0.92]

var blade: EclipseBlade = EclipseBlade.new()
var aura: BlackFire = BlackFire.new()
var swirl: BlackInk = BlackInk.new()
var hearth: BlackFire = BlackFire.new(BlackFire.Kind.GROUND)
var light: OmniLight3D = OmniLight3D.new()
var pose: EclipsePose
var _model: CharacterModel
var _trail: BladeTrail = BladeTrail.new()
var _tip: Node3D = Node3D.new()
var _fading: bool = false
var _presence: float = 0.0
var _strength: float = 0.0
var _after: float = INF
var _dodge: PlayerDodge
var _stagger: PlayerStagger
var _bent: float = 0.0
var _seconds: float = 0.0


func setup(model: CharacterModel) -> void:
	_model = model
	_dodge = model.get_node(^"../PlayerDodge")
	_stagger = model.get_node(^"../PlayerStagger")
	_model.body_built.connect(_join_skeleton)
	_model.posed.connect(_in_hand)
	add_child(blade)
	blade.add_child(_tip)
	_tip.position = Vector3.UP * EclipseBlade.TIP
	blade.visible = false
	add_child(aura)
	add_child(swirl)
	add_child(hearth)
	light.light_color = BlackFire.LIGHT
	light.omni_range = LIGHT_REACH
	light.position.y = 0.7
	blade.add_child(light)
	_trail.follow(blade, _tip)
	_trail.inner_share = 0.19
	_trail.taper = 0.7
	_trail.life_seconds = 0.21
	_trail.color = Color(0.014, 0.002, 0.035, 0.96)
	_trail.aged_color = Color(0.05, 0.004, 0.12, 0.0)
	_trail.echoes = [Vector3(0.97, 1.0, 1.0), Vector3(1.05, 1.065, 0.9)]
	add_child(_trail)
	set_process(false)


func summon() -> void:
	visible = true
	set_process(true)
	_fading = false
	_presence = 1.0
	_strength = 0.0
	_after = INF
	_bent = 0.0
	_join_skeleton()
	pose.age = 0.0
	pose.wind = 0.0
	pose.influence = 0.0
	SpellTouch.play(CALL, global_position + Vector3.UP, -7.0, self, 0.68)


func dissolve() -> void:
	_fading = true
	BlackFire.burst(
		self, blade.global_transform * (Vector3.UP * EclipseBlade.TIP * 0.5), 0.9, _model
	)

	if _after >= _rest():
		_trail.stop_cut()


func coil(strength: float, step: int) -> void:
	_after = INF
	_strength = strength
	pose.charge = strength
	pose.step = step
	pose.stroke = BlackFireHit.Stroke.SWING
	pose.swing = 0.0
	pose.recovery = 0.0
	_trail.stop_cut()


func swing(stroke: BlackFireHit.Stroke, progress: float) -> void:
	pose.stroke = stroke
	pose.swing = ARC_AT_HIT[stroke] * progress

	if progress > 0.22:
		_trail.start_cut()


func land(stroke: BlackFireHit.Stroke) -> void:
	_after = 0.0
	pose.wind = 1.0
	swing(stroke, 1.0)


func relax(delta: float) -> void:
	if _after == INF:
		_strength = 0.0
		pose.wind = move_toward(pose.wind, 0.0, 5.5 * delta)
		pose.swing = 0.0
		_trail.stop_cut()


func _process(delta: float) -> void:
	if not is_instance_valid(pose) or HitFreeze.is_held(_model.get_parent()):
		return

	var skeleton: Skeleton3D = _model.skeleton()
	var gives_way: bool = _dodge.is_rolling() or _stagger.is_staggered()
	var before: float = pose.age

	if pose.get_index() < skeleton.get_child_count() - 1:
		skeleton.move_child(pose, -1)

	pose.age += delta
	if before < TOUCH and pose.age >= TOUCH and not _fading:
		BlackFire.burst(self, _model.hand_point(WeaponHands.MAIN_BONE), 0.6, _model)
		SpellTouch.play(DRAW, blade.global_position, -4.0, self, 0.67)

	if _after < _rest():
		_follow_through(delta)
	elif _fading:
		_presence = move_toward(_presence, 0.0, delta / FADE)

	_bent = move_toward(_bent, float(gives_way), delta * 9.0)
	pose.influence = smoothstep(0.0, 0.37, pose.age) * _presence * (1.0 - _bent)
	_burn(delta)

	if _presence <= 0.0:
		hide()
		set_process(false)
		pose.queue_free()
		pose = null


## The fire that comes out of him and the light of the blade, both growing with the charge.
func _burn(delta: float) -> void:
	var share: float = smoothstep(0.36, 1.3, pose.age) * _presence
	var feet: Vector3 = _model.global_position

	_seconds += delta

	if _after < _rest():
		share *= CALM

	for fire: BlackFire in [aura, hearth, blade.fire]:
		fire.clear_of(feet, WINDOW)

	swirl.set_instance_shader_parameter(&"body", Vector4(feet.x, feet.y, feet.z, WINDOW))
	aura.global_basis = _model.global_basis.orthonormalized()
	aura.stoke(share * (0.8 + _strength * 0.45))
	swirl.global_basis = (
		aura.global_basis
		* Basis(Vector3.UP, sin(_seconds * SWIRL_SPEED) * 0.35)
		* Basis.from_scale(Vector3.ONE * (0.6 + 0.4 * share + SWIRL_OPENS * _strength))
	)
	swirl.set_instance_shader_parameter(&"heat", share * (0.85 + _strength * 0.6))
	hearth.stoke(share * (0.7 + _strength * 0.6))
	light.light_energy = (
		share * (LIGHT.x + LIGHT.y * _strength) * (0.86 + 0.14 * sin(_seconds * 13.0))
	)


func _exit_tree() -> void:
	if is_instance_valid(pose) and not pose.is_queued_for_deletion():
		pose.queue_free()


func _follow_through(delta: float) -> void:
	_after += delta
	pose.swing = lerpf(ARC_AT_HIT[pose.stroke], 1.0, smoothstep(0.0, 0.12, _after))
	pose.recovery = smoothstep(0.21, AFTER, _after - HELD[pose.stroke])
	_strength = 1.0 - pose.recovery

	if _after > 0.11:
		_trail.stop_cut()

	if _after >= _rest():
		pose.wind = 0.0
		pose.swing = 0.0


## How long the hand takes to come back from the last blow.
func _rest() -> float:
	return AFTER + (HELD[pose.stroke] if is_instance_valid(pose) else 0.0)


func _in_hand() -> void:
	if not is_processing() or not is_instance_valid(pose):
		return

	var hilt: Transform3D = pose.blade_transform()

	blade.global_transform = hilt
	blade.form(pose.length_share(hilt.origin) * _presence, _strength)


func _join_skeleton() -> void:
	if not is_processing():
		return

	if is_instance_valid(pose) and pose.get_parent() == _model.skeleton():
		return

	var age: float = pose.age if is_instance_valid(pose) else EclipsePose.DRAW_TIME
	pose = EclipsePose.new()
	pose.age = age
	_model.skeleton().add_child(pose)
