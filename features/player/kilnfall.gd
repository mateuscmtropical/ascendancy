class_name Kilnfall
extends Node3D
## Cabeça de ferro que conserva a última brasa de um forno. A aresta real
## guia o rastro. O golpe vem do lutador, inclusive a hora de tocar o chão.

# gdlint: disable=constant-name
const Move = FighterMoves.Move
# gdlint: enable=constant-name
const DRAW: AudioStream = preload("res://art/audio/kiln_draw.wav")
const SWING: AudioStream = preload("res://art/audio/kiln_swing.wav")
const SPLIT: AudioStream = preload("res://art/audio/kiln_split.wav")
const LIFT: Array[Move] = [Move.SLASH_RISING, Move.GREAT_RISING]
const SIDE: Array[Move] = [Move.SMASH_SIDE, Move.GREAT_SMASH_SIDE]
const FINISH: Array[Move] = [Move.SLASH_CHOP_HIGH, Move.GREAT_CHOP_HIGH]
const HEAVY: Array[Move] = [Move.SMASH_HEAVY, Move.GREAT_HEAVY, Move.SLASH_PLUNGE]

@export_range(0.05, 0.4) var trail_seconds: float = 0.18
@export_range(0.0, 4.0) var peak_energy: float = 1.7
@export_range(0.0, 3.0) var light_range: float = 1.48

var _fighter: UnarmedFighter
var _model: CharacterModel
var _mount: Node
var _edge: BladeTrail = BladeTrail.new()
var _coal: OmniLight3D = OmniLight3D.new()
var _sound: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
var _sweeps: int = 0


static func applies(fighter: UnarmedFighter) -> bool:
	return (
		fighter.is_attacking()
		and fighter.weapon.is_kilnfall
		and fighter.current_attack() == UnarmedFighter.Attack.SLASH
	)


## A subida arranca o ferro de baixo. Na descida o ombro demora a voltar.
static func coil(move: Move, phase: float) -> Vector3:
	var release: float = smoothstep(0.65, 1.0, phase)
	var wind: float = smoothstep(0.0, 0.48, phase) * (1.0 - release)
	var follow: float = release * (1.0 - smoothstep(1.12, 1.54, phase))
	if SIDE.has(move):
		return Vector3(0.10, 0.34, -0.13) * wind + Vector3(0.08, -0.17, 0.15) * follow
	if LIFT.has(move):
		return Vector3(0.22, -0.29, 0.17) * wind + Vector3(-0.15, 0.1, -0.15) * follow
	if HEAVY.has(move) or FINISH.has(move):
		return Vector3(-0.25, -0.34, 0.17) * wind + Vector3(0.21, 0.11, -0.12) * follow
	if move == Move.SLASH_SMASH or move == Move.GREAT_SMASH:
		return Vector3(-0.14, -0.28, 0.14) * wind + Vector3(0.14, 0.04, -0.12) * follow
	return Vector3.ZERO


static func mount(weapon: Node3D, model: CharacterModel) -> void:
	var fighter: UnarmedFighter = model.get_parent().get_node_or_null(^"UnarmedFighter")
	var heel: Node3D = weapon.find_child("coal_heel", true, false)
	var toe: Node3D = weapon.find_child("coal_tip", true, false)
	if fighter == null or heel == null or toe == null:
		return

	var fire: Kilnfall = Kilnfall.new()
	fire._fighter = fighter
	fire._model = model
	fire._mount = weapon.get_parent()
	fire._edge.follow(heel, toe)
	toe.add_child(fire)


func _ready() -> void:
	add_child(_edge)
	_edge.color = Color(1.78, 0.59, 0.09, 0.86)
	_edge.aged_color = Color(0.53, 0.045, 0.012, 0.08)
	_edge.echoes = [Vector3(1.09, 1.135, 0.68), Vector3(0.38, 0.4, 0.56)]
	_edge.is_soft_inside = true
	_edge.inner_share = 0.01
	_edge.taper = 0.85
	_edge.life_seconds = trail_seconds
	add_child(_coal)
	_coal.light_color = Color("ff873b")
	_coal.omni_range = light_range
	_coal.shadow_enabled = false
	add_child(_sound)
	_sound.bus = &"Effects"
	_sound.max_distance = 26.0
	_fighter.move_started.connect(_prepare)
	_fighter.move_finished.connect(_rest)
	_fighter.strike_reached.connect(_split)
	_fighter.swing_started.connect(_swing)
	_rest()


func _active() -> bool:
	return is_inside_tree() and not _mount.is_queued_for_deletion() and applies(_fighter)


func _prepare(move: Move) -> void:
	_rest()
	if not _active():
		return
	set_process(true)
	if HEAVY.has(move) or FINISH.has(move):
		_play(DRAW, -8.0, 0.93 if HEAVY.has(move) else 1.19)


func _process(_delta: float) -> void:
	if not _active():
		_rest()
		return
	var move: Move = _fighter.current_move()
	var phase: float = _fighter.move_seconds() / FighterMoves.STRIKE_SECONDS_BY_MOVE[move]
	var strong: bool = HEAVY.has(move) or FINISH.has(move)
	var hot: float = smoothstep(0.2, 0.91, phase) * (1.0 - smoothstep(1.0, 1.45, phase))
	_coal.light_energy = hot * peak_energy * (1.0 if strong else 0.32)
	if phase > 1.1 or HitFreeze.is_held(_fighter.get_parent()):
		_edge.stop_cut()
	elif phase >= 0.55 and not _edge.is_cutting_now():
		_edge.start_cut()


func _rest() -> void:
	_edge.stop_cut()
	_coal.light_energy = 0.0
	if _sound.stream == DRAW:
		_sound.stop()
	set_process(false)


func _swing(_attack: UnarmedFighter.Attack) -> void:
	if _active():
		_sweeps += 1
		_play(SWING, -6.0, 0.87 + 0.09 * (_sweeps % 4))


func _split(move: Move) -> void:
	if not _active() or not (HEAVY.has(move) or FINISH.has(move)):
		return

	var body: Node3D = _fighter.get_parent()
	var player: PlayerController = body as PlayerController
	var facing: Vector3 = _model.global_basis.z
	if player != null and not player.lock_facing.is_zero_approx():
		facing = player.lock_facing
	facing = facing.slide(Vector3.UP).normalized()
	var blow: Impact = _fighter.impact_of(move, body.global_position, facing)
	var point: Vector3 = blow.origin
	point.y = body.global_position.y
	var normal: Vector3 = Vector3.UP
	if player != null:
		# Camada do mundo. Sem piso embaixo do golpe, a brasa permanece no fio.
		var up: Vector3 = Vector3.UP * 0.68
		var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			point + up, point - up, 1
		)
		var hit: Dictionary = body.get_world_3d().direct_space_state.intersect_ray(ray)
		if hit.is_empty():
			return
		point = hit.position
		normal = hit.normal
		if normal.y < 0.6:
			return
	var fracture: KilnFracture = KilnFracture.new()
	body.add_child(fracture)
	fracture.open_seam(point, facing, normal, HEAVY.has(move))
	_play(SPLIT, -3.0 if HEAVY.has(move) else -6.0, 0.93 if HEAVY.has(move) else 1.12)


func _play(sound: AudioStream, db: float, pitch: float) -> void:
	_sound.stream = sound
	_sound.volume_db = db
	_sound.pitch_scale = pitch
	_sound.play()
