class_name WaterRibbon
extends RefCounted
## Uma fita de água que segue um caminho: deitada no canal, em cortina onde ele acaba, espalhada no
## pé da queda. Só monta a malha; a cor e o movimento são de art/shaders/channel_water.gdshader, que
## lê os metros desde a comporta em UV.y e a inclinação em UV2. Números do Claude.

const HALF: float = 1.12
## A água sai do canal a esta velocidade (m/s): é o que põe a cortina para fora da pedra.
const LEAVES: float = 2.3
const GRAVITY: float = 9.8
const FALL_PARTS: int = 9
## Uma segunda folha de água atrás da primeira, mais estreita: sem ela a queda é papel de lado.
const INNER: Vector2 = Vector2(0.62, 0.7)
const POOL_PARTS: int = 14
const POOL_RINGS: int = 3
const POOL_LIFT: float = 0.07
const WAVE: float = 0.16

## Meia largura da fita, e com que velocidade ela sai da beira de uma queda.
var half: float = HALF
var leaves: float = LEAVES

var _points: PackedVector3Array = PackedVector3Array()
var _normals: PackedVector3Array = PackedVector3Array()
var _tangents: PackedFloat32Array = PackedFloat32Array()
var _uvs: PackedVector2Array = PackedVector2Array()
var _slopes: PackedVector2Array = PackedVector2Array()
var _triangles: PackedInt32Array = PackedInt32Array()
## O último par de pontos ainda pode ser ligado ao próximo.
var _is_open: bool = false


func is_empty() -> bool:
	return _triangles.is_empty()


## O próximo corte continua o último?
func is_open() -> bool:
	return _is_open


## Mais um corte da fita: o meio dela, a beira direita (unitária), para onde corre.
func lay(
	at: Vector3, side: Vector3, way: Vector3, metres: float, slope: Vector2 = Vector2.ZERO
) -> void:
	_cut_across(at, side, side.cross(way).normalized(), half, metres, slope)


## A próxima fita começa solta desta.
func end() -> void:
	_is_open = false


## Da beira lip até o chão em foot_y: devolve onde cai. way é deitado e unitário.
func fall(lip: Vector3, way: Vector3, foot_y: float, metres: float) -> Vector3:
	var side: Vector3 = way.cross(Vector3.UP)
	var seconds: float = sqrt(2.0 * maxf(lip.y - foot_y, 0.05) / GRAVITY)

	for sheet: Vector2 in [Vector2.ONE, INNER]:
		var before: Vector3 = lip

		end()

		for part in FALL_PARTS + 1:
			var share: float = float(part) / FALL_PARTS
			var time: float = seconds * share
			var here: Vector3 = (
				lip + way * leaves * sheet.x * time + Vector3.DOWN * GRAVITY * 0.5 * time * time
			)
			var along: Vector3 = way if part == 0 else (here - before).normalized()

			_cut_across(
				here,
				side,
				side.cross(along).normalized(),
				half * sheet.y * (1.0 + 0.25 * share),
				metres + lip.y - here.y,
				Vector2(smoothstep(0.0, 0.25, share), share)
			)
			before = here

	end()

	return Vector3(lip.x, foot_y, lip.z) + way * leaves * seconds


## A água espalhada em volta de middle, deitada no chão. ground: (x, z) -> altura; wave: quanto a
## beira é torta (poça); 0 = redonda (tanque).
func spread(
	middle: Vector3, radius: float, metres: float, ground: Callable, wave: float = WAVE
) -> void:
	var first: int = _points.size()

	end()

	for ring in POOL_RINGS + 1:
		var away: float = radius * ring / POOL_RINGS

		for part in POOL_PARTS + 1:
			var angle: float = TAU * part / POOL_PARTS
			var reach: float = away * (1.0 + wave * sin(angle * 3.0 + middle.x) * ring / POOL_RINGS)
			var spot: Vector3 = middle + Vector3(cos(angle), 0.0, sin(angle)) * reach

			spot.y = float(ground.call(spot.x, spot.z)) + POOL_LIFT
			_push(
				spot,
				Vector3.UP,
				Vector3.RIGHT,
				Vector2(float(part) / POOL_PARTS * 2.0, metres + away),
				Vector2(0.55 * (1.0 - float(ring) / POOL_RINGS), 0.4)
			)

			if ring > 0 and part > 0:
				var here: int = first + ring * (POOL_PARTS + 1) + part

				_quad(here - POOL_PARTS - 2, here - POOL_PARTS - 1, here - 1, here)


func mesh() -> ArrayMesh:
	var arrays: Array = []
	var made: ArrayMesh = ArrayMesh.new()

	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _points
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_TANGENT] = _tangents
	arrays[Mesh.ARRAY_TEX_UV] = _uvs
	arrays[Mesh.ARRAY_TEX_UV2] = _slopes
	arrays[Mesh.ARRAY_INDEX] = _triangles
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)

	return made


func _cut_across(
	at: Vector3, side: Vector3, normal: Vector3, reach: float, metres: float, slope: Vector2
) -> void:
	var here: int = _points.size()

	_push(at - side * reach, normal, side, Vector2(0.0, metres), slope)
	_push(at + side * reach, normal, side, Vector2(1.0, metres), slope)

	if _is_open:
		_quad(here - 2, here - 1, here, here + 1)

	_is_open = true


func _push(at: Vector3, normal: Vector3, side: Vector3, uv: Vector2, slope: Vector2) -> void:
	_points.append(at)
	_normals.append(normal)
	_tangents.append_array(PackedFloat32Array([side.x, side.y, side.z, 1.0]))
	_uvs.append(uv)
	_slopes.append(slope)


func _quad(a: int, b: int, c: int, d: int) -> void:
	_triangles.append_array(PackedInt32Array([a, c, b, b, c, d]))
