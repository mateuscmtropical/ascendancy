class_name BlastZones
extends RefCounted
## Os anéis de uma explosão, do centro para fora, medidos pela bola de fogo dela: no meio tudo
## evapora; depois o que está em pé voa e pega fogo; depois só tomba para longe do centro; além
## disso o vento da onda de choque (BlastWind) só balança. Qualquer magia que estoura usa a mesma
## conta; o que cada coisa faz em cada anel é dela.

enum Zone { VAPOR, BURN, FELL, SWAY }

## Beira de fora de cada anel, em raios da bola de fogo (a do fogo é ExplosionSpell.FIRE_SHARE).
const VAPOR_SHARE: float = 0.75
const BURN_SHARE: float = 1.25
const FELL_SHARE: float = 2.3


static func zone_at(distance: float, blast_radius: float) -> Zone:
	if distance < blast_radius * VAPOR_SHARE:
		return Zone.VAPOR

	if distance < blast_radius * BURN_SHARE:
		return Zone.BURN

	return Zone.FELL if distance < blast_radius * FELL_SHARE else Zone.SWAY


## Chance (0 a 1) de o que está em pé tombar no anel FELL: certa junto do fogo, nenhuma na beira.
static func fell_chance(distance: float, blast_radius: float) -> float:
	var share: float = inverse_lerp(BURN_SHARE, FELL_SHARE, distance / maxf(blast_radius, 0.001))

	return 1.0 - clampf(share, 0.0, 1.0) ** 1.5
