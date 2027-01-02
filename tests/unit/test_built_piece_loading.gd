extends GutTest
## A malha distante que já entrou em cena também é a fonte da sombra: não abrir o modelo duas vezes.

class CountedModel extends Node3D:
	static var births: int = 0

	func _init() -> void:
		births += 1


func test_far_model_is_only_instantiated_once_even_when_it_casts_a_shadow() -> void:
	var near_scene := _piece_scene(Node3D.new(), BoxMesh.new().get_mesh_arrays())
	var far_scene := _piece_scene(CountedModel.new(), BoxMesh.new().get_mesh_arrays())
	var models := "res://test_built_piece_loading_%s.tscn"

	near_scene.take_over_path(models % "lamp")
	far_scene.take_over_path(models % "lamp_far")
	CountedModel.births = 0
	var raised: Node3D = autofree(BuiltPiece.raise(models, "lamp", true, 250))
	var distant: MeshInstance3D = raised.get_node("Far")
	var shadow: MeshInstance3D = raised.get_node("Shade")

	assert_eq(CountedModel.births, 1)
	assert_eq(shadow.mesh, SingleShadow.joined_mesh_of(distant.mesh))
	assert_eq(shadow.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)
	assert_eq(distant.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	assert_ne(distant.mesh, shadow.mesh)
	assert_eq(shadow.transform, Transform3D.IDENTITY)


func _piece_scene(root: Node3D, arrays: Array) -> PackedScene:
	var scene := PackedScene.new()
	var shown := MeshInstance3D.new()
	var mesh := ArrayMesh.new()

	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	shown.mesh = mesh
	root.add_child(shown)
	shown.owner = root
	scene.pack(root)
	root.free()
	return scene
