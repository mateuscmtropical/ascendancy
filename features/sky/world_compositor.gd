class_name WorldCompositor
extends Node
## Põe no mundo os efeitos de imagem do jogo (sombra de contato e rastro de movimento) e conta à
## sombra de contato, a cada quadro, onde está a luz do sol ou da lua. Quem os liga é o menu.

## Com esta força de luz, a sombra de contato é inteira; a do luar é mais fraca.
const FULL_LIGHT: float = 0.6

var _sun: DirectionalLight3D


func _init(world: WorldEnvironment, sun: DirectionalLight3D) -> void:
	name = "WorldCompositor"
	_sun = sun
	world.compositor = Compositor.new()
	world.compositor.compositor_effects = [ContactShadow.shared(), MotionBlur.shared()]


func _process(_delta: float) -> void:
	var shadow: ContactShadow = ContactShadow.shared()

	shadow.light_share = share_of(_sun)
	shadow.toward_light = _sun.global_basis.z


func _exit_tree() -> void:
	ContactShadow.shared().light_share = 0.0


static func share_of(sun: DirectionalLight3D) -> float:
	return clampf(sun.light_energy / FULL_LIGHT, 0.0, 1.0) if sun.visible else 0.0
