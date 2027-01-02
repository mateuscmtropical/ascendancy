extends GutTest
## O acabamento da masmorra das armaduras pela regra dos gráficos do dono (P63): nas peças, nada de
## cor chapada sem normal e aspereza, e os salões fechados refletem a si mesmos.

var _keep: DungeonKeep


func before_all() -> void:
	_keep = DungeonKeep.make()
	add_child(_keep)


func after_all() -> void:
	_keep.free()


func test_the_keep_has_all_its_statues_even_if_the_armor_loaded_first() -> void:
	var expected: int = 0
	var found: int = 0

	for listed: Array in _keep.plan.data["statues"]:
		if _keep.regions.has(listed[0]):
			expected += 1

	for region: Node3D in _keep.regions.values():
		for child: Node in region.get_children():
			if child is LivingArmorModel and child.is_statue:
				found += 1

	assert_gt(expected, 0)
	assert_eq(found, expected)


func test_every_piece_has_relief_and_roughness_maps() -> void:
	var flat: Dictionary[String, bool] = {}

	for shown: MultiMeshInstance3D in _keep.find_children("*", "MultiMeshInstance3D", true, false):
		if shown is not DungeonFlames:
			for surface in shown.multimesh.mesh.get_surface_count():
				var material: Material = shown.multimesh.mesh.surface_get_material(surface)

				if not _is_finished(material):
					flat["%s: %s" % [shown.name, material]] = true

	assert_eq(flat.keys(), [])


func _is_finished(material: Material) -> bool:
	if material is ShaderMaterial:
		return (material as ShaderMaterial).shader == DungeonSurfaces.STONE_SHADER

	var plain: BaseMaterial3D = material as BaseMaterial3D

	return (
		plain.albedo_texture != null
		and plain.normal_texture != null
		and plain.roughness_texture != null
	)


## A mesma peça nos vários trechos conserva um único buffer de geometria fria,
## mas mantém um lote por região para o frustum, alcance e sombras não mudarem.
func test_regions_share_only_the_geometry_of_repeated_pieces() -> void:
	var meshes: Dictionary[String, Mesh] = {}
	var draws: Dictionary[MultiMesh, bool] = {}
	var unshared: Array[String] = []
	var reuses: int = 0

	for region: Node3D in _keep.regions.values():
		for child: Node in region.get_children():
			var drawing: MultiMeshInstance3D = child as MultiMeshInstance3D

			if drawing == null or drawing is DungeonFlames:
				continue

			var batch: MultiMesh = drawing.multimesh
			var piece: String = String(drawing.name)
			if meshes.has(piece):
				reuses += 1
				if meshes[piece] != batch.mesh:
					unshared.append("%s/%s" % [region.name, piece])
			else:
				meshes[piece] = batch.mesh

			assert_false(draws.has(batch), "cada trecho conserva o lote da peça")
			draws[batch] = true

	assert_gt(reuses, 0, "o castelo usa as mesmas peças em vários trechos")
	assert_eq(unshared, [], "uma malha fria por peça, não uma por trecho")


func test_the_closed_halls_reflect_themselves() -> void:
	var probes: Array = _keep.find_children("*", "ReflectionProbe", true, false)
	var arena: Vector3 = KeepPlan.spot_of(_keep.plan.room_named("Arena")["cells"][0]) + Vector3.UP

	assert_eq(probes.size(), KeepProbes.HALLS.size())
	assert_true(probes.any(_holds.bind(arena)))


static func _holds(probe: ReflectionProbe, spot: Vector3) -> bool:
	return AABB(probe.position - probe.size * 0.5, probe.size).has_point(spot)


## O que ainda não cumpre a regra: imprime, não falha (os modelos são de outras frentes).
func test_list_what_is_still_flat() -> void:
	var flat: Dictionary[String, int] = {}

	for shown: MeshInstance3D in _keep.find_children("*", "MeshInstance3D", true, false):
		for surface in shown.mesh.get_surface_count() if shown.mesh != null else 0:
			var material: BaseMaterial3D = shown.get_active_material(surface) as BaseMaterial3D
			var maps: String = "" if material == null else _missing_of(material)

			if maps != "":
				var key: String = "%s | %s | %s" % [shown.owner, material.resource_name, maps]

				flat[key] = flat.get(key, 0) + 1

	for key in flat:
		print("CHAPADO %s x%d" % [key, flat[key]])

	pass_test("listed")


static func _missing_of(material: BaseMaterial3D) -> String:
	var missing: PackedStringArray = []

	if material.albedo_texture == null:
		missing.append("cor")

	if material.normal_texture == null:
		missing.append("normal")

	if material.roughness_texture == null:
		missing.append("aspereza")

	return ",".join(missing)
