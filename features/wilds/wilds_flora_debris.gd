class_name WildsFloraDebris
extends Node3D
## O que voa das plantas quebradas do mundo gerado (WildsBreakables): a árvore inteira ou só o
## tronco em chamas, o topo da moita, cacos de pedra e as frutas. As peças soltas são filhas deste
## nó. Enquanto uma magia carrega, peças em branco (WildsFloraBreaker.blank_piece, sem malha nem
## forma: nada as vê nem acerta) já entram na cena aos poucos; no golpe, soltar uma peça é só
## vestir uma delas, sem o corpo nascer no quadro do estouro. A peça que some volta em branco para
## o estoque (WildsLoosePiece) em vez de ser apagada: as mesmas servem a todos os golpes. Os cascos
## de colisão do que o golpe previsto vai jogar também ficam montados na carga (hulls).

const FRUIT_COUNT: int = 5
const FRUIT_HEIGHT: Vector2 = Vector2(1.8, 3.2)
const FRUIT_SPREAD: float = 1.6
## Fuligem do que o fogo lança (inteira, a copa vira uma mancha preta).
const THROWN_SCORCH: float = 0.5
## O topo cortado da moita: o modelo achatado assim, posto no alto dela.
const SHRUB_TOP_SCALE: Vector3 = Vector3(1.0, 0.55, 1.0)
## Giro (rad/s) com que o que quebrou tomba.
const TOPPLE_SPIN: float = 1.6
## Árvores queimadas que seguem em chamas ao mesmo tempo e por quanto tempo (s, mínimo e máximo).
const MAX_TREE_FIRES: int = 24
const TREE_FIRE_SECONDS: Vector2 = Vector2(10.0, 22.0)
## Peças em branco esperando na cena, no máximo (a explosão cheia solta ~900 peças, embora só
## Destruction.MAX_LOOSE_PIECES fiquem no chão ao mesmo tempo), e quantas entram por quadro.
const MAX_BLANKS: int = 1024
const BLANKS_PER_FRAME: int = 16

## Os cascos montados na carga para o que o golpe previsto joga (de quem guarda este nó); sem
## ela, cada planta faz o seu na hora.
var hulls: WildsHullForge

var _random: RandomNumberGenerator = RandomNumberGenerator.new()
var _tree_fires: int = 0
var _blanks: Array[WildsLoosePiece] = []
var _blanks_wanted: int = 0


func _ready() -> void:
	set_process(false)


func _process(_delta: float) -> void:
	for blank in mini(BLANKS_PER_FRAME, _blanks_wanted - _blanks.size()):
		_blanks.append(_new_blank())

	set_process(_blanks.size() < _blanks_wanted)


## Deixa até count peças em branco esperando na cena, BLANKS_PER_FRAME por quadro.
func prepare_blanks(count: int) -> void:
	_blanks_wanted = mini(count, MAX_BLANKS)
	set_process(_blanks.size() < _blanks_wanted)


func blank_count() -> int:
	return _blanks.size()


## Some com tudo o que voou, também o que já ia sumindo (Destruction só lembra dos soltos recentes).
func clear() -> void:
	for piece in get_children():
		piece.queue_free()

	_blanks.clear()
	_blanks_wanted = 0
	set_process(false)


## A árvore quebrada voa e tomba, a pedra em cacos todos do mesmo tamanho (um casco só serve a
## todos); no fogo da magia a copa queima na hora e só o tronco preto e em chamas voa (copa verde
## inteira no fundo da cratera parecia árvore que sobreviveu).
func throw_plant(plant: WildsThrownPlant, hit: WildsFloraHit) -> void:
	var hull: ConvexPolygonShape3D = (
		hulls.hull_for(plant.hull_points)
		if hulls != null
		else WildsFloraBreaker.hull_with(plant.hull_points)
	)
	var first: BreakablePiece = null

	for index in plant.spots.size():
		var piece: BreakablePiece = _fling(
			plant.mesh, plant.spots[index], plant.kind, hull, plant.velocities[index]
		)

		first = piece if first == null else first
		# A árvore em chamas já sai toda preta: uma fuligem só, não a meia e depois a cheia.
		piece.scorch(1.0 if plant.is_burning_tree else _thrown_scorch(plant.spots[index], hit))

	if plant.is_burning_tree:
		keep_burning(first, plant.placed, plant.kind, hit)

	drop_fruit(plant.placed, plant.kind, hit)


## No corte o topo da moita voa (o resto fica amassado): o modelo achatado, na altura do corte.
func cut_top_off(placed: Transform3D, kind: WildsFlora.Kind, hit: WildsFloraHit) -> void:
	var height: float = height_of(kind, placed)
	var top: Transform3D = Transform3D(
		placed.basis * Basis.from_scale(SHRUB_TOP_SCALE),
		placed.origin + Vector3.UP * height * (1.0 - SHRUB_TOP_SCALE.y)
	)

	if not hit.impact.is_cut():
		return

	throw(WildsFloraBreaker.whole(kind), top, kind, hit)
	drop_fruit(placed, kind, hit)


## O que o corte soltou da árvore escorrega da metade que ficou em pé.
func slide_off(
	cut: WildsTreeCut, placed: Transform3D, kind: WildsFlora.Kind, hit: WildsFloraHit
) -> void:
	var whole_hull: ConvexPolygonShape3D = WildsFloraBreaker.hull_of(kind, cut.loose, placed)

	throw(cut.loose, placed, kind, hit, cut.trim(whole_hull, placed.basis.get_scale()))


## Peça solta da planta (malha do modelo em placed, do mundo) jogada pelo golpe; fogo deixa preta.
func throw(
	mesh: Mesh,
	placed: Transform3D,
	kind: WildsFlora.Kind,
	hit: WildsFloraHit,
	hull: ConvexPolygonShape3D = WildsFloraBreaker.hull_of(kind, mesh, placed),
	velocity: Vector3 = velocity_of(mesh, placed, kind, hit)
) -> BreakablePiece:
	var piece: BreakablePiece = _fling(mesh, placed, kind, hull, velocity)

	piece.scorch(_thrown_scorch(placed, hit))

	return piece


## Com que velocidade o golpe joga a peça de malha mesh em placed (do mundo, com a escala).
static func velocity_of(
	mesh: Mesh, placed: Transform3D, kind: WildsFlora.Kind, hit: WildsFloraHit
) -> Vector3:
	var body: Transform3D = Transform3D(placed.basis.orthonormalized(), placed.origin)
	var center: Vector3 = body * WildsFloraBreaker.scaled_bounds(mesh, placed).get_center()

	return hit.fling_velocity(center, hit.energy_on(placed, height_of(kind, placed)))


## Árvore no fogo da magia (de pé, queimada, ou voando e caída) segue em chamas por um tempo,
## presa a parent (quem a guarda de pé ou a peça solta); no máximo MAX_TREE_FIRES de uma vez.
func keep_burning(
	parent: Node3D, placed: Transform3D, kind: WildsFlora.Kind, hit: WildsFloraHit
) -> void:
	var seconds: float = 0.0
	var fire: WildsTreeFire = null

	if not hit.burns(placed.origin) or _tree_fires >= MAX_TREE_FIRES:
		return

	_random.seed = hash(placed.origin)
	seconds = _random.randf_range(TREE_FIRE_SECONDS.x, TREE_FIRE_SECONDS.y)
	fire = WildsTreeFire.light(parent, placed.origin, height_of(kind, placed), seconds)
	_tree_fires += 1
	fire.tree_exited.connect(func() -> void: _tree_fires -= 1)


## As árvores em chamas presas a parent que o golpe evaporou apagam com ele.
func put_out(hit: WildsFloraHit, parent: Node3D) -> void:
	for node in parent.get_children():
		if node is WildsTreeFire and hit.vaporizes(node.global_position):
			node.queue_free()


## A fruta da árvore ou moita que quebrou cai solta em volta da copa; no fogo queima com ela.
func drop_fruit(placed: Transform3D, kind: WildsFlora.Kind, hit: WildsFloraHit) -> void:
	var fruit_mesh: Mesh = WildsFloraBreaker.fruit(kind)
	var height: Vector2 = FRUIT_HEIGHT * placed.basis.get_scale().y

	if fruit_mesh == null or hit.burns(placed.origin):
		return

	_random.seed = hash(placed.origin)

	for fruit in FRUIT_COUNT:
		var offset: Vector3 = Vector3(
			_random.randf_range(-FRUIT_SPREAD, FRUIT_SPREAD),
			_random.randf_range(height.x, height.y),
			_random.randf_range(-FRUIT_SPREAD, FRUIT_SPREAD)
		)
		var spot: Transform3D = Transform3D(Basis.IDENTITY, placed.origin + offset)

		_make_piece(fruit_mesh, spot, Destruction.Substance.WOOD).break_free()


## Fuligem da peça que o golpe joga de placed: só o fogo da magia a deixa preta.
static func _thrown_scorch(placed: Transform3D, hit: WildsFloraHit) -> float:
	return THROWN_SCORCH if hit.burns(placed.origin) else 0.0


## Solta a peça de malha mesh em placed com a velocidade velocity, tombando para onde voa.
func _fling(
	mesh: Mesh,
	placed: Transform3D,
	kind: WildsFlora.Kind,
	hull: ConvexPolygonShape3D,
	velocity: Vector3
) -> BreakablePiece:
	var substance: Destruction.Substance = WildsFloraBreaker.SUBSTANCE_BY_SORT[
		WildsFloraBreaker.sort_of(kind)
	]
	var piece: BreakablePiece = _make_piece(mesh, placed, substance, hull)

	piece.break_free()
	piece.linear_velocity = velocity
	# Tomba para onde voa: o topo vai na frente.
	piece.angular_velocity = (
		Vector3.UP.cross(Vector3(velocity.x, 0.0, velocity.z).normalized()) * (TOPPLE_SPIN)
	)

	return piece


## Altura da planta em placed (o modelo inteiro, com a escala dela).
static func height_of(kind: WildsFlora.Kind, placed: Transform3D) -> float:
	return WildsFloraBreaker.whole(kind).get_aabb().end.y * placed.basis.get_scale().y


## Pedaço quebrável com a malha (do modelo) posta em placed (com a escala da planta): veste uma
## peça em branco do estoque (ou uma nova, se ele acabou); o corpo só gira e anda.
func _make_piece(
	mesh: Mesh,
	placed: Transform3D,
	substance: Destruction.Substance,
	hull: ConvexPolygonShape3D = null
) -> BreakablePiece:
	var piece: WildsLoosePiece = _blanks.pop_back() if not _blanks.is_empty() else _new_blank()

	WildsFloraBreaker.dress(piece, mesh, placed, substance, hull)
	piece.global_transform = Transform3D(placed.basis.orthonormalized(), placed.origin)

	return piece


## Peça em branco na cena; quando some depois de voar, volta para o estoque.
func _new_blank() -> WildsLoosePiece:
	var blank: WildsLoosePiece = WildsFloraBreaker.blank_piece()

	blank.spent.connect(_blanks.append)
	add_child(blank)

	return blank
