class_name MagicCircles
extends RefCounted
## Os círculos mágicos do jogo, um por força da natureza, para qualquer magia usar:
## material_of(FIRE) é o mesmo fogo na explosão, na bola de fogo e no que vier. Cada máscara
## (art/vfx/circles, desenhada por tools_src/build_magic_circles.py a partir do diagrama real da
## coisa) traz as runas, a figura e o selo nos três canais.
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
## A cor de cada força, a que ela tem de verdade quando tem uma: fogo laranja, plasma violeta, Sol
## branco-dourado. A onda de choque fica com o carmesim da magia.
const COLORS: Dictionary[Kind, Color] = {
	Kind.PLAIN: Color(1.0, 0.02, 0.1),
	Kind.FIRE: Color(1.0, 0.2, 0.01),
	Kind.FUEL: Color(0.95, 0.42, 0.04),
	Kind.AIR: Color(0.12, 0.7, 1.0),
	Kind.VORTEX: Color(0.05, 0.95, 0.5),
	Kind.HEAT: Color(1.0, 0.08, 0.01),
	Kind.PRESSURE: Color(0.08, 0.25, 1.0),
	Kind.SEAL: Color(1.0, 0.62, 0.08),
	Kind.SHOCK: Color(1.0, 0.02, 0.1),
	Kind.ECHO: Color(1.0, 0.06, 0.5),
	Kind.LIGHTNING: Color(0.5, 0.18, 1.0),
	Kind.GRAVITY: Color(0.22, 0.06, 0.9),
	Kind.SUN: Color(1.0, 0.8, 0.35),
}
## Quanto o halo é mais escuro que o traço, e quanto o miolo do traço puxa para o branco.
const HALO_DARKEN: float = 0.4
const HOT_WHITEN: float = 0.5
const MATERIAL: ShaderMaterial = preload("res://art/vfx/magic_circle.tres")

static var _materials: Dictionary[Kind, ShaderMaterial] = {}


## O material do círculo, o mesmo para todos os que o desenham.
static func material_of(kind: Kind) -> ShaderMaterial:
	if not _materials.has(kind):
		var material: ShaderMaterial = MATERIAL.duplicate()
		var color: Color = COLORS[kind]

		material.set_shader_parameter(&"mask", MASKS[kind])
		material.set_shader_parameter(&"line_color", color)
		material.set_shader_parameter(&"halo_color", color.darkened(HALO_DARKEN))
		material.set_shader_parameter(&"hot_color", color.lerp(Color.WHITE, HOT_WHITEN))
		_materials[kind] = material

	return _materials[kind]
