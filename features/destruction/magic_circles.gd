class_name MagicCircles
extends RefCounted
## Os círculos mágicos do jogo, um por força da natureza, para qualquer magia usar: material_of(FIRE)
## é o mesmo fogo na explosão, na bola de fogo e no que vier. Cada máscara (art/vfx/circles, desenhada
## por tools_src/build_magic_circles.py a partir do diagrama real da coisa) traz as runas, a figura e
## o selo nos três canais.
##
## Na explosão cada círculo soma uma coisa que deixa uma explosão de verdade mais forte, na ordem em
## que ela acontece (EXPLOSION).

enum Kind {
	PLAIN,
	## A faísca: sem chama não há o que crescer.
	FIRE,
	## O carbono que queima: mais combustível, mais energia.
	FUEL,
	## O oxigênio: sem ele o combustível não queima por inteiro.
	AIR,
	## O turbilhão mistura os dois, e a chama corre muito mais depressa.
	VORTEX,
	## A mistura já quente reage sozinha, quase toda ao mesmo tempo.
	HEAT,
	## Apertada, a mesma mistura cabe em muito menos espaço.
	PRESSURE,
	## Presa numa casca que não cede, a pressão se acumula até romper.
	SEAL,
	## A chama passa do som e vira detonação: a onda de choque queima o que encontra.
	SHOCK,
	## A onda que volta do chão alcança a primeira, e as duas viram uma só, mais forte.
	ECHO,
	## O raio arranca os elétrons do ar: o gás vira plasma.
	LIGHTNING,
	## Tudo cai para o centro ao mesmo tempo, a implosão que aperta o plasma.
	GRAVITY,
	## No centro os núcleos se juntam: a mesma fogueira do Sol.
	SUN,
}

const EXPLOSION: Array[Kind] = [
	Kind.FIRE,
	Kind.FUEL,
	Kind.AIR,
	Kind.VORTEX,
	Kind.HEAT,
	Kind.PRESSURE,
	Kind.SEAL,
	Kind.SHOCK,
	Kind.ECHO,
	Kind.LIGHTNING,
	Kind.GRAVITY,
	Kind.SUN,
]
const MASKS: Dictionary[Kind, Texture2D] = {
	Kind.PLAIN: preload("res://art/vfx/circles/plain.png"),
	Kind.FIRE: preload("res://art/vfx/circles/fire.png"),
	Kind.FUEL: preload("res://art/vfx/circles/fuel.png"),
	Kind.AIR: preload("res://art/vfx/circles/air.png"),
	Kind.VORTEX: preload("res://art/vfx/circles/vortex.png"),
	Kind.HEAT: preload("res://art/vfx/circles/heat.png"),
	Kind.PRESSURE: preload("res://art/vfx/circles/pressure.png"),
	Kind.SEAL: preload("res://art/vfx/circles/seal.png"),
	Kind.SHOCK: preload("res://art/vfx/circles/shock.png"),
	Kind.ECHO: preload("res://art/vfx/circles/echo.png"),
	Kind.LIGHTNING: preload("res://art/vfx/circles/lightning.png"),
	Kind.GRAVITY: preload("res://art/vfx/circles/gravity.png"),
	Kind.SUN: preload("res://art/vfx/circles/sun.png"),
}
const MATERIAL: ShaderMaterial = preload("res://art/vfx/magic_circle.tres")

static var _materials: Dictionary[Kind, ShaderMaterial] = {}


## O material do círculo, o mesmo para todos os que o desenham.
static func material_of(kind: Kind) -> ShaderMaterial:
	if not _materials.has(kind):
		var material: ShaderMaterial = MATERIAL.duplicate()

		material.set_shader_parameter(&"mask", MASKS[kind])
		_materials[kind] = material

	return _materials[kind]
