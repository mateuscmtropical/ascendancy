class_name DungeonKit
extends RefCounted
## As peças modulares de uma masmorra (art/dungeons/*.glb), lidas uma vez: a malha de cada uma, já
## com os materiais do jogo (DungeonSurfaces), e as formas de colisão dela. Um lugar pode juntar
## vários arquivos (of_all): o kit do castelo, o das cavernas e a rocha esculpida dele.

const CASTLE: String = "res://art/dungeons/castle_kit.glb"

static var _by_path: Dictionary[String, DungeonKit] = {}

var _meshes: Dictionary[String, Mesh] = {}
## Peça -> [[forma, posição da forma na peça], ...].
var _shapes: Dictionary[String, Array] = {}


static func of(path: String) -> DungeonKit:
	if not _by_path.has(path):
		_by_path[path] = DungeonKit.new(path)

	return _by_path[path]


## Um kit só com as peças de todos os arquivos (os nomes não se repetem entre eles).
static func of_all(paths: Array) -> DungeonKit:
	var key: String = ",".join(paths)

	if not _by_path.has(key):
		var joined: DungeonKit = DungeonKit.new("")

		for path: String in paths:
			joined._meshes.merge(of(path)._meshes)
			joined._shapes.merge(of(path)._shapes)

		_by_path[key] = joined

	return _by_path[key]


func _init(path: String) -> void:
	if path.is_empty():
		return

	var scene: Node = (load(path) as PackedScene).instantiate()

	for piece: Node in scene.find_children("*", "MeshInstance3D", true, false):
		_read(piece as MeshInstance3D)

	scene.free()


## Os nomes das peças que começam assim (a rocha esculpida vem em pedaços shell_*).
func pieces_named(prefix: String) -> Array[String]:
	var found: Array[String] = []

	found.assign(
		_meshes.keys().filter(func(piece: String) -> bool: return piece.begins_with(prefix))
	)

	return found


func has_piece(piece: String) -> bool:
	return _meshes.has(piece)


func mesh_of(piece: String) -> Mesh:
	return _meshes[piece]


func shapes_of(piece: String) -> Array:
	return _shapes[piece]


func _read(piece: MeshInstance3D) -> void:
	var solids: Array[Node] = piece.find_children("*", "CollisionShape3D", true, false)

	for surface in piece.mesh.get_surface_count():
		var slot: String = piece.mesh.surface_get_material(surface).resource_name

		piece.mesh.surface_set_material(surface, DungeonSurfaces.of(slot))

	_meshes[String(piece.name)] = piece.mesh
	_shapes[String(piece.name)] = solids.map(
		func(solid: CollisionShape3D) -> Array:
			var body: Node3D = solid.get_parent()

			return [solid.shape, body.transform * solid.transform]
	)
