class_name EclipseSpell
extends ConjuredWeapon
## Legendary sword of black fire. QuickCast counts a tap as the first step, so the
## three charged blows are entries 2, 3 and 4 of the table. Each has its own plane.

const THEME: AudioStream = preload("res://art/audio/music/temas/black_requiem.ogg")
const HUM: AudioStream = preload("res://art/audio/cleave_charge.wav")
const BELL: AudioStream = preload("res://art/audio/fireball_level_3.wav")
const STROKES: Array[BlackFireHit.Stroke] = [
	BlackFireHit.Stroke.SWING,
	BlackFireHit.Stroke.THRUST,
	BlackFireHit.Stroke.CRESCENT,
	BlackFireHit.Stroke.SUNDER
]
const SOUND: Array[AudioStream] = [
	BlowSounds.SWING_HEAVY,
	preload("res://art/audio/fireball_throw_medium.tres"),
	preload("res://art/audio/cleave_slash.tres"),
	preload("res://art/audio/explosion_strike_full.wav")
]

var _motion: EclipseMotion
var _landed: bool = false
## The level its fire last leapt at in this charge.
var _leapt: int = 0


func _init() -> void:
	super()
	drain_per_second = 2.0
	call_seconds = EclipsePose.DRAW_TIME
	call_gesture_seconds = EclipsePose.DRAW_TIME
	undo_seconds = EclipseMotion.FADE
	walk_pace = 0.45
	lights_hand = false


func _prepare() -> void:
	EffectPrewarm.keep(EclipseBlade.new(), self)
	EffectPrewarm.keep(EclipseWave.new(), self)


func _come_out() -> void:
	if _motion == null:
		_motion = EclipseMotion.new()
		add_child(_motion)
		_motion.setup(model)

	_motion.summon()
	get_tree().call_group(Soundscape.GROUP, &"spell_theme", THEME, true)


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
	look.level_sound = BELL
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


func on_thrown() -> void:
	_motion.coil(charge_ratio(), step)


func _show_out(delta: float) -> void:
	if not is_whole():
		return

	var pose: EclipsePose = _motion.pose
	var wind: float = _cast.wind_up_share()
	var is_holding: bool = _cast.is_charging()

	if not _cast.is_casting_of(self) or not _cast.is_winding_up():
		_motion.relax(delta)
		return

	if is_holding:
		_motion.coil(charge_ratio(), step)
		pose.wind = 1.0
		return

	if held_seconds > 0.0:
		pose.wind = 1.0
		_motion.swing(STROKES[level - 1], wind)
		return

	pose.wind = smoothstep(0.0, 0.61, wind)

	if not Input.is_action_pressed(CAST_ACTION):
		_motion.swing(BlackFireHit.Stroke.SWING, smoothstep(0.49, 1.0, wind))


func _flash_hand(_from: Vector3, _way: Vector3) -> void:
	pass


func _strike(from: Vector3, _way: Vector3) -> void:
	var kind: BlackFireHit.Stroke = STROKES[level - 1]
	var way: Vector3 = flat_way_from(caster().global_position)

	_motion.land(kind)
	_landed = false
	_play(SOUND[kind], from, -2.0 + kind, 0.83)
	BlackFire.burst(self, from, 0.8 + kind * 0.3, caster())
	BlackFireHit.launch(self, kind, way)


func land_on(creature: Creature, impact: Impact, point: Vector3) -> void:
	var hit: BlackFireHit = impact as BlackFireHit

	if hit == null:
		return

	if not _landed:
		_play(BlowSounds.CUT_HEAVY, point, 1.0, 0.78)
		_landed = true

	super(creature, impact, point)
	BlackFire.burst(self, point, 1.05)
	BlackBurn.kindle(creature, caster(), hit.stroke)
	SpellTouch.shove(creature, impact.direction, power.shove)
