class_name BossVitals
extends Vitals
## A vida de um chefe: segura parte da magia (magic_share no BossCatalog) e nenhum golpe sozinho
## tira mais que BLOW_CAP dela. Sem o teto, uma explosão carregada (dano em milhares) acabava a
## luta antes da segunda fase. No chefe de fases contadas (phase_shares) a vida para em lowest até a
## fase trocar, e enquanto ela troca (is_warded) nada entra: golpe nenhum pula fase.

## Número do Claude, dono não escolheu.
const BLOW_CAP: float = 0.12
## A vida parada no limite da fase conta como chegada nele, com o arredondamento da divisão.
const ROUNDING: float = 0.0001

## Quanto do golpe que está chegando passa (Boss põe antes de cada um).
var passing: float = 1.0
## A vida não desce disto nesta fase.
var lowest: float = 0.0
var is_warded: bool = false


func take_damage(amount: float) -> void:
	var most: float = minf(maximum(Pool.HEALTH) * BLOW_CAP, value(Pool.HEALTH) - lowest)

	if not is_warded:
		super(minf(amount * passing, most))


## A fase começou: no chefe de fases contadas a vida não desce da parte em que a próxima começa.
func hold(id: StringName, phase: int) -> void:
	var is_last: bool = phase >= BossCatalog.of(id)["phases"]

	if BossCatalog.has_stacked_bar(id):
		lowest = (
			0.0 if is_last else maximum(Pool.HEALTH) * BossCatalog.share_of_phase(id, phase + 1)
		)


## Se a vida chegou à parte em que a próxima fase começa.
func is_phase_over(id: StringName, phase: int) -> bool:
	if phase >= BossCatalog.of(id)["phases"]:
		return false

	return share(Pool.HEALTH) <= BossCatalog.share_of_phase(id, phase + 1) + ROUNDING
