class_name BossVitals
extends Vitals
## A vida de um chefe: segura parte da magia (magic_share no BossCatalog) e nenhum golpe sozinho
## tira mais que BLOW_CAP dela. Sem o teto, uma explosão carregada (dano em milhares) acabava a
## luta antes da segunda fase.

## Número do Claude, dono não escolheu.
const BLOW_CAP: float = 0.12

## Quanto do golpe que está chegando passa (Boss põe antes de cada um).
var passing: float = 1.0


func take_damage(amount: float) -> void:
	super(minf(amount * passing, maximum(Pool.HEALTH) * BLOW_CAP))
