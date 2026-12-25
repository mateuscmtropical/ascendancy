class_name WorldCompositor
extends Node
## Põe no mundo os efeitos de imagem do jogo (sombra de contato, raios de sol e rastro de
## movimento) e conta aos dois primeiros, a cada quadro, onde está a luz do sol ou da lua.
## Quem os liga é o menu.

## Com esta força de luz, a sombra de contato é inteira; a do luar é mais fraca.
const FULL_LIGHT: float = 0.6
## Abaixo desta força a luz pode ser a da lua (DayNightCycle.MOON_ENERGY): sem raios.
const MOON_LIGHT: float = 0.32

var _sun: DirectionalLight3D


func _init(world: WorldEnvironment, sun: DirectionalLight3D) -> void:
	name = "WorldCompositor"
	_sun = sun
	world.compositor = with_effects()


func _process(_delta: float) -> void:
	var shadow: ContactShadow = ContactShadow.shared()

	shadow.light_share = share_of(_sun)
	shadow.toward_light = _sun.global_basis.z
	SunShafts.shared().sun_share = sun_share_of(_sun)
	SunShafts.shared().toward_sun = _sun.global_basis.z


func _exit_tree() -> void:
	ContactShadow.shared().light_share = 0.0
	SunShafts.shared().sun_share = 0.0


static func with_effects() -> Compositor:
	var compositor: Compositor = Compositor.new()

	compositor.compositor_effects = [
		ContactShadow.shared(), SunShafts.shared(), MotionBlur.shared()
	]

	return compositor


static func share_of(sun: DirectionalLight3D) -> float:
	return clampf(sun.light_energy / FULL_LIGHT, 0.0, 1.0) if sun.visible else 0.0


static func sun_share_of(sun: DirectionalLight3D) -> float:
	return clampf((sun.light_energy - MOON_LIGHT) / FULL_LIGHT, 0.0, 1.0) if sun.visible else 0.0
