class_name FireballSounds
extends RefCounted
## Os sons da bola de fogo pela carga: o arremesso e o estouro soam diferentes em três faixas
## (fraca, média e cheia), em vez de sempre soar como o máximo (pedido do dono: sem diferença,
## carregar até o fim perdia a graça). A fraca é um sopro leve e um estalo com crepitar, a média
## um estouro redondo, a cheia o estrondo grande de sempre com um grave a mais por baixo. Cheia a
## carga, toca uma vez o aviso (um sino brilhante) para o jogador saber que não adianta mais
## segurar. Tudo sai de tools_src/compose_fireball_tiers.py.

enum Tier { SMALL, MEDIUM, FULL }

## A carga (0 a 1) de onde começa cada faixa acima da fraca: quase cheia já conta como cheia
## (soltar um instante antes do topo não deve perder o estrondo).
const MEDIUM_FROM: float = 0.35
const FULL_FROM: float = 0.95
const THROW_BY_TIER: Dictionary[Tier, AudioStream] = {
	Tier.SMALL: preload("res://art/audio/fireball_throw_small.tres"),
	Tier.MEDIUM: preload("res://art/audio/fireball_throw_medium.tres"),
	Tier.FULL: preload("res://art/audio/fireball_throw_full.tres"),
}
const BURST_BY_TIER: Dictionary[Tier, AudioStream] = {
	Tier.SMALL: preload("res://art/audio/fireball_burst_small.tres"),
	Tier.MEDIUM: preload("res://art/audio/fireball_burst_medium.tres"),
	Tier.FULL: preload("res://art/audio/fireball_burst_full.tres"),
}
## Dentro da faixa o tom ainda desce com a carga (fator), para dois níveis (FireballLevels) da mesma
## faixa não soarem iguais; acima da cheia desce tanto por 1,0 de carga a mais.
const MEDIUM_PITCHES: Vector2 = Vector2(1.14, 0.94)
const OVER_PITCH_DROP: float = 0.25
const FULL_CHARGE_CUE: AudioStream = preload("res://art/audio/fireball_full_charge.wav")


## A faixa de uma bola carregada até charge_ratio (1 = a cheia de sempre; mais, acima dela).
static func tier_for(charge_ratio: float) -> Tier:
	if charge_ratio >= FULL_FROM:
		return Tier.FULL

	return Tier.MEDIUM if charge_ratio >= MEDIUM_FROM else Tier.SMALL


## O fator do tom de uma bola com essa carga.
static func pitch_for(charge_ratio: float) -> float:
	match tier_for(charge_ratio):
		Tier.MEDIUM:
			return remap(charge_ratio, MEDIUM_FROM, FULL_FROM, MEDIUM_PITCHES.x, MEDIUM_PITCHES.y)
		Tier.FULL:
			return 1.0 - maxf(charge_ratio - 1.0, 0.0) * OVER_PITCH_DROP
		_:
			return 1.0


## O som do arremesso de uma bola com essa carga.
static func throw_for(charge_ratio: float) -> AudioStream:
	return THROW_BY_TIER[tier_for(charge_ratio)]


## O som do estouro de uma bola com essa carga.
static func burst_for(charge_ratio: float) -> AudioStream:
	return BURST_BY_TIER[tier_for(charge_ratio)]
