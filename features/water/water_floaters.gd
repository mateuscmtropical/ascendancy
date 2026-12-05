class_name WaterFloaters
extends Node
## Entulho solto (Destruction) na água perto do jogador: madeira boia e desce o rio na correnteza,
## pedra afunda devagar (WaterBuoyancy). A cada SCAN_SECONDS acha quais pedaços estão na água (e
## quais acabaram de cair nela: uma batida cada, WaterCrossing); a cada passo de física só aplica a
## força nos poucos (MAX_FLOATERS) que estão na água. Longe do jogador nada é calculado: o pedaço
## cai e fica no fundo.

const SCAN_SECONDS: float = 0.2
## Só pedaços até esta distância (m) do foco.
const NEAR_RADIUS: float = 70.0
const MAX_FLOATERS: int = 24
## Giro do pedaço na água perde esta fração por segundo, por parte submersa.
const SPIN_DAMPING: float = 2.5
## Força da batida por m/s de queda e por metro de tamanho do pedaço.
const HIT_PER_SPEED: float = 0.12
const MIN_HIT: float = 0.35

var water: WaterWorld
var focus: Node3D

var _crossing: WaterCrossing = WaterCrossing.new()
var _wet: Array[BreakablePiece] = []
var _levels: Dictionary[int, float] = {}
var _flows: Dictionary[int, Vector2] = {}
var _seconds_until_scan: float = 0.0


func _physics_process(delta: float) -> void:
	_seconds_until_scan -= delta

	if _seconds_until_scan <= 0.0 and water != null and focus != null:
		_seconds_until_scan = SCAN_SECONDS
		scan()

	for piece in _wet:
		_push(piece, delta)


## Confere agora quais pedaços soltos estão na água e quais acabam de entrar nela.
func scan() -> void:
	var alive: Dictionary[int, bool] = {}
	var center: Vector2 = Vector2(focus.global_position.x, focus.global_position.z)

	_wet.clear()
	_levels.clear()
	_flows.clear()

	for piece in Destruction.loose_pieces():
		var flat: Vector2 = Vector2(piece.global_position.x, piece.global_position.z)

		if piece.is_fading or flat.distance_squared_to(center) > NEAR_RADIUS * NEAR_RADIUS:
			continue

		alive[piece.get_instance_id()] = true
		_check(piece)

	_crossing.forget_except(alive)


func wet_count() -> int:
	return _wet.size()


func _check(piece: BreakablePiece) -> void:
	var piece_id: int = piece.get_instance_id()
	var spot: Vector3 = piece.global_position
	var level: float = water.level_at(spot)
	var height: float = piece.local_bounds().size.y
	var bottom: float = spot.y - height / 2.0

	if _crossing.update(piece_id, bottom, level):
		water.splash_at(Vector3(spot.x, level, spot.z), _hit_of(piece, height))

	if level <= bottom or _wet.size() >= MAX_FLOATERS:
		return

	_levels[piece_id] = level
	_flows[piece_id] = water.rivers.flow_at(Vector2(spot.x, spot.z))
	_wet.append(piece)


func _hit_of(piece: BreakablePiece, height: float) -> float:
	return maxf(-piece.linear_velocity.y * height * HIT_PER_SPEED, MIN_HIT)


func _push(piece: BreakablePiece, delta: float) -> void:
	var piece_id: int
	var height: float
	var share: float
	var accel: Vector3

	if not is_instance_valid(piece):
		return

	piece_id = piece.get_instance_id()
	height = piece.local_bounds().size.y
	share = WaterBuoyancy.submerged_share(
		piece.global_position.y - height / 2.0, height, _levels[piece_id]
	)

	if piece.sleeping and not WaterBuoyancy.floats(piece.substance):
		return

	accel = WaterBuoyancy.acceleration(
		piece.substance, share, piece.linear_velocity, _flows[piece_id]
	)
	piece.apply_central_force(accel * piece.mass)
	piece.angular_velocity *= maxf(1.0 - SPIN_DAMPING * share * delta, 0.0)
