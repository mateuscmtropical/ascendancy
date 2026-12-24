class_name StrikeGlint
extends MeshInstance3D
## O brilho que diz a hora: na arma do chefe, um instante antes de cada acerto. Dourado, o escudo na
## hora apara (TimelyDefence); vermelho, o golpe pega em volta inteira e só rolando. No escudo, o
## estalo branco de quem aparou. Desenho por cima de tudo, para se ler por trás do corpo grande.
## Referências: o brilho da arma em Elden Ring e o sinal vermelho de Sekiro. Números do Claude.

enum Kind { GUARDABLE, FIERCE, CAUGHT }

const COLORS: Dictionary[Kind, Color] = {
	Kind.GUARDABLE: Color(2.6, 1.9, 0.7),
	Kind.FIERCE: Color(2.8, 0.25, 0.12),
	Kind.CAUGHT: Color(2.4, 2.5, 2.8),
}
const SIZES: Dictionary[Kind, float] = {Kind.GUARDABLE: 1.5, Kind.FIERCE: 2.0, Kind.CAUGHT: 1.7}
## Quanto antes do acerto ele acende: o tempo de reagir e ainda cair na janela do escudo.
const AHEAD: float = 0.42
const SECONDS: float = 0.3
const SHADER: Shader = preload("res://art/shaders/strike_glint.gdshader")

static var _looks: Dictionary[Kind, ShaderMaterial] = {}


static func flash(world: Node, spot: Vector3, kind: Kind) -> StrikeGlint:
	var glint: StrikeGlint = StrikeGlint.new()
	var quad: QuadMesh = QuadMesh.new()

	quad.size = Vector2.ONE * SIZES[kind]
	quad.material = _look_of(kind)
	glint.mesh = quad
	glint.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glint.top_level = true
	glint.position = spot
	world.add_child(glint)
	glint._shine()

	return glint


static func _look_of(kind: Kind) -> ShaderMaterial:
	if not _looks.has(kind):
		var look: ShaderMaterial = ShaderMaterial.new()

		look.shader = SHADER
		look.set_shader_parameter(&"tint", COLORS[kind])
		look.render_priority = 10
		_looks[kind] = look

	return _looks[kind]


func _shine() -> void:
	var shining: Tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)

	set_instance_shader_parameter(&"age", 0.0)
	shining.tween_method(
		func(age: float) -> void: set_instance_shader_parameter(&"age", age), 0.0, 1.0, SECONDS
	)
	shining.tween_callback(queue_free)
