class_name ChargeSigns
extends Node3D
## How a starter spell being held shows its level (QuickCast): what it is made of circles the hand,
## more of it each level (stars, shards of ice), or the wind closes round the body, faster and
## taller; each level reached opens a ring on the ground, flashes and rings higher than the one
## before, over a hum that rises. Look and sound only, numbers of Claude.

const ORBIT_RADIUS: Vector2 = Vector2(0.26, 0.42)
const ORBIT_SPEED: Vector2 = Vector2(4.0, 9.5)
const MOTE_POP_SECONDS: float = 0.18
const RING_SECONDS: float = 0.4
## The ring that stays round the feet from the second level on, and the one that opens (m).
const RING_METRES: Vector2 = Vector2(0.75, 1.5)
const RING_OPENS_TO: float = 2.6
const RING_LIFT: float = 0.06
const RING_FADE: float = 0.55
const WIND_RADIUS: Vector2 = Vector2(0.8, 1.35)
const WIND_LAPS: float = 1.5
const LIGHT: Vector2 = Vector2(0.4, 1.8)
## How much of the wind held round him is seen: he has to be read through it.
const VEIL_STRENGTH: float = 0.6
const LIGHT_RANGE: float = 5.5
## How wide the grains come from, and from how high up the body.
const DUST_METRES: Vector2 = Vector2(0.55, 1.35)
const DUST_FROM: float = 0.5
const LEVEL_DB: Vector2 = Vector2(-9.0, -3.0)
## The note of each level past the first, over the sound of the spell: a fifth and an octave up.
const LEVEL_PITCH: PackedFloat32Array = [1.0, 1.0, 1.335, 1.682, 2.0]
const FADE_SECONDS: float = 0.14
const SILENT_DB: float = -60.0

var _spell: QuickSpell
var _look: ChargeLook
var _level: int = 0
var _seconds: float = 0.0
var _shown_ratio: float = 0.0
var _motes: MultiMeshInstance3D = MultiMeshInstance3D.new()
var _pops: PackedFloat32Array = []
var _wind: Array[MeshInstance3D] = []
var _standing: MeshInstance3D = MeshInstance3D.new()
var _opening: MeshInstance3D = MeshInstance3D.new()
var _open_left: float = 0.0
var _light: OmniLight3D = OmniLight3D.new()
var _dust: SpellDust = SpellDust.new()
var _hum: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
var _bell: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
var _fade: Tween


func _ready() -> void:
	top_level = true
	_motes.multimesh = MultiMesh.new()
	_motes.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_motes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_motes)

	for index in 2:
		var veil: MeshInstance3D = MeshInstance3D.new()

		veil.mesh = GustWave._mesh(360.0)
		veil.set_instance_shader_parameter(&"strength", VEIL_STRENGTH)
		veil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_wind.append(veil)
		add_child(veil)

	for ring: MeshInstance3D in [_standing, _opening]:
		ring.mesh = SpellBurst._ring_quad()
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ring.rotation.x = -PI / 2.0
		ring.set_instance_shader_parameter(&"is_flat", 1.0)
		add_child(ring)

	_light.omni_range = LIGHT_RANGE
	add_child(_light)
	add_child(_dust)

	for voice: AudioStreamPlayer3D in [_hum, _bell]:
		voice.bus = Destruction.SOUND_BUS
		voice.unit_size = SpellTouch.UNIT_SIZE
		add_child(voice)

	_hide()


func is_on() -> bool:
	return _spell != null


func begin(spell: QuickSpell) -> void:
	_spell = spell
	_look = spell.charge_look()
	_level = 0
	_seconds = 0.0
	_pops.clear()
	_motes.multimesh.instance_count = 0
	_motes.multimesh.mesh = _look.mote
	_light.visible = _look.has_light
	_dust.visible = _look.has_dust

	for veil in _wind:
		veil.visible = _look.gathers_wind

	if _fade != null:
		_fade.kill()

	_hum.stream = _look.hum
	_hum.volume_db = _look.hum_db.x
	_hum.play()
	reach(1)


## The charge got to this level.
func reach(level: int) -> void:
	if level <= _level:
		return

	_level = level
	_grow_motes(_look.motes_at(level))
	_paint(_spell.level_color(level))

	if level < 2:
		return

	_open_left = RING_SECONDS
	_ring(level)


func _ring(level: int) -> void:
	if _look.level_sounds.is_empty():
		_bell.stream = _look.level_sound
		_bell.pitch_scale = LEVEL_PITCH[mini(level, LEVEL_PITCH.size() - 1)]
		_bell.volume_db = lerpf(LEVEL_DB.x, LEVEL_DB.y, _share())
	else:
		_bell.stream = _look.level_sounds[mini(level - 2, _look.level_sounds.size() - 1)]
		_bell.pitch_scale = 1.0
		_bell.volume_db = _look.level_sounds_db

	_bell.play()


## Out of the hand, or given up: nothing stays on the hero.
func end() -> void:
	if _spell == null:
		return

	_spell.show_charge(false)
	_spell = null
	_hide()
	_fade = create_tween()
	_fade.tween_property(_hum, ^"volume_db", SILENT_DB, FADE_SECONDS)
	_fade.tween_callback(_hum.stop)


## Every frame, after the pose: the hand and the feet of now.
func follow(hand: Vector3, feet: Vector3, delta: float) -> void:
	var share: float

	if _spell == null:
		return

	_seconds += delta
	_open_left = maxf(_open_left - delta, 0.0)
	_shown_ratio = _spell.charge_ratio()
	share = _shown_ratio
	_light.global_position = hand
	_light.light_energy = lerpf(LIGHT.x, LIGHT.y, share) + _open_left / RING_SECONDS * 2.0
	_hum.global_position = hand
	_bell.global_position = hand
	_hum.volume_db = lerpf(_look.hum_db.x, _look.hum_db.y, sqrt(share))
	_hum.pitch_scale = lerpf(_look.hum_pitch.x, _look.hum_pitch.y, share)
	_draw_dust(hand, feet, share)
	_turn_motes(hand, share, delta)
	_turn_wind(feet, share)
	_lay_rings(feet)
	_spell.show_charge(true)


func _draw_dust(hand: Vector3, feet: Vector3, share: float) -> void:
	_dust.global_position = hand
	_dust.gather(
		_seconds,
		feet + Vector3.UP * DUST_FROM - hand,
		lerpf(DUST_METRES.x, DUST_METRES.y, share),
		_spell.level_color(_level),
		_spell.dust
	)


func _turn_motes(hand: Vector3, share: float, delta: float) -> void:
	var count: int = _motes.multimesh.instance_count
	var radius: float = lerpf(ORBIT_RADIUS.x, ORBIT_RADIUS.y, share)
	var turn: float = _seconds * lerpf(ORBIT_SPEED.x, ORBIT_SPEED.y, share)

	_motes.global_position = hand

	for index in count:
		var angle: float = turn + TAU * index / count
		var tilt: float = 0.55 if index % 2 == 0 else -0.55
		var spot: Vector3 = Vector3(cos(angle), sin(angle) * sin(tilt), sin(angle) * cos(tilt))
		var pop: float = minf(_pops[index] + delta / MOTE_POP_SECONDS, 1.0)
		var size: float = _look.mote_size * sin(pop * PI * 0.62) / sin(PI * 0.62)
		var lean: Basis = Basis(Vector3.UP, -angle) * Basis(Vector3.BACK, tilt * 1.4)

		_pops[index] = pop
		_motes.multimesh.set_instance_transform(
			index, Transform3D(lean.scaled(Vector3.ONE * size), spot * radius)
		)


func _grow_motes(count: int) -> void:
	_motes.multimesh.instance_count = count

	while _pops.size() < count:
		_pops.append(0.0)

	for index in count:
		_motes.multimesh.set_instance_transform(index, Transform3D(Basis().scaled(Vector3.ZERO)))


## Two sheaths of wind round the body, half a turn of their life apart: one is always whole.
func _turn_wind(feet: Vector3, share: float) -> void:
	var radius: float = lerpf(WIND_RADIUS.x, WIND_RADIUS.y, share)

	for index in _wind.size():
		var life: float = fposmod(_seconds * WIND_LAPS + index * 0.5, 1.0)

		_wind[index].global_position = feet + Vector3.UP * life * 0.35
		_wind[index].rotation.y = _seconds * (5.0 + 7.0 * share) + index * PI
		_wind[index].scale = Vector3(radius, lerpf(0.55, 0.95, share), radius)
		_wind[index].set_instance_shader_parameter(&"progress", life * 0.62)


func _lay_rings(feet: Vector3) -> void:
	var opened: float = 1.0 - _open_left / RING_SECONDS
	var standing: float = lerpf(RING_METRES.x, RING_METRES.y, _share())

	_standing.visible = _level > 1 and _look.has_light
	_standing.global_position = feet + Vector3.UP * RING_LIFT
	_standing.scale = Vector3.ONE * standing * 2.0
	_standing.set_instance_shader_parameter(&"fade", RING_FADE)
	_opening.visible = _open_left > 0.0 and _look.has_light
	_opening.global_position = _standing.global_position
	_opening.scale = (
		Vector3.ONE * lerpf(standing, RING_OPENS_TO, 1.0 - pow(1.0 - opened, 3.0)) * 2.0
	)
	_opening.set_instance_shader_parameter(&"fade", 1.0 - opened)


func _paint(color: Color) -> void:
	_light.light_color = color
	_motes.set_instance_shader_parameter(&"tint", color)

	for part: MeshInstance3D in [_standing, _opening, _wind[0], _wind[1]]:
		part.set_instance_shader_parameter(&"tint", color)


## How far this level is among the ones there are (0 to 1).
func _share() -> float:
	return float(_level - 1) / maxi(_spell.level_count() - 1, 1)


func _hide() -> void:
	_motes.multimesh.instance_count = 0
	_standing.visible = false
	_opening.visible = false
	_light.visible = false
	_dust.visible = false

	for veil in _wind:
		veil.visible = false
