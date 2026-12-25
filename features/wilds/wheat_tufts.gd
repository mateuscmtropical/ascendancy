class_name WheatTufts
extends RefCounted
## O trigo de Westfold como mais um tipo de tufo da relva (WildsGrass): mesmo ladrilho, mesmo
## shader, então deita no vento, abre para quem passa, é cortado pela lâmina e queima com o fogo
## sem código próprio. Aqui só a malha (talo, folha, espiga e barba) e onde ele nasce no ladrilho
## (WestfoldSite). Referência de altura e onda: o trigal de White Orchard (The Witcher 3); números
## do Claude.

## No lugar do código de flor (INSTANCE_CUSTOM.w): é trigo.
const CODE: float = -1.0
## Altura da espiga (m), antes do sorteio de um palmo do shader.
const TALL: float = 1.22
## Perto, só esta parte dos lugares de tufo vira pé de trigo: cada um tem mais folha que o capim.
const NEAR_SHARE: float = 0.74
const STALKS: int = 5
const SPREAD: float = 0.15
const LEAN: float = 0.1
const STALK_HALF: float = 0.0045
const EAR_FROM: float = 0.86
const EAR_HALF: float = 0.017
const AWN_TOP: float = 1.12
const SEED: int = 4177
## Vértices de um pé: talo (0 a 5), folha (6 a 8), espiga em cruz (9 a 16) e barba (17 a 19).
const FULL: Array[int] = [
	0,
	1,
	2,
	1,
	3,
	2,
	2,
	3,
	4,
	3,
	5,
	4,
	6,
	7,
	8,
	9,
	10,
	11,
	10,
	12,
	11,
	13,
	14,
	15,
	14,
	16,
	15,
	17,
	18,
	19
]
const SIMPLE: Array[int] = [0, 1, 4, 9, 10, 11, 10, 12, 11]
const PER_STALK: int = 20
## Quanto a malha simples pode sair do lugar para o motor trocar (m): a uns 14 m em 1080p.
const SIMPLE_ERROR: float = 0.015


## Metros para dentro do talhão (x) e a cultura (y) em cada vértice do chão do ladrilho; vazio
## onde não há lavoura.
static func samples_in(
	corner: Vector2, clearing: WildsClearing, floor_index: int
) -> PackedVector2Array:
	var found: PackedVector2Array = PackedVector2Array()
	var side: int = WildsGrass.SAMPLES_PER_TILE
	var area: Rect2 = Rect2(corner, Vector2.ONE * WildsGrass.TILE_SIZE)

	var is_westfold: bool = WestfoldSite.BOUNDS.intersects(area)

	if not WestfoldSite.is_on(floor_index, clearing):
		return found

	if not is_westfold and not FarmBelts.is_near(area):
		return found

	for index in side * side:
		@warning_ignore("integer_division")
		var spot: Vector2 = corner + Vector2(index % side, index / side) * WildsChunk.CELL

		found.append(
			(
				WestfoldSite.plot_at(spot.x, spot.y)
				if is_westfold
				else FarmBelts.plot_at(spot.x, spot.y)
			)
		)

	return found


## O pé de trigo no lugar do tufo: altura (0 = ali é relva ou restolho) e o quanto amadureceu; no
## restolho e no campo florido (FarmBelts), altura 0 e a cultura, negativa.
## grid: a posição no ladrilho, em células do chão; road_share: quanto da altura a beira da estrada
## deixa.
static func at(samples: PackedVector2Array, grid: Vector2, road_share: float) -> Vector2:
	var cells: int = WildsGrass.CELLS_PER_TILE
	var side: int = WildsGrass.SAMPLES_PER_TILE
	var cell: Vector2i = Vector2i(grid.floor()).clampi(0, cells - 1)
	var share: Vector2 = (grid - Vector2(cell)).clampf(0.0, 1.0)
	var nearest: Vector2i = Vector2i(grid.round()).clampi(0, cells)
	var first: int
	var inside: float
	var crop: int

	if samples.is_empty() or road_share < 0.97:
		return Vector2.ZERO

	first = cell.y * side + cell.x
	inside = lerpf(
		lerpf(samples[first].x, samples[first + 1].x, share.x),
		lerpf(samples[first + side].x, samples[first + side + 1].x, share.x),
		share.y
	)
	crop = int(samples[nearest.y * side + nearest.x].y)

	if inside <= 0.0:
		return Vector2.ZERO

	if crop >= WestfoldSite.Crop.STUBBLE:
		return Vector2(0.0, -crop)

	return Vector2(
		TALL * smoothstep(-0.6, 0.7, inside), WestfoldSite.RIPENESS[crop as WestfoldSite.Crop]
	)


## O código de flor do tufo: o do trigo, o do campo florido (a flor do mato fica) ou o que tinha.
static func flower_of(wheat: Vector2, draw: float, wild: float) -> float:
	if wheat.x > 0.0:
		return CODE

	if wheat.y >= 0.0:
		return wild

	if int(-wheat.y) in FarmBelts.STRAW:
		return 0.0

	return maxf(wild, FarmBelts.bloom_of(int(-wheat.y) as FarmBelts.Crop, draw))


## Quanto da altura dela a relva guarda ali: baixa onde se cortou e onde queimou.
static func cut_share(wheat: Vector2) -> float:
	return FarmBelts.STRAW_HEIGHT if int(-wheat.y) in FarmBelts.STRAW else 1.0


## STALKS pés num tufo só, com a malha de longe (um triângulo de talo e a espiga) junto.
static func mesh() -> ArrayMesh:
	var made: ArrayMesh = ArrayMesh.new()
	var arrays: Array = []
	var points: PackedVector3Array = PackedVector3Array()
	var colors: PackedColorArray = PackedColorArray()
	var uvs: PackedVector2Array = PackedVector2Array()
	var normals: PackedVector3Array = PackedVector3Array()
	var random: RandomNumberGenerator = RandomNumberGenerator.new()

	random.seed = SEED

	for stalk in STALKS:
		_add_stalk(points, uvs, random)

	for index in points.size():
		var part: int = index % PER_STALK
		@warning_ignore("integer_division")
		var stalk: int = index / PER_STALK

		# g = 1 na espiga e na barba; a = que pé do tufo.
		colors.append(Color(0.0, float(part >= 9), 0.0, stalk / float(STALKS - 1)))
		normals.append(Vector3.UP)

	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = _indices(FULL)
	made.add_surface_from_arrays(
		Mesh.PRIMITIVE_TRIANGLES, arrays, [], {SIMPLE_ERROR: _indices(SIMPLE)}
	)

	return made


static func _indices(of_stalk: Array[int]) -> PackedInt32Array:
	var found: PackedInt32Array = PackedInt32Array()

	for index in STALKS * of_stalk.size():
		@warning_ignore("integer_division")
		found.append(index / of_stalk.size() * PER_STALK + of_stalk[index % of_stalk.size()])

	return found


static func _add_stalk(
	points: PackedVector3Array, uvs: PackedVector2Array, random: RandomNumberGenerator
) -> void:
	var around: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, random.randf() * TAU)
	var foot: Vector3 = around * SPREAD * sqrt(random.randf())
	var tall: float = random.randf_range(0.84, 1.0)
	var lean: Vector3 = around.rotated(Vector3.UP, random.randf_range(-1.0, 1.0)) * LEAN
	var side: Vector3 = lean.normalized().cross(Vector3.UP)
	var on_stalk: Callable = func(level: float) -> Vector3:
		return foot + Vector3.UP * tall * level + lean * level * level
	var leaf_from: Vector3 = on_stalk.call(random.randf_range(0.35, 0.55))
	var leaf_way: Vector3 = side.rotated(Vector3.UP, random.randf_range(-0.8, 0.8))

	for level: float in [0.0, 0.5, EAR_FROM]:
		_add(points, uvs, on_stalk.call(level) - side * STALK_HALF, Vector2(0.0, level))
		_add(points, uvs, on_stalk.call(level) + side * STALK_HALF, Vector2(1.0, level))

	_add(points, uvs, leaf_from - Vector3.UP * 0.014, Vector2(0.2, 0.42))
	_add(points, uvs, leaf_from + Vector3.UP * 0.014, Vector2(0.8, 0.46))
	_add(points, uvs, leaf_from + leaf_way * 0.17 + Vector3.UP * 0.05, Vector2(0.5, 0.6))

	for across: Vector3 in [side, lean.normalized()]:
		var middle: Vector3 = on_stalk.call(lerpf(EAR_FROM, 1.0, 0.42))

		_add(points, uvs, on_stalk.call(EAR_FROM - 0.01), Vector2(0.5, EAR_FROM))
		_add(points, uvs, middle + across * EAR_HALF, Vector2(1.0, 0.93))
		_add(points, uvs, middle - across * EAR_HALF, Vector2(0.0, 0.93))
		_add(points, uvs, on_stalk.call(1.01), Vector2(0.5, 1.0))

	_add(points, uvs, on_stalk.call(0.94) - side * 0.01, Vector2(0.0, 0.94))
	_add(points, uvs, on_stalk.call(0.94) + side * 0.01, Vector2(1.0, 0.94))
	_add(points, uvs, on_stalk.call(AWN_TOP) + lean * 0.3, Vector2(0.5, 1.0))


static func _add(
	points: PackedVector3Array, uvs: PackedVector2Array, point: Vector3, uv: Vector2
) -> void:
	points.append(point)
	uvs.append(uv)
