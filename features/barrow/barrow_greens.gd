class_name BarrowGreens
extends Node3D
## O mato que cresceu no casco da Old Barrow: as plantas do próprio andar, com raiz onde o musgo
## pega, para ela deitada parecer mais uma colina. Um desenho por espécie e peça do modelo, filho do
## tronco. Os lugares saem do modelo do casco (greens.json, tools_src/build_old_barrow.py).

const SPOTS_PATH: String = "res://art/old_barrow/greens.json"
## Quanto a planta acompanha a inclinação do casco: a rasteira inteira, a árvore quase nada.
const LEAN_BY_REACH: Dictionary[WildsChunkContent.Reach, float] = {
	WildsChunkContent.Reach.GROUND: 0.8,
	WildsChunkContent.Reach.SHRUB: 0.45,
	WildsChunkContent.Reach.TREE: 0.12,
}
## Até onde se vê: o arbusto e a árvore fazem o perfil da colina, a relva só de perto.
const SIGHT_BY_REACH: Dictionary[WildsChunkContent.Reach, float] = {
	WildsChunkContent.Reach.GROUND: 110.0,
	WildsChunkContent.Reach.SHRUB: 420.0,
	WildsChunkContent.Reach.TREE: 900.0,
}
const FADE_METERS: float = 15.0
const SINK: float = 0.06


func _init() -> void:
	var spots_by_kind: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SPOTS_PATH))

	name = "Greens"

	for kind_name: String in spots_by_kind:
		_plant(WildsFlora.Kind[kind_name], spots_by_kind[kind_name])


## spots: [x, y, z, normal x, y, z, giro, tamanho] de cada planta, no tronco.
func _plant(kind: WildsFlora.Kind, spots: Array) -> void:
	var reach: WildsChunkContent.Reach = WildsChunkContent.reach_of(kind)
	var places: Array = spots.map(_place_of.bind(LEAN_BY_REACH[reach]))

	for mesh: Mesh in WildsChunkContent.meshes_of(kind):
		var group: MultiMeshInstance3D = MultiMeshInstance3D.new()

		group.multimesh = _filled(mesh, places)
		group.visibility_range_end = SIGHT_BY_REACH[reach]
		group.visibility_range_end_margin = FADE_METERS
		group.cast_shadow = (
			GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if reach == WildsChunkContent.Reach.GROUND
			else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		)
		add_child(group)


static func _filled(mesh: Mesh, places: Array) -> MultiMesh:
	var filled: MultiMesh = MultiMesh.new()

	filled.transform_format = MultiMesh.TRANSFORM_3D
	filled.use_custom_data = true
	filled.mesh = WildsFoliage.pin_mesh_seed(mesh, Vector2.ZERO, BarrowFair.TREE_CAMERA_FADE)
	filled.instance_count = places.size()

	for index in places.size():
		var place: Transform3D = places[index]

		filled.set_instance_transform(index, place)
		filled.set_instance_custom_data(index, Color(place.origin.x, place.origin.z, 0.0, 0.0))

	return filled


static func _place_of(spot: Array, lean: float) -> Transform3D:
	var up: Vector3 = Vector3.UP.lerp(Vector3(spot[3], spot[4], spot[5]), lean).normalized()
	var basis: Basis = Basis(Quaternion(Vector3.UP, up)) * Basis(Vector3.UP, spot[6])

	return Transform3D(
		basis.scaled(Vector3.ONE * float(spot[7])), Vector3(spot[0], spot[1] - SINK, spot[2])
	)
