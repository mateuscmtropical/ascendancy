class_name BladeEnergy
extends Node3D
## O poder azul da espada do cavaleiro renegado (dono, 21/12: "não é algo fixo como aço pintado de
## azul"). Vem pendurado no .glb importado (knight_power_import.gd), então a espada do chefe e a do
## herói são a mesma. Três partes: o fio e o desenho da lâmina com brilho que corre
## (art/vfx/knight_power.tres), línguas finas que se soltam do fio (PowerWisps) e poucas fagulhas.
##
## Quem segura a espada só diz a força: BladeEnergy.of(espada).power = 0 a 1. O resto sai daqui: a
## energia fica para trás da lâmina e cresce com a velocidade da ponta dela.

const NODE_NAME: String = "BladeEnergy"
## As línguas de cada fio: mais juntas e compridas nas asas do que na ponta.
const TONGUES_PER_SIDE: int = 26
const TONGUE_LENGTH: Vector2 = Vector2(0.17, 0.055)
const EDGE_STEPS: int = 64
const FURY_SPARKS: GradientTexture1D = preload("res://art/vfx/knight_fury_sparks.tres")

static var _tongues_by_mesh: Dictionary[Mesh, ArrayMesh] = {}

## A força pedida por quem segura a espada, de 0 a 1.
var power: float:
	set(value):
		_tongues.power = value
	get:
		return _tongues.power

var _usual_sparks: ParticleProcessMaterial
var _own_sparks: ParticleProcessMaterial

@onready var _tongues: PowerWisps = $Tongues
@onready var _sparks: GPUParticles3D = $Sparks


## A energia desta arma, ou null se ela não tem.
static func of(weapon: Node3D) -> BladeEnergy:
	return weapon.get_node_or_null(NODE_NAME) as BladeEnergy if weapon != null else null


## A força de cada momento na mão do herói.
static func power_of(is_in_hand: bool, is_cutting: bool) -> float:
	if not is_in_hand:
		return PowerWisps.STOWED

	return PowerWisps.CUTTING if is_cutting else PowerWisps.HELD


func _ready() -> void:
	var blade: MeshInstance3D = blade_of(get_parent())

	if not _tongues_by_mesh.has(blade.mesh):
		_tongues_by_mesh[blade.mesh] = _build_tongues(blade.mesh)

	_tongues.mesh = _tongues_by_mesh[blade.mesh]
	_tongues.custom_aabb = blade.mesh.get_aabb().grow(PowerWisps.REACH)
	_tongues.lit = blade
	_tongues.tracked = get_parent().find_child("blade_tip", true, false)


func _process(_delta: float) -> void:
	_sparks.amount_ratio = _tongues.shown_power()


## As fagulhas da lâmina também ficam roxas, só nesta espada.
func enrage() -> void:
	spark(FURY_SPARKS)


## As fagulhas desta espada mudam de cor; null, as do azul de sempre.
func spark(ramp: GradientTexture1D) -> void:
	if _usual_sparks == null:
		_usual_sparks = _sparks.process_material
		_own_sparks = _usual_sparks.duplicate()

	_own_sparks.color_ramp = ramp if ramp != null else _usual_sparks.color_ramp
	_sparks.process_material = _own_sparks


## A malha da arma que tem a superfície de poder.
static func blade_of(weapon: Node) -> MeshInstance3D:
	for mesh: MeshInstance3D in weapon.find_children("*", "MeshInstance3D", true, false):
		if PowerWisps.surface_of(mesh.mesh) >= 0:
			return mesh

	return null


## As línguas, plantadas na borda dos dois fios.
static func _build_tongues(blade: Mesh) -> ArrayMesh:
	var generator: RandomNumberGenerator = RandomNumberGenerator.new()
	var roots: Array[Array] = []

	generator.seed = 7

	for side: float in [-1.0, 1.0]:
		var edge: Array[Vector3] = edge_of(blade, side)

		for index in TONGUES_PER_SIDE:
			var share: float = pow((index + generator.randf()) / TONGUES_PER_SIDE, 1.6) * 0.97

			roots.append([edge[roundi(share * (edge.size() - 1))], _way_of(side, share, generator)])

	return PowerWisps.build(roots, 7)


## Os pontos da borda de um lado (os vértices sem espessura: V = 1 no fio forte, 3 no fraco), do
## cabo à ponta, a passos iguais. Pela UV e não pelo x: a adaga é curva e a ponta passa do meio.
static func edge_of(blade: Mesh, side: float) -> Array[Vector3]:
	var arrays: Array = blade.surface_get_arrays(PowerWisps.surface_of(blade))
	var places: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var rim_place: float = 1.0 if side > 0.0 else 3.0
	var rim: Array[Vector3] = []
	var even: Array[Vector3] = []

	for index in points.size():
		if absf(places[index].y - rim_place) < 0.01:
			rim.append(points[index])

	rim.sort_custom(func(one: Vector3, two: Vector3) -> bool: return one.y < two.y)

	for step in EDGE_STEPS:
		var height: float = lerpf(rim[0].y, rim[-1].y, step / (EDGE_STEPS - 1.0))
		var after: int = rim.find_custom(
			func(point: Vector3) -> bool: return point.y >= height - 0.0001
		)

		even.append(rim[maxi(after, 0)])

	return even


## Nas asas o fogo abre para fora e volta para o cabo; adiante corre para a ponta.
static func _way_of(side: float, share: float, generator: RandomNumberGenerator) -> Vector3:
	var near_wings: float = pow(1.0 - share, 2.0)
	var length: float = lerpf(TONGUE_LENGTH.y, TONGUE_LENGTH.x, near_wings)
	var along: float = lerpf(0.9, -0.25, near_wings)

	return (
		Vector3(side * 0.8, along, generator.randf_range(-0.35, 0.35)).normalized()
		* length
		* generator.randf_range(0.65, 1.25)
	)
