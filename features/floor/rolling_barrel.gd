class_name RollingBarrel
extends Node3D
## Um barril que desce rolando a rampa da torre (BarrelChute), cada vez mais depressa, pela
## faixa dele. Pega quem está no caminho com os pés no chão e se desfaz nele; quem rola passa
## por ele, quem pula passa por cima, e um golpe do herói o quebra antes. No pé da rampa se
## desfaz sozinho. Números do Claude.

const RADIUS: float = 0.42
const SLOWEST: float = 5.0
const FASTEST: float = 8.4
const GAIN: float = 1.1
## Em quantos metros ele sai do meio da rampa para a faixa dele.
const SPREAD: float = 5.0
## O quanto ele pula nas pedras, e de quantos em quantos metros.
const HOP: float = 0.09
const HOP_EVERY: float = 2.3
## Até que distância ele pega, no rumo dele e de lado (meio barril e meio corpo), e até que altura
## dos pés.
const BITE: float = 0.75
const SIDE_BITE: float = 0.85
const CLEARED_HEIGHT: float = 0.6
const ENERGY: float = 24.0
## Golpe mais fraco que isto não o quebra; e quanto além do golpe ele ainda alcança.
const LEAST_ENERGY: float = 8.0
const HIT_REACH: float = 0.7
const BREAK_ENERGY: float = 260.0
const DUST_HEIGHT: float = 0.9
const RUMBLE: AudioStream = preload("res://art/audio/barrel_roll.wav")

var line: Curve3D
var lane: float = 0.0
var ground: Callable
var prey: Node3D
var author: Creature
var mesh: Mesh
var stave: Mesh

var _gone: float = 0.0
var _pace: float = SLOWEST
var _way: Vector3 = Vector3.FORWARD
var _has_hit: bool = false
var _is_broken: bool = false
var _look: MeshInstance3D = MeshInstance3D.new()
var _voice: AudioStreamPlayer3D = AudioStreamPlayer3D.new()


## O barril deitado de través em way, depois de rolar meters nesse rumo.
static func turned(way: Vector3, meters: float) -> Basis:
	return Basis(Vector3.UP, atan2(way.x, way.z)) * Basis(Vector3.RIGHT, meters / RADIUS)


func _ready() -> void:
	top_level = true
	_look.mesh = mesh
	add_child(_look)
	_voice.stream = RUMBLE
	_voice.bus = Destruction.SOUND_BUS
	_voice.unit_size = 7.0
	_voice.max_distance = 70.0
	add_child(_voice)
	_voice.play()
	add_to_group(Destruction.WORLD_IMPACT_GROUP)
	_roll(0.0)


func _physics_process(delta: float) -> void:
	_roll(delta)

	if _gone >= line.get_baked_length():
		shatter(_way)
	elif not _has_hit and is_instance_valid(prey):
		_try_hit()


func is_broken() -> bool:
	return _is_broken


func take_world_impact(impact: Impact, context: Node3D) -> void:
	var gap: float = impact.nearest_point_to(global_position).distance_to(global_position)

	if not BlowAuthor.of(context) is PlayerController or impact.energy < LEAST_ENERGY:
		return

	if gap <= impact.radius + HIT_REACH:
		shatter(impact.direction)


## Desfaz-se em aduelas, que voam para way.
func shatter(way: Vector3) -> void:
	if _is_broken:
		return

	_is_broken = true
	Destruction.play_sound_at(Destruction.BREAK_WOOD, global_position, BREAK_ENERGY, self)
	StaveBurst.fling(get_parent(), stave, global_position, way.normalized() * _pace * 0.5)
	FallDust.burst(get_parent(), global_position + Vector3.DOWN * RADIUS, DUST_HEIGHT)
	queue_free()


func _roll(delta: float) -> void:
	var ahead: Vector3

	_pace = minf(_pace + GAIN * delta, FASTEST)
	_gone = minf(_gone + _pace * delta, line.get_baked_length())
	ahead = line.sample_baked(_gone + 0.2) - line.sample_baked(_gone - 0.2)
	_way = ahead.normalized() if ahead.length_squared() > 0.0001 else _way
	global_position = _spot()
	_look.basis = turned(_way, _gone)
	_voice.pitch_scale = remap(_pace, SLOWEST, FASTEST, 0.85, 1.15)


func _spot() -> Vector3:
	var side: Vector3 = _way.cross(Vector3.UP) * lane * smoothstep(0.0, SPREAD, _gone)
	var spot: Vector3 = line.sample_baked(_gone) + side
	var height: float = ground.call(spot.x, spot.z)

	spot.y = (global_position.y - RADIUS if is_nan(height) else height) + RADIUS
	spot.y += HOP * absf(sin(_gone * PI / HOP_EVERY))

	return spot


func _try_hit() -> void:
	var offset: Vector3 = prey.global_position - global_position

	if offset.y + RADIUS > CLEARED_HEIGHT or offset.y < -2.0 or PlayerCombat.is_fallen(prey):
		return

	if absf(offset.dot(_way)) > BITE or absf(offset.dot(_way.cross(Vector3.UP))) > SIDE_BITE:
		return

	_has_hit = true
	Destruction.strike(
		Impact.new(
			prey.global_position + Vector3.UP * BossStrike.STRIKE_HEIGHT,
			_way,
			BossStrike.HIT_RADIUS,
			ENERGY
		),
		author if is_instance_valid(author) else self
	)

	if not _is_dodging():
		shatter(_way)


## Quem rola na hora passa por ele, e ele segue rampa abaixo.
func _is_dodging() -> bool:
	var combat: PlayerCombat = prey.get_node_or_null(^"PlayerCombat") as PlayerCombat

	return combat != null and combat.dodge.is_invulnerable()
