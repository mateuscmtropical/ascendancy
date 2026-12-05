class_name WaterCraterRefill
extends Node3D
## Cratera que enche de volta. Quando o chão de uma cratera (WildsCraterWater.circles) encosta num
## rio ou lago, um disco de água entra no fundo dela e sobe até o nível da água em REFILL_SECONDS
## (a espuma da borda vem do shader: a água é rasa onde toca a parede). Quando o chão sara e a
## cratera some da lista, o disco some junto. Um disco por cratera (no máximo
## WildsCraterWater.MAX_CRATERS); olha a lista a cada POLL_SECONDS, sem ninguém avisar.

const WATER_MATERIAL: ShaderMaterial = preload("res://art/materials/wilds_water.tres")
const POLL_SECONDS: float = 0.25
const REFILL_SECONDS: float = 20.0
const DISC_SIDES: int = 28
## Pontos em volta do centro (e o próprio centro) onde se procura o nível da água da cratera.
const PROBES: int = 8
## O disco nasce um pouco abaixo do fundo, para o primeiro palmo de água já aparecer.
const START_BELOW_FLOOR: float = 0.4

static var _disc_mesh: ArrayMesh

## Quanto o disco leva para subir até o nível da água (s).
var refill_seconds: float = REFILL_SECONDS
var water: WaterWorld
## Altura do chão (Callable de Vector3 a float) com as crateras.
var ground: Callable

var _discs: Dictionary[Vector3, MeshInstance3D] = {}
var _seconds_until_poll: float = 0.0


func _process(delta: float) -> void:
	_seconds_until_poll -= delta

	if _seconds_until_poll > 0.0 or water == null:
		return

	_seconds_until_poll = POLL_SECONDS
	sync_with(WildsCraterWater.circles())


## Põe um disco em cada cratera da lista que tem água por perto e tira o das que sumiram.
func sync_with(circles: PackedVector3Array) -> void:
	var present: Dictionary[Vector3, bool] = {}

	for circle in circles:
		present[circle] = true

		if not _discs.has(circle):
			_fill(circle)

	for known in _discs.keys():
		if not present.has(known):
			_discs[known].queue_free()
			_discs.erase(known)


func disc_count() -> int:
	return _discs.size()


func disc_of(circle: Vector3) -> MeshInstance3D:
	return _discs.get(circle)


## Nível da água que a cratera alcança (o maior no centro e nos pontos em volta), ou NO_WATER.
func level_for(circle: Vector3) -> float:
	var level: float = water.rivers.water_level(Vector2(circle.x, circle.y))

	for probe in PROBES:
		var around: Vector2 = Vector2(circle.x, circle.y)
		around += Vector2.from_angle(TAU * probe / PROBES) * circle.z

		level = maxf(level, water.rivers.water_level(around))

	return level


func _fill(circle: Vector3) -> void:
	var level: float = level_for(circle)
	var disc: MeshInstance3D
	var floor_height: float
	var rise: Tween

	if level == WildsRivers.NO_WATER:
		return

	floor_height = ground.call(Vector3(circle.x, level, circle.y)) if ground.is_valid() else level
	disc = MeshInstance3D.new()
	disc.mesh = _shared_disc()
	disc.material_override = WATER_MATERIAL
	disc.scale = Vector3(circle.z, 1.0, circle.z)
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	disc.position = Vector3(circle.x, minf(floor_height, level) - START_BELOW_FLOOR, circle.y)
	add_child(disc)
	_discs[circle] = disc
	rise = disc.create_tween()
	(
		rise
		. tween_property(disc, "position:y", level, refill_seconds)
		. set_trans(Tween.TRANS_SINE)
		. set_ease(Tween.EASE_OUT)
	)


## Disco de raio 1 com a cor de vértice de "água de cratera" (alfa 0: o shader não a corta).
static func _shared_disc() -> ArrayMesh:
	var vertices: PackedVector3Array = PackedVector3Array([Vector3.ZERO])
	var colors: PackedColorArray = PackedColorArray([Color(0.5, 0.5, 0.0, 0.0)])
	var indices: PackedInt32Array = PackedInt32Array()
	var normals: PackedVector3Array = PackedVector3Array([Vector3.UP])
	var arrays: Array = []

	if _disc_mesh != null:
		return _disc_mesh

	for side in DISC_SIDES:
		var rim: Vector2 = Vector2.from_angle(TAU * side / DISC_SIDES)

		vertices.append(Vector3(rim.x, 0.0, rim.y))
		colors.append(Color(0.5, 0.5, 0.0, 0.0))
		normals.append(Vector3.UP)
		indices.append_array([0, 1 + side, 1 + (side + 1) % DISC_SIDES])

	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	_disc_mesh = ArrayMesh.new()
	_disc_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)

	return _disc_mesh
