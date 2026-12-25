class_name RenderPrimer
extends SubViewport
## Mostra ao motor, numa cena miúda e antes de o mundo carregar, tudo o que ele liga conforme vê:
## SSAO e luz indireta (normal e rugosidade), sonda de reflexo, luz com sombra em cubo e a de foco.
## Ele só prepara as pipelines do que já viu: sem isto as malhas carregadas antes do primeiro quadro
## ficavam sem metade delas, e tudo compilava de novo já com o jogo na tela (doc do Godot, "Reducing
## stutter from shader compilations", Pipeline precompilation features). Os efeitos de imagem do
## jogo (WorldCompositor) são shaders de cálculo: ficam prontos aqui também.

const SIDE: int = 64
## O que ele viu num quadro vale a partir do seguinte.
const FRAMES: int = 3


func _init() -> void:
	var here: WorldEnvironment = WorldEnvironment.new()
	var eye: Camera3D = Camera3D.new()

	size = Vector2i.ONE * SIDE
	own_world_3d = true
	render_target_update_mode = SubViewport.UPDATE_ALWAYS
	here.environment = _environment()
	here.compositor = WorldCompositor.with_effects()
	add_child(here)
	add_child(eye)
	eye.position.z = 3.0
	add_child(_floor())
	add_child(ReflectionProbe.new())
	add_child(_shaded(OmniLight3D.new()))
	add_child(_shaded(SpotLight3D.new()))
	add_child(_shaded(DirectionalLight3D.new()))


func _ready() -> void:
	var window: Viewport = get_parent().get_viewport()

	msaa_3d = window.msaa_3d
	use_taa = window.use_taa


static func _environment() -> Environment:
	var environment: Environment = Environment.new()

	environment.ssao_enabled = true
	environment.ssil_enabled = true

	return environment


static func _floor() -> MeshInstance3D:
	var body: MeshInstance3D = MeshInstance3D.new()
	var paint: StandardMaterial3D = StandardMaterial3D.new()

	body.mesh = BoxMesh.new()
	body.mesh.material = paint

	return body


static func _shaded(light: Light3D) -> Light3D:
	light.shadow_enabled = true
	light.position = Vector3(1.0, 1.5, 1.0)

	return light
