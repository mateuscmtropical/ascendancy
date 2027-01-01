@tool
class_name PowerWisps
extends MeshInstance3D
## Fiapos de poder azul que se soltam de uma peça do cavaleiro renegado (do fio da espada, da
## viseira e das ombreiras): línguas finas que nascem na raiz, sobem, ficam para trás do movimento e
## somem (art/vfx/knight_wisps.tres, a fita de fogo da mula sem cabeça). Também acende a peça de que
## saem: a força vai para o material de poder da malha dona (art/vfx/knight_power.tres), e a da
## cabeça leva também o arrasto do movimento ao penacho dela (art/vfx/knight_crest.tres).
## Nascem na importação dos .glb (knight_power_import.gd), então seguem a peça na mão ou no corpo de
## quem for. Quem usa só diz a força: PowerWisps.ignite(raiz, 0 a 1), ou a de um nó em power.

const STOWED: float = 0.15
const HELD: float = 0.5
const CUTTING: float = 0.85
## O chefe na última fase.
const FURY: float = 1.0

const MATERIAL: ShaderMaterial = preload("res://art/vfx/knight_wisps.tres")
const POWER: ShaderMaterial = preload("res://art/vfx/knight_power.tres")
## O mesmo poder em fúria (dono, 23/12: "berserk deixe os efeitos azuis da armadura roxos").
const FURY_MATERIAL: ShaderMaterial = preload("res://art/vfx/knight_fury_wisps.tres")
const FURY_POWER: ShaderMaterial = preload("res://art/vfx/knight_fury_power.tres")
const POWER_MATERIAL: String = "M_KnightPower"
const POWER_PARAMETER: StringName = &"power"
const BURN_PARAMETER: StringName = &"burn"
const DRIFT_PARAMETER: StringName = &"drift"
const GONE_PARAMETER: StringName = &"gone"
## A força mostrada sobe depressa no golpe e assenta devagar (por segundo).
const RISE_RATE: float = 9.0
const FALL_RATE: float = 2.2
## A esta velocidade (m/s) a força mostrada ganha FAST_BOOST.
const FAST_SPEED: float = 14.0
const FAST_BOOST: float = 0.4
## Quanto o poder sobe parado (m) e quantos segundos de movimento ele fica para trás, até o limite.
const RISE_REACH: float = 0.09
const LAG_SECONDS: float = 0.035
const MOST_LAG: float = 0.42
## Um salto maior que isto num quadro (m) é o corpo mudando de lugar, não movimento.
const JUMP: float = 3.0
## Quanto as línguas acendem sem força nenhuma e com toda ela.
const BURN_RANGE: Vector2 = Vector2(0.42, 1.12)
const ROWS: int = 6
## Os dois triângulos de cada fileira da língua.
const CORNERS: Array[Vector2] = [
	Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)
]
const WIDTH_SHARE: float = 0.3
## O osso cujos fiapos arrastam o penacho.
const CREST_BONE: String = "Head"
## Quanto da língua nasce para dentro da peça.
const ROOTED: float = 0.12
const REACH: float = 0.7

## O osso que elas seguem, no esqueleto em que a peça está (vazio: seguem o pai).
@export var bone_name: String = ""

## A força pedida, de 0 a 1.
var power: float = HELD:
	set(value):
		power = clampf(value, 0.0, 1.0)

## Quanto o dono já sumiu ao morrer (CreatureVanish), de 0 a 1: os fiapos e o azul vão com ele.
var gone: float = 0.0

## A malha que acende junto e o ponto cuja velocidade conta (sem ele, o próprio nó).
var lit: MeshInstance3D
var tracked: Node3D

var _shown: float = HELD
var _velocity: Vector3
var _last_spot: Vector3
var _skeleton: Skeleton3D
var _bone: int = -1
var _from_rest: Transform3D


func _ready() -> void:
	material_override = MATERIAL
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	if lit == null:
		lit = get_parent() as MeshInstance3D

	if tracked == null:
		tracked = self

	_show_power()


func _enter_tree() -> void:
	_skeleton = null

	if not bone_name.is_empty():
		_find_bone.call_deferred()


## A peça já no esqueleto de quem a veste (PlayerOutfit troca a malha de pai).
func _find_bone() -> void:
	_skeleton = get_parent().get_parent() as Skeleton3D if is_inside_tree() else null

	if _skeleton != null:
		_bone = _skeleton.find_bone(bone_name)
		_from_rest = _skeleton.get_bone_global_rest(_bone).affine_inverse()
		_follow_bone()
		_last_spot = tracked.global_position


## Acende tudo que é do cavaleiro sob este nó (a espada e a armadura) com esta força.
static func ignite(root: Node, strength: float) -> void:
	for wisps: PowerWisps in root.find_children("*", "PowerWisps", true, false):
		wisps.power = strength


## Tudo que é do cavaleiro sob este nó troca o azul pelo roxo da fúria, só neste corpo.
static func enrage(root: Node) -> void:
	dress(root, FURY_MATERIAL, FURY_POWER)


## Tudo que é do cavaleiro sob este nó solta estas línguas e brilha com este poder, só neste corpo.
static func dress(root: Node, tongues: ShaderMaterial, energy: ShaderMaterial) -> void:
	for wisps: PowerWisps in root.find_children("*", "PowerWisps", true, false):
		var surface: int = surface_of(wisps.lit.mesh) if wisps.lit != null else -1

		wisps.material_override = tongues

		if surface >= 0:
			wisps.lit.set_surface_override_material(surface, energy)


## A força que se vê agora: a pedida mais a do movimento.
func shown_power() -> float:
	return _shown * (1.0 - gone)


func _process(delta: float) -> void:
	if delta <= 0.0:
		return

	if _skeleton != null:
		_follow_bone()

	var step: Vector3 = tracked.global_position - _last_spot
	var velocity: Vector3 = step / delta if step.length() < JUMP else Vector3.ZERO
	var target: float
	var rate: float

	_last_spot = tracked.global_position
	_velocity = _velocity.lerp(velocity, minf(1.0, delta * 25.0))
	target = minf(1.0, power + FAST_BOOST * minf(_velocity.length() / FAST_SPEED, 1.0))
	rate = RISE_RATE if target > _shown else FALL_RATE
	_shown = move_toward(_shown, target, rate * delta)
	_show_power()


func _follow_bone() -> void:
	transform = _skeleton.get_bone_global_pose(_bone) * _from_rest


func _show_power() -> void:
	var lag: Vector3 = (-_velocity * LAG_SECONDS).limit_length(MOST_LAG)
	var drift: Vector3 = Vector3.UP * RISE_REACH * (0.5 + _shown) + lag

	set_instance_shader_parameter(
		BURN_PARAMETER, lerpf(BURN_RANGE.x, BURN_RANGE.y, _shown) * (1.0 - gone)
	)

	if is_inside_tree():
		set_instance_shader_parameter(DRIFT_PARAMETER, global_basis.inverse() * drift)

	if lit != null:
		lit.set_instance_shader_parameter(POWER_PARAMETER, _shown)
		lit.set_instance_shader_parameter(GONE_PARAMETER, gone)

	if lit != null and bone_name == CREST_BONE and lit.is_inside_tree():
		lit.set_instance_shader_parameter(DRIFT_PARAMETER, lit.global_basis.inverse() * drift)


## A superfície de poder da malha, ou -1.
static func surface_of(body: Mesh) -> int:
	for surface in body.get_surface_count() if body != null else 0:
		var material: Material = body.surface_get_material(surface)

		if material != null and material.resource_name == POWER_MATERIAL:
			return surface

	return -1


## A malha das línguas: roots = (raiz, rumo com o tamanho dela). NORMAL é o rumo de cada uma, UV =
## (lado, raiz à ponta), UV2 = (semente, largura), como a malha da mula.
static func build(roots: Array[Array], variety: int) -> ArrayMesh:
	var generator: RandomNumberGenerator = RandomNumberGenerator.new()
	var tool: SurfaceTool = SurfaceTool.new()

	generator.seed = variety
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)

	for root in roots:
		_add_tongue(tool, root[0], root[1], generator.randf())

	return tool.commit()


static func _add_tongue(tool: SurfaceTool, root: Vector3, way: Vector3, variety: float) -> void:
	for index in ROWS * CORNERS.size():
		var corner: Vector2 = CORNERS[index % CORNERS.size()]
		var tip_share: float = (index / CORNERS.size() + corner.y) / ROWS

		tool.set_normal(way.normalized())
		tool.set_uv(Vector2(corner.x, tip_share))
		tool.set_uv2(Vector2(variety, way.length() * WIDTH_SHARE))
		tool.add_vertex(root + way * (tip_share - ROOTED))
