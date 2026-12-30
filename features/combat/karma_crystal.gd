class_name KarmaCrystal
extends MeshInstance3D
## O cristal em cima da cabeça de todo mundo (jogador, moradores, bichos e bandidos): diz se é de
## paz ou matador. Bicho hostil e chefe: sempre vermelho (dono, 24/12). Os outros: verde sem
## mortes; cada jogador ou morador que matou puxa a cor para o vermelho (inteiro em RED_KILLS) e,
## matando muitos, para o preto (BLACK_KILLS). Travar no bicho não muda
## o cristal: quem diz qual está travado é só o ponto branco do TargetLock (LockDot, 13/12).
## Gira e flutua no shader (karma_crystal.gdshader): nada por quadro aqui.

const NODE_NAME: StringName = &"KarmaCrystal"
const PEACEFUL_COLOR: Color = Color(0.25, 0.95, 0.35)
const KILLER_COLOR: Color = Color(0.92, 0.12, 0.1)
const MASS_KILLER_COLOR: Color = Color(0.03, 0.02, 0.03)
const RED_KILLS: int = 5
const BLACK_KILLS: int = 20
## Ponta de cima, ponta de baixo (mais comprida) e meia largura do cristal, em metros.
const TOP_TIP: float = 0.1
const BOTTOM_TIP: float = 0.16
const HALF_WIDTH: float = 0.065
const SIDES: int = 4
## Some ao longe (m), para o campo cheio de bichos não virar um céu de cristais.
const SHOWN_UP_TO: float = 60.0
const SHADER: Shader = preload("res://features/combat/karma_crystal.gdshader")
## Segunda passada: o contorno grosso em volta do cristal do alvo travado.
const OUTLINE_SHADER: Shader = preload("res://features/combat/karma_crystal_outline.gdshader")

static var _mesh: ArrayMesh
static var _material: ShaderMaterial

var kills: int = 0
## Ataca quem vê: vermelho, tenha matado ou não.
var is_hostile: bool = false:
	set(value):
		is_hostile = value
		_paint()


## Põe o cristal em `owner`, `height` metros acima da origem dele, já com `starting_kills`.
static func attach(owner: Node3D, height: float, starting_kills: int = 0) -> KarmaCrystal:
	var crystal: KarmaCrystal = KarmaCrystal.new()

	crystal.name = NODE_NAME
	crystal.kills = starting_kills
	crystal.position.y = height
	owner.add_child(crystal)

	return crystal


## O cristal de alguém (procura dentro do nó), ou null.
static func of(node: Node) -> KarmaCrystal:
	if node == null:
		return null

	return node.find_child(NODE_NAME, true, false) as KarmaCrystal


## Quem matou um jogador ou morador fica mais vermelho.
static func credit_kill(killer: Node) -> void:
	var crystal: KarmaCrystal = of(killer)

	if crystal != null:
		crystal.add_kill()


static func color_for(kill_count: int) -> Color:
	if kill_count <= RED_KILLS:
		return PEACEFUL_COLOR.lerp(KILLER_COLOR, float(kill_count) / RED_KILLS)

	var darkening: float = float(kill_count - RED_KILLS) / (BLACK_KILLS - RED_KILLS)

	return KILLER_COLOR.lerp(MASS_KILLER_COLOR, minf(darkening, 1.0))


func _ready() -> void:
	mesh = _shared_mesh()
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visibility_range_end = SHOWN_UP_TO
	set_instance_shader_parameter(&"phase", randf() * TAU)
	_paint()


func color() -> Color:
	return KILLER_COLOR if is_hostile else color_for(kills)


func add_kill() -> void:
	kills += 1
	_paint()


func _paint() -> void:
	set_instance_shader_parameter(&"crystal_color", color())


## Um cristal só para todos: duas pirâmides de SIDES faces, a de baixo mais comprida, faces chatas.
static func _shared_mesh() -> ArrayMesh:
	if _mesh != null:
		return _mesh

	var tool: SurfaceTool = SurfaceTool.new()
	var top: Vector3 = Vector3.UP * TOP_TIP
	var bottom: Vector3 = Vector3.DOWN * BOTTOM_TIP

	_material = ShaderMaterial.new()
	_material.shader = SHADER
	_material.next_pass = ShaderMaterial.new()
	(_material.next_pass as ShaderMaterial).shader = OUTLINE_SHADER
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)

	for side in SIDES:
		var here: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, TAU * side / SIDES) * HALF_WIDTH
		var next: Vector3 = (
			Vector3.FORWARD.rotated(Vector3.UP, TAU * (side + 1) / SIDES) * HALF_WIDTH
		)

		_add_faces(tool, [top, next, here, bottom, here, next])

	tool.generate_normals()
	tool.set_material(_material)
	_mesh = tool.commit()

	return _mesh


static func _add_faces(tool: SurfaceTool, corners: Array[Vector3]) -> void:
	for corner in corners:
		tool.add_vertex(corner)
