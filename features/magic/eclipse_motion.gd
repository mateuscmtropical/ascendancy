class_name EclipseMotion
extends Node3D
## The invocation, the two coils and the follow-through of the hand. The last stroke
## may spend the last drop of mana at impact. Its blade still finishes the arc.

const CALL: AudioStream = preload("res://art/audio/fireball_over_throw.wav")
const DRAW: AudioStream = preload("res://art/audio/cleave_slash.tres")
const BRUSH: Shader = preload("res://art/shaders/black_trail.gdshader")
const FADE: float = 0.55
const AFTER: float = 0.52
## When the hands part and the steel shows.
const TOUCH: float = EclipsePose.MET + EclipsePose.GATHER
## The end of a charged blow is held this much longer (s): the arm out, the point to the ground.
const HELD: Array[float] = [0.0, 0.16, 0.16, 0.42]
## The light the sword throws: at rest, what the charge adds, and how far (m).
const LIGHT: Vector2 = Vector2(0.9, 1.7)
const LIGHT_REACH: float = 6.5
## How fast his bearing follows his speed (1/s).
const PACE_FOLLOW: float = 9.0
## How much of him is seen through the fire that stands between him and the eye.
const WINDOW: float = 0.95
## What is left of the fire round him while the end of a blow is held: the blow is what is seen.
const CALM: float = 0.45
## How long the fire stays high after it leaps (s).
const FLARE_SECONDS: float = 0.45
## The turning, on the clock of the pose (s): the day falls, the ink runs from his hands, the sun
## opens behind him, and at BORN the blade is whole and all of it breaks out at once.
const DUSK: Vector2 = Vector2(0.15, 0.8)
const INK: Vector2 = Vector2(0.5, 1.5)
const SUNRISE: Vector2 = Vector2(1.0, 1.62)
const BORN: float = 1.62
## The day comes back this far, from which moment and in how long (s).
const DUSK_LEFT: float = 0.9
const DUSK_LIFTS: Vector2 = Vector2(2.3, 1.6)
## How open the sun stays, and how much more with a full charge.
const SUN: Vector2 = Vector2(0.66, 0.5)
const SUN_AT: float = 1.32
const ARC_AT_HIT: Array[float] = [0.57, 0.91, 0.56, 0.92]

static var _ink: ShaderMaterial

var blade: EclipseBlade = EclipseBlade.new()
var aura: BlackFire = BlackFire.new()
var mantle: BlackMantle = BlackMantle.new()
var skin: BlackSkin = BlackSkin.new()
var sun: EclipseHalo = EclipseHalo.new()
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
## Where his hands met, from where the ink runs.
## Where the ink runs from, on him: it goes where he goes.
var _heart: Vector3 = Vector3.ZERO
## What is left of the last leap of the fire (0 to 1).
var _flare: float = 0.0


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
	add_child(mantle)
	add_child(skin)
	add_child(sun)
	light.light_color = BlackFire.LIGHT
	light.omni_range = LIGHT_REACH
	light.position.y = 0.7
	blade.add_child(light)
	_trail.follow(blade, _tip)
	_trail.inner_share = 0.19
	_trail.life_seconds = 0.3
	_trail.overreach = 0.12
	_trail.look(_brush())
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


## A level more in the blade (1 to 3): the fire leaps on him and goes out over the ground.
func leap(level: int) -> void:
	_flare = 1.0
	BlackFire.burst(self, _model.global_position + Vector3.UP * 0.15, 0.7 + 0.3 * level, _model)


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

	if before < BORN and pose.age >= BORN and not _fading:
		_flare = 1.8
		BlackFire.burst(self, _model.global_position + Vector3.UP * 0.2, 1.7, _model)

	if _after < _rest():
		_follow_through(delta)
	elif _fading:
		_presence = move_toward(_presence, 0.0, delta / FADE)

	_bent = move_toward(_bent, float(gives_way), delta * 9.0)
	pose.influence = smoothstep(0.0, 0.37, pose.age) * _presence * (1.0 - _bent)
	pose.pace = lerpf(pose.pace, _pace(), 1.0 - exp(-PACE_FOLLOW * delta))
	_burn(delta)
	_turn()

	if _presence <= 0.0:
		hide()
		skin.take_off()
		sun.open(0.0, 0.0)
		set_process(false)
		pose.queue_free()
		pose = null


## 0 standing, 1 walking, 2 running and 3 flat out.
func _pace() -> float:
	var way: Vector3 = (_model.get_parent() as CharacterBody3D).velocity
	var speed: float = Vector2(way.x, way.z).length()

	if speed <= RunLean.WALK_SPEED:
		return speed / RunLean.WALK_SPEED

	if speed <= RunLean.RUN_SPEED:
		return 1.0 + inverse_lerp(RunLean.WALK_SPEED, RunLean.RUN_SPEED, speed)

	return minf(2.0 + inverse_lerp(RunLean.RUN_SPEED, RunLean.SPRINT_SPEED, speed), 3.0)


## The fire that comes out of him and the light of the blade, both growing with the charge.
func _burn(delta: float) -> void:
	var share: float = smoothstep(0.36, 1.3, pose.age) * _presence
	var feet: Vector3 = _model.global_position

	_seconds += delta

	if _after < _rest():
		share *= CALM

	for fire: BlackFire in [aura, blade.fire]:
		fire.clear_of(feet, WINDOW)

	aura.global_basis = _model.global_basis.orthonormalized()
	aura.stoke(share * (0.8 + _strength * 0.45))
	_flare = move_toward(_flare, 0.0, delta / FLARE_SECONDS)
	mantle.stoke(share * (0.8 + _strength * 0.5 + _flare * 0.6))
	light.light_energy = (
		share * (LIGHT.x + LIGHT.y * _strength) * (0.86 + 0.14 * sin(_seconds * 13.0))
	)


## He is turned: the ink on him, the sun behind him and what is left of the day.
func _turn() -> void:
	var opened: float = smoothstep(SUNRISE.x, SUNRISE.y, pose.age)
	var lifted: float = smoothstep(DUSK_LIFTS.x, DUSK_LIFTS.x + DUSK_LIFTS.y, pose.age)

	if pose.age < INK.x or _fading:
		_heart = _model.to_local(_model.hand_point(WeaponHands.MAIN_BONE))

	skin.spread(
		smoothstep(INK.x, INK.y, pose.age) * smoothstep(0.0, 1.0, _presence),
		_model.to_global(_heart)
	)
	pose.grown = smoothstep(INK.y, BORN + 0.3, pose.age)
	sun.global_position = _model.global_position + Vector3.UP * SUN_AT
	sun.open(
		opened * _presence * (SUN.x + SUN.y * _strength + _flare * 0.55),
		smoothstep(DUSK.x, DUSK.y, pose.age) * lerpf(1.0, DUSK_LEFT, lifted) * _presence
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
	mantle.follow(_model.skeleton())
	skin.grip(hilt.origin, pose.free_palm())
	blade.form(pose.length_share(hilt.origin) * _presence, _strength)


static func _brush() -> ShaderMaterial:
	if _ink == null:
		_ink = ShaderMaterial.new()
		_ink.shader = BRUSH
		_ink.render_priority = 1
		_ink.set_shader_parameter(&"noise", BlackFire.NOISE)
		_ink.set_shader_parameter(&"fire", BlackFire.FIRE)

	return _ink


func _join_skeleton() -> void:
	if not is_processing():
		return

	if _presence > 0.0:
		skin.wear(_model.skeleton())

	if is_instance_valid(pose) and pose.get_parent() == _model.skeleton():
		return

	var age: float = pose.age if is_instance_valid(pose) else EclipsePose.DRAW_TIME
	pose = EclipsePose.new()
	pose.age = age
	_model.skeleton().add_child(pose)
