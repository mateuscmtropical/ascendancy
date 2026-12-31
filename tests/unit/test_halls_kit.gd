extends GutTest
## As pedras dos salões e da entrada do castelo fechado: nenhuma do avesso. Dois vãos que se
## cruzavam na mesma parede (a rosácea e o arco da porta alta, sobre o patamar dos arqueiros)
## deixavam ali uma lente de pedra virada para trás.

const KITS: Array[String] = [HallsPlan.KIT, KeepWorks.KIT, SealedKeep.GATEHOUSE]
## Os cantos de uma pedra redonda olham um pouco de lado; daqui para trás ela está do avesso.
const BACKWARDS: float = -0.2
const SPECK: float = 0.00001


func test_no_stone_is_inside_out() -> void:
	var stones: Array = []

	for path in KITS:
		var kit: Node = (load(path) as PackedScene).instantiate()

		autofree(kit)
		stones.append_array(kit.find_children("*", "MeshInstance3D", true, false))

	assert_gt(stones.size(), 40)
	assert_eq(stones.filter(_is_inside_out).map(func(stone: Node) -> String: return stone.name), [])


static func _is_inside_out(stone: MeshInstance3D) -> bool:
	return range(stone.mesh.get_surface_count()).any(_turns_back.bind(stone.mesh))


static func _turns_back(surface: int, mesh: Mesh) -> bool:
	var arrays: Array = mesh.surface_get_arrays(surface)
	var spots: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var ways: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var corners: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]

	for first in range(0, corners.size(), 3):
		var one: int = corners[first]
		var two: int = corners[first + 1]
		var three: int = corners[first + 2]
		# No Godot a frente é o lado de onde os cantos correm no sentido do relógio.
		var face: Vector3 = (spots[three] - spots[one]).cross(spots[two] - spots[one])
		var way: Vector3 = (ways[one] + ways[two] + ways[three]) / 3.0

		if face.length() > SPECK and face.normalized().dot(way) < BACKWARDS:
			return true

	return false
