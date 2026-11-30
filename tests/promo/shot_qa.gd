class_name ShotQa
extends RefCounted
## Conferência de uma tomada do trailer (tests/promo/world_action_director.gd): quanto tempo algo
## tapou a lente, o tamanho dela na tela (menor e médio) e quanto tempo ela ficou parada.

## Abaixo disto (m/s) ela conta como parada.
const STILL_SPEED: float = 0.8
const STUCK_REPORT_SECONDS: float = 0.3

var still_seconds: float = 0.0
## Segundos andando contra algo (tecla de andar apertada e ela parada): parede, canteiro, banco.
var pushing_seconds: float = 0.0
## Onde (x, z do mundo) ela ficou mais tempo empurrando: para achar a parede ou o canteiro.
var stuck_at: Vector2 = Vector2.INF

var _last_position: Vector3 = Vector3.INF


## Segundos em que ela (ou a mula com ela) quase não sai do lugar: parada é o que o dono odeia.
func measure_stillness(position: Vector3, delta: float, is_steering: bool = false) -> void:
	var moved: float = (position - _last_position).length() if _last_position.is_finite() else INF

	_last_position = position

	if moved < STILL_SPEED * delta:
		still_seconds += delta
		pushing_seconds += delta if is_steering else 0.0

		if is_steering and pushing_seconds > STUCK_REPORT_SECONDS and not stuck_at.is_finite():
			stuck_at = Vector2(position.x, position.z)


func summary(rig: CineRig) -> String:
	var mean_share: float = rig.screen_share_total / maxi(rig.screen_share_frames, 1)

	return (
		"occluded=%.2f smallest=%.3f mean=%.3f still=%.2f pushing=%.2f stuck_at=%s low=%.2f by=%s"
		% [
			rig.occluded_seconds,
			rig.smallest_screen_share,
			mean_share,
			still_seconds,
			pushing_seconds,
			"(%.0f,%.0f)" % [stuck_at.x, stuck_at.y] if stuck_at.is_finite() else "-",
			rig.lowest_clearance,
			_worst_occluders(rig),
		]
	)


## Os dois que mais taparam, com os segundos: "Palm12:1.4,House3:0.6".
static func _worst_occluders(rig: CineRig) -> String:
	var names: Array = rig.occluders.keys()
	var parts: PackedStringArray = []

	names.sort_custom(
		func(a: String, b: String) -> bool: return rig.occluders[a] > rig.occluders[b]
	)

	for name: String in names.slice(0, 2):
		parts.append("%s:%.1f" % [name, rig.occluders[name]])

	return ",".join(parts) if not parts.is_empty() else "-"
