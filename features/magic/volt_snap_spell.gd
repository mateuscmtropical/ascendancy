class_name VoltSnapSpell
extends QuickSpell
## Tap for the alternating chain, hold C or the wheel click for a stored discharge.
## All tuning provisional. CreatureBlows already applies Intelligence to each Impact.

signal level_reached(level: int)
signal landed(target: Creature, tier: HitFreeze.Tier)

const SNAP: AudioStream = preload("res://art/audio/volt_snap.wav")
const COIL: AudioStream = preload("res://art/audio/volt_coil.wav")
const FORK: AudioStream = preload("res://art/audio/volt_fork.wav")
const THUNDER: AudioStream = preload("res://art/audio/volt_thunder.wav")
const LEVELS: FireballLevels = preload("res://features/magic/volt_levels.tres")
const TRACE_RADIUS: float = 0.055

@export var extra_mana: Vector4 = Vector4(0, 2, 6, 12)
@export var power: Vector4 = Vector4(1, 1.3, 1.65, 2.05)
@export var jump_range: float = 3.6
@export var jump_share: float = 0.62
@export var shove_metres: float = 0.42
@export var seek_degrees: float = 60.0
@export var step_metres: float = 0.27
@export var chain_window: float = 0.94
@export var contact_db: float = 1.0
@export var shoulder_reach: float = 1.55

var gathering: bool = false
var level: int = 0
var sequence: int = 0
var _action: StringName
var _held: float = 0.0
var _chain_left: float = 0.0
var _framing: float = 0.0
var _arm: SpringArm3D
var _rest: float
var _charge: VoltArc
var _voice: AudioStreamPlayer3D
var _struck: Array[Creature] = []
var _last_sequence: int = -1


func _prepare() -> void:
	EffectPrewarm.keep(VoltArc.sample(), self)
	EffectPrewarm.keep(VoltArc.FIELD.echo(1.0), self)
	_arm = caster().get_node_or_null(^"CameraYaw/CameraPitch/ShoulderArm")
	if _arm != null:
		_rest = _arm.spring_length
	_voice = AudioStreamPlayer3D.new()
	_voice.stream = COIL
	_voice.bus = Destruction.SOUND_BUS
	_voice.unit_size = SpellTouch.UNIT_SIZE
	add_child(_voice)
	set_process(false)


func _process(delta: float) -> void:
	_chain_left = maxf(0.0, _chain_left - delta)
	_framing = maxf(0.0, _framing - delta)
	if _charge != null:
		_charge.global_position = hand_point()
		_charge.coil(caster().global_position, front(), level, _held)
		_voice.global_position = hand_point()
	if _arm != null:
		var target: float = shoulder_reach if _charge != null or _framing > 0 else _rest
		_arm.spring_length = move_toward(_arm.spring_length, target, delta * 7.5)
		if _arm.spring_length != _rest:
			return
	if _chain_left <= 0 and _charge == null:
		set_process(false)


func begin(action: StringName) -> void:
	cancel_windup()
	level = 0
	_held = 0
	_action = action
	gathering = action != &"" and Input.is_action_pressed(action)
	sequence = (_last_sequence + 1) % numbers.clips.size() if _chain_left > 0 else 0
	_charge = VoltArc.sample()
	add_child(_charge)
	_charge.set_process(false)
	_charge.top_level = true
	set_process(true)
	_process(0.0)


func gesture() -> StringName:
	return &"volt/Gather" if gathering else numbers.clips[sequence]


func cancel_windup() -> void:
	gathering = false
	if _charge != null:
		_charge.queue_free()
		_charge = null
	_voice.stop()


func cost() -> float:
	return numbers.mana + extra_mana[level]


func top_level() -> int:
	var combat: PlayerCombat = caster().get_node("PlayerCombat")
	var vitals: Vitals = caster().get_node("Vitals")
	var points: int = combat.attributes.level_of(HeroAttributes.Stat.INTELLIGENCE)
	var top: int = LEVELS.unlocked_by(points)

	while top > 0 and vitals.value(Vitals.Pool.MANA) < numbers.mana + extra_mana[top]:
		top -= 1
	return top


func gather(delta: float) -> bool:
	var previous: int = level
	_held = minf(_held + delta, LEVELS.last_seconds())
	level = mini(LEVELS.reached_after(_held), top_level())
	if previous < level:
		_play(FORK if level == 2 else SNAP, hand_point(), -8.0 + level)
		level_reached.emit(level)
	if _held >= 0.12 and _held - delta < 0.12:
		_voice.play()
	gathering = Input.is_action_pressed(_action)
	return gathering


func advance_step(delta: float, seconds: float) -> void:
	var player: PlayerController = caster() as PlayerController
	var share: float = clampf(seconds / numbers.strike_seconds, 0, 1)
	var prior: float = maxf(0, (seconds - delta) / numbers.strike_seconds)

	if not player.is_on_floor() or player.velocity.length_squared() > 0.1:
		return
	var stride: float = step_metres * (1.5 if sequence == 2 else 1.0)
	player.move_and_collide(front() * stride * (square(1.0 - prior) - square(1.0 - share)))


static func square(value: float) -> float:
	return value * value


func assisted_point(point: Vector3) -> Vector3:
	if is_instance_valid(aim_body):
		return point
	var from: Vector3 = caster().global_position
	var ahead: Vector3 = (point - from) * Vector3(1, 0, 1)
	var best: float = numbers.reach
	var chosen: Vector3 = point

	if ahead.length() < 0.1 or not ahead.is_finite():
		ahead = front()
	for creature in SpellTouch.living_near(from, best, get_tree()):
		var out: Vector3 = (creature.global_position - from) * Vector3(1, 0, 1)
		if out.length() > best or ahead.angle_to(out) > deg_to_rad(seek_degrees * 0.5):
			continue
		best = out.length()
		chosen = creature.global_position + Vector3.UP * SpellTouch.AIM_HEIGHT
	return chosen


func _strike(from: Vector3, way: Vector3) -> void:
	var point: Vector3 = assisted_point(from + way * numbers.reach)
	if is_instance_valid(aim_body):
		point = aim_body.global_position + Vector3.UP * SpellTouch.AIM_HEIGHT
	if not point.is_equal_approx(from):
		way = from.direction_to(point)
	cancel_windup()
	_last_sequence = sequence
	_chain_left = chain_window
	_framing = 0.36
	_struck.clear()
	var hit: Dictionary = _trace(from, from + way * numbers.reach, caster())
	var end: Vector3 = hit.get("position", from + way * numbers.reach)
	var size: float = 1.0 + 0.29 * level + (0.82 if sequence == 2 else 0.0)
	var energy: float = numbers.energy * power[level]

	VoltArc.flash(self, from, end, not hit.is_empty(), size, sequence)
	_play(SNAP, from, contact_db - 2.0)
	if hit.is_empty():
		return
	_impact(end, way, energy)
	if level == 3 or sequence == 2:
		var height: float = 14.0 if level == 3 else 2.5
		VoltArc.flash(self, end + Vector3.UP * height, end, true, 2.55 if level == 3 else 1.45, 3)
		_play(THUNDER, end, contact_db)
	elif level == 2:
		_play(FORK, end, contact_db)
	elif level == 1:
		_play(COIL, end, contact_db)
	if level >= 2 and not _struck.is_empty():
		_fork(end, _struck[0], energy)


func _trace(from: Vector3, end: Vector3, except: Node3D) -> Dictionary:
	return FireballPath.first_hit(
		get_world_3d().direct_space_state, get_tree(), from, end, TRACE_RADIUS, except
	)


func _impact(end: Vector3, way: Vector3, energy: float) -> void:
	var impact: Impact = Impact.new(end, way, numbers.radius, energy)
	impact.is_spell = true
	Destruction.strike(impact, self)


func _fork(origin: Vector3, first: Creature, energy: float) -> void:
	var left: int = level - 1
	for creature in SpellTouch.living_near(origin, jump_range, get_tree()):
		if creature in _struck or creature == first:
			continue
		var goal: Vector3 = creature.global_position + Vector3.UP * SpellTouch.AIM_HEIGHT
		var hit: Dictionary = _trace(origin, goal, first)
		if hit.get("collider") != creature or origin.distance_to(hit.position) > jump_range:
			continue
		VoltArc.flash(self, origin, hit.position, true, 0.9, left)
		_impact(hit.position, origin.direction_to(goal), energy * jump_share)
		left -= 1
		if left <= 0:
			break


## Called by BlowContact only after a real, positive damage event.
func contact(creature: Creature, impact: Impact, blocked: bool) -> void:
	var player: PlayerController = caster() as PlayerController
	var freeze: HitFreeze = player._fighter.freeze
	var heavy: bool = sequence == 2 or level == 3 or impact.is_critical or creature.vitals.is_dead()
	var tier: HitFreeze.Tier = HitFreeze.Tier.HEAVY if heavy else HitFreeze.Tier.LIGHT
	var weight: CombatFeel.Weight = CombatFeel.Weight.HEAVY if heavy else CombatFeel.Weight.LIGHT
	var camera: PlayerCamera = player.get_node("CameraYaw")

	if blocked:
		tier = HitFreeze.Tier.BLOCK
	elif level > 0:
		SpellTouch.shove(creature, impact.direction.slide(Vector3.UP).normalized(), shove_metres)
	_struck.append(creature)
	var stop: int = freeze.attacker_freeze_ms[tier]
	HitFreeze.hold(player, player.pose_player(), stop)
	freeze.victim(creature, tier)
	camera.impulse.strike(impact.direction, CombatFeel.throw_of(weight), stop / 1000.0)
	landed.emit(creature, tier)
