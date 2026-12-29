class_name EclipseMotion
extends Node3D
## The invocation, the two coils and the follow-through of the hand. The last stroke
## may spend the last drop of mana at impact. Its blade still finishes the arc.

## The blade is about to come forward: the air it moves is heard from here.
signal cut_began

## The whole calling in one piece: the toll, what gathers, the tear and the blow at BORN.
const CALL: AudioStream = preload("res://art/audio/eclipse_call.wav")
const CALL_DB: float = 3.0
const BRUSH: Shader = preload("res://art/shaders/black_trail.gdshader")
const FADE: float = 0.55
## A step of the clock of the cast (s).
const STEP: float = 1.0 / 60.0
## How hot the blade is in a blow that was not held.
const TAP_HEAT: float = 0.45
## When the hands part and the steel shows.
const TOUCH: float = EclipsePose.MET + EclipsePose.GATHER
## The light the sword throws: at rest, what the charge adds, and how far (m).
const LIGHT: Vector2 = Vector2(0.9, 1.7)
const LIGHT_REACH: float = 6.5
## How fast his bearing follows his speed (1/s).
const PACE_FOLLOW: float = 9.0
## How much of him is seen through the fire that stands between him and the eye.
const WINDOW: float = 0.95
## Draw the mantle in as the shoulders wind up. Keep the steel bright against his silhouette.
const CALM: float = 0.26
## The air swells this long before the strike (s): it is loudest as the blade passes.
const HEARD: float = 0.2
const TEAR: AudioStream = preload("res://art/audio/eclipse/tear.wav")
const TEAR_DB: float = -9.0
## The fire is drawn back into the steel and put out, FADE after it begins, and its note sinks.
const ENDING: AudioStream = preload("res://art/audio/eclipse/ending.wav")
const ENDING_DB: float = 3.0
## How long the fire stays high after it leaps (s).
const FLARE_SECONDS: float = 0.45
## The turning, on the clock of the pose (s): the ink runs from his hands, the sun
## opens behind him, and at BORN the blade is whole and all of it breaks out at once.
const INK: Vector2 = Vector2(0.5, 1.66)
const SUNRISE: Vector2 = Vector2(1.16, BORN)
## The great blow of the theme (tools_src/cut_eclipse_theme.py) falls here.
const BORN: float = 1.78
## How open the sun stays, and how much more with a full charge.
const SUN: Vector2 = Vector2(0.66, 0.5)
## A coil breathes: this long between one burst of the ground and the next, loose and tight (s).
const GASPS: Vector2 = Vector2(0.34, 0.12)
## Lower than this over the ground (m) the point tears it, and a burst of fire every so often (s).
const SCRAPES: float = 0.16
const SCRAPE_EVERY: float = 0.05

static var _ink: ShaderMaterial

var blade: EclipseBlade = EclipseBlade.new()
var aura: BlackFire = BlackFire.new()
var mantle: BlackMantle = BlackMantle.new()
var skin: BlackSkin = BlackSkin.new()
var sun: EclipseHalo = EclipseHalo.new()
var light: OmniLight3D = OmniLight3D.new()
var pose: EclipsePose
var _model: CharacterModel
var _slash: EclipseSlash
var _trail: BladeTrail = BladeTrail.new()
var _tip: Node3D = Node3D.new()
var _fading: bool = false
var _presence: float = 0.0
var _strength: float = 0.0
var _mantle_share: float = 1.0
## The level whose coil he is in (0: none).
var _coiled: int = 0
var _dodge: PlayerDodge
var _stagger: PlayerStagger
var _bent: float = 0.0
var _seconds: float = 0.0
## Where his hands met, from where the ink runs.
## Where the ink runs from, on him: it goes where he goes.
var _heart: Vector3 = Vector3.ZERO
## What is left of the last leap of the fire (0 to 1).
var _flare: float = 0.0
var _gasp: float = 0.0
var _scrape: float = 0.0
## The last blow whose air was heard, and the last whose point tore the ground (EclipsePose.count).
var _heard: int = 0
var _torn: int = 0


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
	_coiled = 0
	_bent = 0.0
	_join_skeleton()
	pose.age = 0.0
	pose.is_striking = false
	pose.influence = 0.0
	SpellTouch.play(CALL, global_position + Vector3.UP, CALL_DB, self)


func dissolve() -> void:
	_fading = true
	BlackFire.burst(
		self, blade.global_transform * (Vector3.UP * EclipseBlade.TIP * 0.5), 0.9, _model
	)

	if not _is_following():
		_trail.stop_cut()


## A blow begins: that many seconds to the strike.
func wind_up(blow: EclipseBlows.Blow, seconds: float) -> void:
	_coiled = 0
	_trail.stop_cut()
	pose.strike_up(blow, seconds)


## share of the way to the strike. waits: the blade does not come forward yet. The clock of the cast
## goes by steps: between two of them this one goes on by itself.
func wind(share: float, waits: bool, delta: float) -> void:
	var due: float = (share - 1.0) * EclipseBlows.TIMES[pose.blow].x
	var from: float = EclipseBlows.CUTS[pose.blow].x

	pose.clock = clampf(pose.clock + delta, due, minf(due + STEP, 0.0))

	if waits:
		pose.clock = minf(pose.clock, from)
	else:
		if pose.clock >= -HEARD and _heard != pose.count:
			_heard = pose.count
			cut_began.emit()

		if pose.clock >= from:
			_open_slash()


## Held: into the coil of the level reached, and on to the next.
func coil(level: int, strength: float) -> void:
	var into: int = clampi(level - 1, 1, EclipseBlows.COILS.size())

	_strength = strength

	if into != _coiled:
		_coiled = into
		_trail.stop_cut()
		pose.strike_up(EclipseBlows.COILS[into - 1], 0.0)


## A level more in the blade (1 to 3): the fire leaps on him and goes out over the ground.
func leap(level: int) -> void:
	_flare = 1.0
	BlackFire.burst(self, _model.global_position + Vector3.UP * 0.15, 0.7 + 0.3 * level, _model)


func land() -> void:
	pose.clock = 0.0
	_strength = maxf(_strength, TAP_HEAT)
	_open_slash()


## Nothing is on its way: what was not struck is let go, and the blow that was goes on by itself.
func relax(_delta: float) -> void:
	if pose.is_striking and (pose.clock < 0.0 or _coiled > 0):
		_coiled = 0
		_trail.stop_cut()
		pose.let_go()

	if not _is_following():
		_strength = 0.0


func _open_slash() -> void:
	if _trail.is_cutting_now():
		return

	if pose.blow == EclipseBlows.Blow.THRUST:
		_trail.start_cut()
		return

	if is_instance_valid(_slash) and _slash.is_of(pose):
		return

	if is_instance_valid(_slash):
		_slash.queue_free()

	_slash = EclipseSlash.new(pose.blow, pose.count)
	# Not on the skeleton: what hangs from it is dyed (BlackSkin).
	_model.add_child(_slash)
	_slash.global_transform = _model.skeleton().global_transform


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

	if before < BORN and pose.age >= BORN and not _fading:
		_flare = 1.8
		BlackFire.burst(self, _model.global_position + Vector3.UP * 0.2, 1.7, _model)

	if _coiled > 0:
		_gather(delta)

	if pose.is_striking and (_coiled > 0 or pose.clock >= 0.0):
		_follow_through(delta)
	elif pose.is_striking:
		_tear_ground(delta)

	if _fading and (not _is_following() or pose.clock > EclipseBlows.held_until(pose.blow)):
		if _presence >= 1.0:
			SpellTouch.play(ENDING, _model.global_position + Vector3.UP, ENDING_DB, self)

		_presence = move_toward(_presence, 0.0, delta / FADE)

	if is_instance_valid(_slash) and not _slash.follow(pose.clock if _is_cutting() else INF, delta):
		_slash.queue_free()

	_bent = move_toward(_bent, float(gives_way), delta * 9.0)
	pose.influence = smoothstep(0.0, 0.37, pose.age) * _presence * (1.0 - _bent)
	pose.is_grounded = (_model.get_parent() as CharacterBody3D).is_on_floor()
	pose.pace = lerpf(pose.pace, _pace(), 1.0 - exp(-PACE_FOLLOW * delta))
	_burn(delta)
	_turn()

	if _presence <= 0.0:
		_put_out()
		hide()
		skin.take_off()
		sun.open(0.0)
		set_process(false)
		pose.queue_free()
		pose = null


## The last of it goes out where the blade was and round his feet.
func _put_out() -> void:
	for spot: Vector3 in [
		blade.global_transform * (Vector3.UP * EclipseBlade.TIP * 0.5),
		_model.global_position + Vector3.UP * 0.2
	]:
		BlackFire.burst(_model, spot, 1.1, _model)


## Held, the ground round him bursts into it faster and faster.
func _gather(delta: float) -> void:
	var tight: float = clampf(_strength, 0.0, 1.0)

	_gasp -= delta

	if _gasp > 0.0:
		return

	_gasp = lerpf(GASPS.x, GASPS.y, tight)
	_flare = maxf(_flare, 0.25 + 0.4 * tight)
	BlackFire.burst(
		self,
		_model.global_position + Vector3.RIGHT.rotated(Vector3.UP, _seconds * 37.0) * 0.55,
		0.35 + 0.5 * tight,
		_model
	)


## A blade dragged over the ground before it goes up tears fire out of it.
func _tear_ground(delta: float) -> void:
	_scrape -= delta

	if _scrape > 0.0 or _tip.global_position.y - _model.global_position.y > SCRAPES:
		return

	_scrape = SCRAPE_EVERY
	if _torn != pose.count:
		_torn = pose.count
		SpellTouch.play(TEAR, _tip.global_position, TEAR_DB, self)

	BlackFire.burst(self, _tip.global_position, 0.32, _model)


func _chest() -> Vector3:
	var skeleton: Skeleton3D = _model.skeleton()

	return skeleton.get_bone_global_pose(skeleton.find_bone(EclipseBearing.CHEST)).origin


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

	var cutting: bool = pose.is_striking and _coiled == 0
	_mantle_share = move_toward(_mantle_share, CALM if cutting else 1.0, delta * 5.0)
	share *= _mantle_share

	for fire: BlackFire in [aura, blade.fire]:
		fire.clear_of(feet, WINDOW)

	aura.global_basis = _model.global_basis.orthonormalized()
	aura.stoke(share * (0.8 + _strength * 0.45))
	_flare = move_toward(_flare, 0.0, delta / FLARE_SECONDS)
	mantle.stoke(share * (0.8 + _strength * 0.5 + _flare * 0.6))
	light.light_energy = (
		share * (LIGHT.x + LIGHT.y * _strength) * (0.86 + 0.14 * sin(_seconds * 13.0))
	)


## He is turned: the ink on him and the sun behind him.
func _turn() -> void:
	var opened: float = smoothstep(SUNRISE.x, SUNRISE.y, pose.age)

	if pose.age < INK.x or _fading:
		_heart = _model.to_local(_model.hand_point(WeaponHands.MAIN_BONE))

	skin.spread(
		smoothstep(INK.x, INK.y, pose.age) * smoothstep(0.0, 1.0, _presence),
		_model.to_global(_heart)
	)
	pose.grown = smoothstep(INK.y, BORN + 0.3, pose.age)
	sun.open(opened * _presence * (SUN.x + SUN.y * _strength + _flare * 0.55))


func _exit_tree() -> void:
	if is_instance_valid(_slash):
		_slash.queue_free()

	if is_instance_valid(pose) and not pose.is_queued_for_deletion():
		pose.queue_free()


func _follow_through(delta: float) -> void:
	pose.clock += delta

	if _coiled > 0:
		return

	_strength = minf(_strength, 1.0 - smoothstep(0.2, pose.whole_seconds(), pose.clock))

	if pose.clock > EclipseBlows.CUTS[pose.blow].y:
		_trail.stop_cut()


## The blow that opened the crescent is still the one of now.
func _is_cutting() -> bool:
	return pose.is_striking and _slash.is_of(pose) and _coiled == 0


## A blow has struck and its end is still being held.
func _is_following() -> bool:
	return pose.is_striking and _coiled == 0 and pose.clock >= 0.0


func _in_hand() -> void:
	if not is_processing() or not is_instance_valid(pose):
		return

	var hilt: Transform3D = pose.blade_transform()

	blade.global_transform = hilt
	mantle.follow(_model.skeleton())
	# On his chest as the blow has it, which only here is known: it goes and sinks with him.
	sun.global_position = _model.skeleton().global_transform * _chest()
	sun.set_instance_shader_parameter(&"high", sun.global_position.y - _model.global_position.y)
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

	_coiled = 0
	pose = EclipsePose.new()
	pose.age = age
	_model.skeleton().add_child(pose)
