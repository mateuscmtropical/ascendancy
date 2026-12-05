class_name BreakablePiece
extends RigidBody3D
## Pedaço do cenário parado no lugar (congelado, colide como parede) até um impacto com mais
## energia do que ele aguenta. Solto, voa com a física, larga quem estava apoiado nele, bate no
## chão com som, dorme parado e some depois de um tempo (Destruction cuida de quando e como). Solto,
## ainda pode ser chutado.

signal broke_free(piece: BreakablePiece)
signal scorched(piece: BreakablePiece)
signal struck(piece: BreakablePiece)
## Um golpe partiu a peça em plane (no espaço dela): ela ficou com a parte de baixo e upper saiu
## solta.
signal sliced(piece: BreakablePiece, upper: BreakablePiece, plane: Plane)

const FROZEN_LAYERS: int = Destruction.WORLD_LAYER | Destruction.BREAKABLE_LAYER
const LOOSE_LAYERS: int = Destruction.DEBRIS_LAYER | Destruction.BREAKABLE_LAYER
const LOOSE_MASK: int = (
	Destruction.WORLD_LAYER | Destruction.PLAYER_LAYER | Destruction.DEBRIS_LAYER
)
## Velocidade de saída: raiz da energia que sobrou (energia cinética cresce com o quadrado).
const LAUNCH_SPEED_PER_ROOT_ENERGY: float = 0.7
## Quem quebra sempre sai com pelo menos isso: peça que só se solta parece descolar, não quebrar.
const MIN_LAUNCH_SPEED: float = 2.5
const MAX_LAUNCH_SPEED: float = 11.0
## O que um corte solta escorrega no plano dele, sem girar; mais devagar atola no atrito.
const MAX_SLIDE_SPEED: float = 7.0
## Face recém-cortada escorrega: o que o corte solta perde quase todo o atrito.
const SLIDE_FRICTION: float = 0.2
## Giro de quem sai voando, em rad/s por m/s de saída.
const SPIN_PER_SPEED: float = 0.6
## Entulho solto que leva outro golpe: empurrado com esta fração da energia que chega.
const LOOSE_PUSH_SHARE: float = 0.5
## Quanto tempo o pedaço solto fica no chão antes de sumir, e quanto leva sumindo.
const LOOSE_SECONDS: float = 30.0
const FADE_SECONDS: float = 0.8
## Batida no chão abaixo disso não faz som.
const KNOCK_SPEED: float = 1.5
## Energia equivalente do som de uma batida, por m/s.
const KNOCK_ENERGY_PER_SPEED: float = 4.0
const KNOCKS_PER_PIECE: int = 2
## Fatia logo acima do pedaço onde procura quem está sentado nele.
const SUPPORT_PROBE_HEIGHT: float = 0.06
const SUPPORT_PROBE_INSET: float = 0.04
## Quanto o casco de um pedaço pré-fraturado encolhe em cada canto.
const HULL_SHRINK: float = 0.008
## Explosão parte as peças fatiáveis este tanto acima do centro dela (o corte, na altura da lâmina).
const BLAST_SLICE_LIFT: float = 0.5
## Massa por metro cúbico da caixa do pedaço.
const DENSITY: float = 600.0

const BLOCK_SHADER: Shader = preload("res://art/shaders/breakable_block.gdshader")
## Os valores de fábrica do breakable_block.gdshader, postos em todo material de bloco: ler de volta
## (SootyMaterials) o que não foi posto perguntava à thread de desenho no meio do estouro.
const BLOCK_DEFAULTS: Dictionary[StringName, Variant] = {
	&"edge_width": 0.07,
	&"blotch_strength": 0.12,
	&"blotch_scale": 2.2,
	&"grain_strength": 0.0,
	&"grain_scale": 22.0,
	&"grain_axis": Vector3.RIGHT,
}

static var _box_meshes: Dictionary[String, BoxMesh] = {}

@export var substance: Destruction.Substance = Destruction.Substance.WOOD
## Mais firme que o material comum (porta de tábua grossa): multiplica a resistência.
@export var toughness: float = 1.0

var is_loose: bool = false
## Já está sumindo (Destruction.fade_out): não colide mais e a malha encolhe.
var is_fading: bool = false
## Peças pregadas juntas (tábuas de uma porta): quando uma quebra, todas saem com ela. Nas
## fatiáveis (colunas do morro), o corte que parte uma corre pelas outras do mesmo trecho.
var linked_pieces: Array[BreakablePiece] = []
## Peça que o golpe parte no plano dele em vez de soltar inteira (colunas do morro): o corte passa
## onde a lâmina passou, e a explosão leva só o que está acima dela.
var is_sliceable: bool = false

var _local_bounds: AABB = AABB(Vector3(-0.5, -0.5, -0.5), Vector3.ONE)
var _surfaces: MeshSurfaces
var _knocks_left: int = KNOCKS_PER_PIECE
var _scorch: float = 0.0


func _ready() -> void:
	freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
	freeze = true
	collision_layer = FROZEN_LAYERS
	collision_mask = 0


func _exit_tree() -> void:
	# Quem já estava sumindo saiu da conta dos soltos ao começar.
	if is_loose and not is_fading:
		Destruction.forget_loose(self)


## Caixa pronta (colisão + malha) de um material; malhas da mesma medida e material são a mesma.
static func make_box(
	size: Vector3, piece_substance: Destruction.Substance, material: Material, firmness: float = 1.0
) -> BreakablePiece:
	var piece: BreakablePiece = BreakablePiece.new()
	var collision: CollisionShape3D = CollisionShape3D.new()
	var shape: BoxShape3D = BoxShape3D.new()
	var view: MeshInstance3D = MeshInstance3D.new()

	shape.size = size
	collision.shape = shape
	view.mesh = _shared_box_mesh(size, material)
	piece.substance = piece_substance
	piece.toughness = firmness
	piece.mass = size.x * size.y * size.z * 600.0
	piece.set_bounds(AABB(-size / 2.0, size))
	piece.add_child(collision)
	piece.add_child(view)

	return piece


## Peça de um modelo pré-fraturado: a malha vira filha do corpo, no mesmo lugar, e a colisão é o
## casco convexo dela (os pedaços do corte de Voronoi já são convexos).
## known: cópia na CPU das superfícies da malha, se já existe (metade de um corte).
static func make_from_mesh(
	view: MeshInstance3D,
	piece_substance: Destruction.Substance,
	firmness: float = 1.0,
	known: MeshSurfaces = null
) -> BreakablePiece:
	var piece: BreakablePiece = BreakablePiece.new()
	var collision: CollisionShape3D = CollisionShape3D.new()
	var bounds: AABB = view.mesh.get_aabb()

	collision.shape = _shrunk_hull(view.mesh, bounds.get_center())
	piece._surfaces = known
	piece.transform = view.transform
	piece.substance = piece_substance
	piece.toughness = firmness
	piece.mass = _mass_of(bounds)
	piece.set_bounds(bounds)
	view.get_parent().remove_child(view)
	view.transform = Transform3D.IDENTITY
	piece.add_child(collision)
	piece.add_child(view)

	return piece


## Casco convexo da malha com cada canto puxado HULL_SHRINK para o centro: pedaços cortados
## encostam exatamente no vizinho, e sem folga o atrito prende quem se solta (tábua no batente).
static func _shrunk_hull(mesh: Mesh, center: Vector3) -> ConvexPolygonShape3D:
	var hull: ConvexPolygonShape3D = mesh.create_convex_shape(true, false)
	var points: PackedVector3Array = hull.points

	for index in points.size():
		points[index] = points[index].move_toward(center, HULL_SHRINK)

	hull.points = points

	return hull


## Material dos blocos e tábuas: cor, quina mais escura e, na madeira, veio ao longo de grain_axis.
static func make_material(
	base_color: Color, edge_color: Color, grain_axis: Vector3 = Vector3.ZERO
) -> ShaderMaterial:
	var material: ShaderMaterial = ShaderMaterial.new()

	material.shader = BLOCK_SHADER

	for parameter in BLOCK_DEFAULTS:
		material.set_shader_parameter(parameter, BLOCK_DEFAULTS[parameter])

	material.set_shader_parameter(&"base_color", base_color)
	material.set_shader_parameter(&"edge_color", edge_color)

	if not grain_axis.is_zero_approx():
		material.set_shader_parameter(&"grain_axis", grain_axis)
		material.set_shader_parameter(&"grain_strength", 0.55)
		material.set_shader_parameter(&"blotch_strength", 0.06)

	# A versão com fuligem sai agora, na criação: o estouro não monta nada.
	SootyMaterials.of(material)

	return material


## Caixa do pedaço no espaço dele: dela sai o ponto mais perto de um golpe.
func set_bounds(bounds: AABB) -> void:
	_local_bounds = bounds


func local_bounds() -> AABB:
	return _local_bounds


func resistance() -> float:
	return Destruction.RESISTANCE_BY_SUBSTANCE[substance] * toughness


## Ponto do pedaço mais perto de point.
func closest_point_to(point: Vector3) -> Vector3:
	var local_point: Vector3 = global_transform.affine_inverse() * point
	var clamped: Vector3 = local_point.clamp(_local_bounds.position, _local_bounds.end)

	return global_transform * clamped


## Energia do impacto que chega neste pedaço (no ponto dele mais perto do golpe).
func energy_from(impact: Impact) -> float:
	var center: Vector3 = global_transform * _local_bounds.get_center()
	var strike_point: Vector3 = impact.nearest_point_to(center)

	return impact.energy_at(closest_point_to(strike_point))


## Solta o pedaço se a energia que chega passa do que ele aguenta; devolve se soltou. Entulho já
## solto só é empurrado.
func take_impact(impact: Impact) -> bool:
	var energy: float = energy_from(impact)
	var center: Vector3 = global_transform * _local_bounds.get_center()
	var push: Vector3 = impact.push_direction_at(center)

	if energy > 0.0:
		struck.emit(self)

	# A lâmina de um corte atravessa o entulho já solto: empurrar de novo a cada trecho do
	# corte somaria impulsos e o topo cortado voaria em vez de escorregar.
	if is_loose and not impact.is_cut():
		_launch(push, energy * LOOSE_PUSH_SHARE)

	if is_loose:
		return false

	if energy <= resistance():
		return false

	if is_sliceable and impact.is_cut():
		return _slice_hill(impact, energy)

	if is_sliceable:
		return _slice_or_break(impact, energy, push)

	break_free()
	_launch(push, energy - resistance(), impact.is_cut())

	for piece in linked_pieces:
		piece.burst_along(impact, energy - resistance(), push)

	return true


## Sai junto de uma peça pregada nela que quebrou, com a mesma sobra de energia. Num corte vai
## no mesmo rumo dela (push): o topo cortado escorrega inteiro para um lado só, como um bloco;
## num golpe redondo cada uma sai para fora dele a partir de onde está.
func burst_along(impact: Impact, spare_energy: float, push: Vector3) -> void:
	var center: Vector3 = global_transform * _local_bounds.get_center()
	var own_push: Vector3 = push if impact.is_cut() else impact.push_direction_at(center)

	if is_loose:
		return

	break_free()
	_launch(own_push, spare_energy, impact.is_cut())


## Desprende o pedaço sem empurrão: a física decide se cai ou fica equilibrado.
func break_free() -> void:
	if is_loose:
		return

	is_loose = true
	freeze = false
	collision_layer = LOOSE_LAYERS
	collision_mask = LOOSE_MASK
	contact_monitor = true
	max_contacts_reported = 2
	body_entered.connect(_on_body_entered)
	Destruction.register_loose(self)
	broke_free.emit(self)


## Solta os pedaços ainda presos sentados neste que ficaram sem nenhum outro apoio e os devolve.
## Sentado nele é quem encosta e tem o meio mais alto: numa rampa (telhado) a peça de cima da
## água não fica toda acima do topo da de baixo, fica de lado e um pouco acima.
func release_pieces_on_top(world: World3D) -> Array[BreakablePiece]:
	var released: Array[BreakablePiece] = []
	var touching: Array[BreakablePiece]
	var on_top: Array[BreakablePiece]

	# O toco de uma peça fatiada segue preso e segura o que tem em volta.
	if not is_loose:
		return released

	touching = _frozen_pieces_in_box(
		world, _local_bounds.get_center(), _local_bounds.size + Vector3.ONE * SUPPORT_PROBE_HEIGHT
	)
	on_top = touching.filter(
		func(piece: BreakablePiece) -> bool: return piece.center_height() > center_height()
	)

	for piece in on_top:
		if not piece.rests_on_frozen_piece(world):
			piece.break_free()
			released.append(piece)

	return released


## Se ainda tem apoio logo embaixo, um pedaço preso (verga apoiada na outra ponta, telhado na
## outra parede) ou o próprio chão: aí fica; só cai o que perdeu todo o apoio.
func rests_on_frozen_piece(world: World3D) -> bool:
	var center: Vector3 = _local_bounds.get_center()
	var below: Vector3 = Vector3(
		center.x, _local_bounds.position.y - SUPPORT_PROBE_HEIGHT / 2.0, center.z
	)
	var base: Vector3 = Vector3(
		maxf(_local_bounds.size.x - SUPPORT_PROBE_INSET * 2.0, 0.01),
		SUPPORT_PROBE_HEIGHT,
		maxf(_local_bounds.size.z - SUPPORT_PROBE_INSET * 2.0, 0.01)
	)

	return _touches_world(world, below, base)


## Se a caixa de size com o meio em center (no espaço do pedaço) toca algo firme: chão, parede ou
## pedaço preso (os presos ficam na camada do mundo; o entulho solto, não).
func _touches_world(world: World3D, center: Vector3, size: Vector3) -> bool:
	var query: PhysicsShapeQueryParameters3D = _box_query(center, size, Destruction.WORLD_LAYER)

	return not world.direct_space_state.intersect_shape(query, 1).is_empty()


## Consulta de uma caixa de size com o meio em center (no espaço do pedaço), sem ele mesmo.
func _box_query(center: Vector3, size: Vector3, mask: int) -> PhysicsShapeQueryParameters3D:
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	var probe: BoxShape3D = BoxShape3D.new()

	probe.size = size
	query.shape = probe
	query.transform = global_transform * Transform3D(Basis.IDENTITY, center)
	query.collision_mask = mask
	query.exclude = [get_rid()]

	return query


## Altura do meio do pedaço no mundo.
func center_height() -> float:
	return (global_transform * _local_bounds.get_center()).y


## Pedaços presos que tocam uma caixa de size com o meio em center (no espaço do pedaço).
func _frozen_pieces_in_box(world: World3D, center: Vector3, size: Vector3) -> Array[BreakablePiece]:
	var query: PhysicsShapeQueryParameters3D = _box_query(center, size, Destruction.BREAKABLE_LAYER)
	var found: Array[BreakablePiece] = []
	var hits: Array[Dictionary] = world.direct_space_state.intersect_shape(
		query, Destruction.MAX_QUERY_RESULTS
	)

	for hit in hits:
		var piece: BreakablePiece = hit.collider as BreakablePiece

		if piece != null and not piece.is_loose:
			found.append(piece)

	return found


## Fuligem de quem estava perto de uma explosão (0 limpo, 1 preto), dentro do material do pedaço
## ou por cima dele, se ele não tem versão com fuligem (SootyMaterials); só escurece, nunca limpa.
func scorch(amount: float) -> void:
	if amount <= _scorch:
		return

	_scorch = minf(amount, 1.0)

	for child in get_children():
		var view: MeshInstance3D = child as MeshInstance3D

		if view != null:
			SootyMaterials.blacken(view, _scorch)

	scorched.emit(self)


## Acabou de sumir (Destruction.fade_out): sai da cena. A peça que serve de novo faz outra coisa.
func leave() -> void:
	queue_free()


func _launch(direction: Vector3, spare_energy: float, slides: bool = false) -> void:
	var root_energy: float = sqrt(maxf(spare_energy, 0.0))
	var speed: float = minf(
		MIN_LAUNCH_SPEED + root_energy * LAUNCH_SPEED_PER_ROOT_ENERGY,
		MAX_SLIDE_SPEED if slides else MAX_LAUNCH_SPEED
	)
	# Tomba para a frente, para onde vai: porta arrombada cai para dentro, não volta no batente.
	var spin_axis: Vector3 = Vector3.UP.cross(direction)

	if spin_axis.length_squared() < 0.0001:
		spin_axis = Vector3.RIGHT

	sleeping = false
	apply_central_impulse(direction * speed * mass)

	if slides:
		physics_material_override = PhysicsMaterial.new()
		physics_material_override.friction = SLIDE_FRICTION
	else:
		angular_velocity += spin_axis.normalized() * speed * SPIN_PER_SPEED


func _on_body_entered(_body: Node) -> void:
	var speed: float = linear_velocity.length()

	if _knocks_left <= 0 or speed < KNOCK_SPEED:
		return

	_knocks_left -= 1
	set_deferred(&"contact_monitor", _knocks_left > 0)
	Destruction.play_knock(substance, global_position, speed * KNOCK_ENERGY_PER_SPEED, self)


static func _shared_box_mesh(size: Vector3, material: Material) -> BoxMesh:
	var key: String = "%s|%d" % [size, material.get_instance_id()]
	var mesh: BoxMesh = _box_meshes.get(key)

	if mesh != null:
		return mesh

	mesh = BoxMesh.new()
	mesh.size = size
	mesh.material = material
	_box_meshes[key] = mesh

	return mesh


## Peça fatiável: só sai o que o golpe solta acima do plano dele (PlaneSlicer.cut_loose).
func _slice_or_break(impact: Impact, energy: float, push: Vector3) -> bool:
	var blast_plane: Plane = Plane(Vector3.UP, impact.origin.y + BLAST_SLICE_LIFT)
	var plane: Plane = impact.blade_plane() if impact.is_cut() else blast_plane
	var loose: BreakablePiece = PlaneSlicer.cut_loose(self, plane)

	if loose == null:
		return false

	loose.break_free()
	loose._launch(push, energy - resistance(), impact.is_cut())

	return true


## Lâmina numa coluna do morro. Pelo meio dele, o topo é um bloco só: o corte corre até as bordas
## (senão o topo solto bateria nas colunas de pé dos lados da lâmina) e tudo escorrega para o mesmo
## lado. Só num flanco, sai só o flanco, para fora do morro (ou pela ladeira da lâmina inclinada).
## Corte riscado em trechos: cada coluna parte na lâmina do trecho que passa mais perto dela, e o
## topo sai com a forma do risco.
func _slice_hill(impact: Impact, energy: float) -> bool:
	var middle: Vector3 = (get_parent() as Node3D).global_position
	var push: Vector3 = impact.push_direction_at(middle)

	if not impact.covers(middle):
		return _slice_or_break(impact, energy, push if impact.is_sloped() else -push)

	for piece in linked_pieces:
		var blade: Impact = impact.part_nearest(
			piece.global_transform * piece.local_bounds().get_center()
		)

		if piece != self and not piece.is_loose and blade.passes(piece.global_position):
			piece._slice_or_break(blade, energy, push)

	return _slice_or_break(
		impact.part_nearest(global_transform * _local_bounds.get_center()), energy, push
	)


## Cópia na CPU das superfícies da malha desta peça (lida da placa só na primeira vez).
func surfaces() -> MeshSurfaces:
	if _surfaces == null:
		_surfaces = MeshSurfaces.read((get_child(1) as MeshInstance3D).mesh)

	return _surfaces


## Malha, casco e massa novos (a parte que ficou depois de um corte).
func take_shape(shape_surfaces: MeshSurfaces) -> void:
	var mesh: ArrayMesh = shape_surfaces.to_mesh()
	var bounds: AABB = mesh.get_aabb()

	_surfaces = shape_surfaces
	(get_child(1) as MeshInstance3D).mesh = mesh
	(get_child(0) as CollisionShape3D).shape = _shrunk_hull(mesh, bounds.get_center())
	mass = _mass_of(bounds)
	set_bounds(bounds)


static func _mass_of(bounds: AABB) -> float:
	return maxf(bounds.size.x * bounds.size.y * bounds.size.z * DENSITY, 1.0)
