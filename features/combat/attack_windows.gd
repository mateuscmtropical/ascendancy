extends Resource
## Valores em tempo real, exceto o preparo e a recuperação pesada, medidos no próprio clipe.
@export_range(1, 500, 1, "suffix:ms") var input_buffer_ms: int = 120
@export_range(0.0, 1.0) var windup_cancel_share: float = 0.75
@export_range(0.0, 0.15, 0.005) var combo_recovery_seconds: float = 0.04
@export_range(0.0, 0.3, 0.01) var heavy_recovery_seconds: float = 0.1


func buffer_seconds() -> float:
	return input_buffer_ms / 1000.0


static func elapsed(delta: float) -> float:
	return delta / maxf(Engine.time_scale, 0.001)


## An attack pressed too early that may still come out.
func has_attack_waiting(fighter: UnarmedFighter) -> bool:
	return fighter._attack_left > 0.0


func can_cancel_into_combo(fighter: UnarmedFighter) -> bool:
	if not fighter.is_attacking() or not fighter._has_struck or HitFreeze.is_held(fighter.runner):
		return false
	var move: FighterMoves.Move = fighter.current_move()
	var link: float = ComboRhythm.link_seconds(move)
	if FighterMoves.SLASH_MOVES.has(move) and not FighterMoves.HEAVY_MOVES.has(move):
		var recovery: float = combo_recovery_seconds * fighter.animation_speed_of(move)
		link = minf(link, MoveTimes.STRIKE_SECONDS_BY_MOVE[move] + recovery)
	return fighter.move_seconds() >= link


func can_cancel_into_dash(fighter: UnarmedFighter) -> bool:
	if fighter.is_rolling or fighter.is_staggered or HitFreeze.is_held(fighter.runner):
		return false
	if not fighter.is_attacking():
		return true
	if fighter.is_plunging():
		return false
	var move: FighterMoves.Move = fighter.current_move()
	var strike: float = MoveTimes.STRIKE_SECONDS_BY_MOVE[move]
	if FighterMoves.HEAVY_MOVES.has(move):
		return fighter.move_seconds() >= strike + heavy_recovery_seconds
	return fighter._has_struck or fighter.move_seconds() / strike < windup_cancel_share
