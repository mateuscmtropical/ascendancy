class_name EclipseSpell
extends ConjuredWeapon
## Legendary sword of black fire. QuickCast counts a tap as the first step, so the
## three charged blows are entries 2, 3 and 4 of the table. Each has its own plane.

## The theme of the sword. The song its owner chose is his alone and is not in the repository: where
## the file is (tools_src/cut_eclipse_theme.py) it plays, and everywhere else the one of the game.
const THEME: AudioStream = preload("res://art/audio/music/temas/black_requiem.ogg")
const OWNERS_THEME: String = "res://art/audio/music/temas/godfall.ogg"
## All of these are of tools_src/compose_eclipse_blows.py. What breathes under him while he holds
## the blade back, and the toll of each level.
const HUM: AudioStream = preload("res://art/audio/eclipse/charge_hold.wav")
const TOLLS: Array[AudioStream] = [
	preload("res://art/audio/eclipse/charge_1.wav"),
	preload("res://art/audio/eclipse/charge_2.wav"),
	preload("res://art/audio/eclipse/charge_3.wav"),
]
## It climbs by itself, in step with the charge.
const HUM_DB: Vector2 = Vector2(-4.0, 1.0)
const TOLL_DB: float = 1.0
## After the last blow struck there is no sound for this long (s): it comes back as he parts.
const SILENCE: float = 0.45
## Of each tap: the air it moves, what it bites and, under the
## last one, the ground.
const AIR: Array[AudioStream] = [
	preload("res://art/audio/eclipse/cut_cleave.wav"),
	preload("res://art/audio/eclipse/cut_reap.wav"),
	preload("res://art/audio/eclipse/cut_rise.wav"),
	preload("res://art/audio/eclipse/cut_crush.wav"),
]
const BITE: AudioStream = preload("res://art/audio/eclipse/bite.wav")
const GROUND_BREAKS: AudioStream = preload("res://art/audio/eclipse/ground.wav")
## Under the theme (Soundscape.THEME_DB), which is in front of every blow.
const BLOW_DB: float = 4.0
const CUT_DB: float = -6.0
const AIR_DB: float = 2.0
const GROUND_DB: float = 3.5
## The foot that lands under a tap, and the depth of one that meets a body.
const FOOTFALL: AudioStream = preload("res://art/audio/land_dirt.tres")
const FOOT_DB: float = -3.0
const DEPTH_DB: float = 2.0
const STROKES: Array[BlackFireHit.Stroke] = [
	BlackFireHit.Stroke.SWING,
	BlackFireHit.Stroke.THRUST,
	BlackFireHit.Stroke.CRESCENT,
	BlackFireHit.Stroke.SUNDER
]
const SOUND: Array[AudioStream] = [
	BlowSounds.SWING_HEAVY,
	preload("res://art/audio/eclipse/thrust.wav"),
	preload("res://art/audio/eclipse/crescent.wav"),
	preload("res://art/audio/eclipse/sunder.wav"),
]

## How near (m) his stride takes him to who he strikes, middle to middle.
const CLOSE: float = 1.2
## Of his pace while a blow is held.
const HELD_PACE: float = 0.4
## The last tap throws them this much farther.
const FINISHER_SHOVE: float = 4.0
## The blows with a leap in them stop both bodies this long (ms) on who they come down on.
const CRUSHING_STOP: int = 190
## Where its point goes into the ground (m ahead), and how much the camera feels it (0 to 1).
const CRUSH_AHEAD: float = 1.67
const CRUSH_JOLT: float = 0.75
## How much the camera feels the foot of a tap, and one that meets a body.
const STEP_JOLT: float = 0.18
const BITE_JOLT: float = 0.45
## The dust his foot raises, as of a fallen body this tall (m).
const STAMP_DUST: float = 0.9

var _motion: EclipseMotion
var _landed: bool = false
## The level its fire last leapt at in this charge.
var _leapt: int = 0
var _hush: EclipseHush


func _init() -> void:
	super()
	drain_per_second = 2.0
	call_seconds = EclipsePose.DRAW_TIME
	call_gesture_seconds = EclipsePose.DRAW_TIME
	undo_seconds = EclipseMotion.FADE
	walk_pace = 0.0
	lights_hand = false
	chain_length = EclipseBlows.CHAIN.size()


func _prepare() -> void:
	EclipseBlows.prepare(model.skeleton())
	EffectPrewarm.keep(EclipseBlade.new(), self)
	EffectPrewarm.keep(EclipseWave.new(), self)
	EffectPrewarm.keep(EclipseSlash.new(EclipseBlows.Blow.REAP), self)
	EffectPrewarm.keep(EclipseCrush.new(), self)


func _come_out() -> void:
	if _motion == null:
		_motion = EclipseMotion.new()
		add_child(_motion)
		_motion.setup(model)
		_motion.cut_began.connect(_cut_the_air)

	_motion.summon()
	get_tree().call_group(Soundscape.GROUP, &"spell_theme", theme(), true)


static func theme() -> AudioStream:
	return load(OWNERS_THEME) if ResourceLoader.exists(OWNERS_THEME) else THEME


func _go_away() -> void:
	_motion.dissolve()
	get_tree().call_group(Soundscape.GROUP, &"spell_theme", null)


func _exit_tree() -> void:
	if is_out:
		get_tree().call_group(Soundscape.GROUP, &"spell_theme", null)

	super()


func hand_point() -> Vector3:
	if _motion != null and _motion.blade.visible:
		return _motion.blade.global_position

	return model.hand_point(WeaponHands.MAIN_BONE) if model != null else super()


func weight() -> CombatFeel.Weight:
	return CombatFeel.Weight.HEAVY


func charge_look() -> ChargeLook:
	var look: ChargeLook = ChargeLook.new()

	look.hum = HUM
	look.hum_db = HUM_DB
	look.hum_pitch = Vector2.ONE
	look.level_sounds = TOLLS
	look.level_sounds_db = TOLL_DB
	look.has_dust = false
	look.has_light = false

	return look


## Each level reached, the fire on him leaps.
func show_charge(is_held: bool) -> void:
	var reached: int = level_now() if is_held else 0

	if reached > maxi(_leapt, 1):
		_motion.leap(reached - 1)

	_leapt = reached


func level_color(of_level: int) -> Color:
	return numbers.at(of_level).color


## The price in the table is the minimum needed to reach the last level.
## Everything beyond it, including extra mana from equipment, goes on impact.
func mana_due() -> float:
	var due: float = super()

	return _mana_left() if level == STROKES.size() else due


func blow() -> EclipseBlows.Blow:
	return EclipseBlows.CHAIN[step] if level == 1 else EclipseBlows.CHARGED[level - 1]


func gesture() -> QuickGesture:
	var times: Vector3 = EclipseBlows.TIMES[blow()]

	var body: QuickGesture = QuickGesture.new(numbers.charge_clip, times.x, times.y, times.z)

	# He gathers standing and goes all at once, never into the body he strikes.
	body.step_metres = (
		EclipseBlows.STRIDES[blow()] * (1.0 if is_instance_valid(aim_body) else EclipseBlows.ALONE)
	)
	body.step_from = EclipseBlows.STRIDE_FROM
	body.keeps_off = CLOSE

	return body


func on_thrown() -> void:
	_motion.wind_up(blow(), gesture().strike_seconds)

	if blow() == EclipseBlows.Blow.SUNDER:
		_hush = EclipseHush.fall(self, gesture().strike_seconds + SILENCE)


func _show_out(delta: float) -> void:
	var is_mine: bool = _cast.is_casting_of(self)

	walk_pace = HELD_PACE if is_mine and _cast.is_charging() else 0.0

	if not is_whole():
		return

	if not is_mine or not _cast.is_winding_up():
		_motion.relax(delta)
	elif _cast.is_charging():
		_motion.coil(level_now(), charge_ratio())
	else:
		# With the button still down it may be a blow to hold: the blade does not come forward yet.
		_motion.wind(
			_cast.wind_up_share(), level == 1 and Input.is_action_pressed(CAST_ACTION), delta
		)


func _flash_hand(_from: Vector3, _way: Vector3) -> void:
	pass


func _strike(from: Vector3, _way: Vector3) -> void:
	var kind: BlackFireHit.Stroke = STROKES[level - 1]
	var way: Vector3 = flat_way_from(caster().global_position)

	_motion.land()
	_landed = false
	if level == 1:
		_stamp()
	elif is_instance_valid(_hush):
		_hush.broken.connect(_play.bind(SOUND[kind], from, BLOW_DB))
	else:
		_play(SOUND[kind], from, BLOW_DB)

	BlackFire.burst(self, from, 0.8 + kind * 0.3, caster())

	if is_finisher():
		_crush(way)

	BlackFireHit.launch(self, kind, way)


## The air is heard as the blade comes, before it meets anything.
func _cut_the_air() -> void:
	if level == 1:
		_play(AIR[step], hand_point(), AIR_DB)


## All his weight comes down on the front foot.
func _stamp() -> void:
	var foot: Vector3 = caster().global_position + flat_way_from(caster().global_position) * 0.5

	_play(FOOTFALL, foot, FOOT_DB, 0.62)
	_cast.caster.jolt(STEP_JOLT)
	FallDust.burst(self, foot, STAMP_DUST)


## The last tap ends in the ground, and the ground breaks.
func _crush(way: Vector3) -> void:
	var spot: Vector3 = Destruction.ground_under(
		caster().global_position + way * CRUSH_AHEAD + Vector3.UP, 2.5, self
	)

	_cast.caster.jolt(CRUSH_JOLT)
	_play(GROUND_BREAKS, spot if spot.is_finite() else global_position, GROUND_DB)

	if spot.is_finite():
		EclipseCrush.open(self, spot, caster())


func land_on(creature: Creature, impact: Impact, point: Vector3) -> void:
	var hit: BlackFireHit = impact as BlackFireHit

	if hit == null:
		return

	if not _landed:
		_play(BlowSounds.CUT_HEAVY, point, CUT_DB, 0.78)
		_play(BITE, point, DEPTH_DB)

		if level == 1:
			_cast.caster.jolt(BITE_JOLT)

		_landed = true

	super(creature, impact, point)

	if is_finisher() or hit.stroke == BlackFireHit.Stroke.SUNDER:
		for body: Node in [creature, caster()]:
			HitFreeze.hold(body, body.call(&"pose_player"), CRUSHING_STOP)

	BlackFire.burst(self, point, 1.05)
	BlackBurn.kindle(creature, caster(), hit.stroke)
	BlackWound.open(creature, hit, blow())

	# Out of his back.
	if hit.stroke == BlackFireHit.Stroke.THRUST:
		BlackFire.burst(self, hit.entry(creature) + hit.direction * creature.body_size().x, 1.4)

	SpellTouch.shove(
		creature, impact.direction, power.shove * (FINISHER_SHOVE if is_finisher() else 1.0)
	)
	HeavyFall.take(creature, impact.direction, is_finisher() or level > 1, blow())
