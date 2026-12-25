extends GutTest
## Armas (art/weapons, tools_src/build_starter_weapons.py e build_more_weapons.py): cada glb traz
## os marcadores que o jogo vai usar para a mão, o rastro e o raio do acerto, e cabe no orçamento de
## triângulos.

const WEAPON_PATH: String = "res://art/weapons/%s.glb"
const MARKERS_BY_WEAPON: Dictionary[String, Array] = {
	"espada_curta": ["grip_main", "grip_off", "blade_base", "blade_tip"],
	"lanca": ["grip_main", "grip_off", "blade_base", "blade_tip"],
	"clava": ["grip_main", "grip_off", "blade_base", "blade_tip"],
	"adaga": ["grip_main", "grip_off", "blade_base", "blade_tip"],
	"espada_longa": ["grip_main", "grip_off", "blade_base", "blade_tip"],
	"machado": ["grip_main", "grip_off", "blade_base", "blade_tip"],
	"maca": ["grip_main", "grip_off", "blade_base", "blade_tip"],
	"machado_do_rei": ["grip_main", "grip_off", "blade_base", "blade_tip"],
	"espada_do_brejo": ["grip_main", "grip_off", "blade_base", "blade_tip"],
	"lanca_do_guardiao": ["grip_main", "grip_off", "blade_base", "blade_tip"],
	"espada_do_capitao": ["grip_main", "grip_off", "blade_base", "blade_tip"],
	"adaga_do_alfa": ["grip_main", "grip_off", "blade_base", "blade_tip"],
	"clava_da_presa": ["grip_main", "grip_off", "blade_base", "blade_tip"],
	"marreta_do_capataz": ["grip_main", "grip_off", "blade_base", "blade_tip"],
	"broquel": ["grip_main", "face_center"],
}
## A arma de cada chefe e a da loja do mesmo tipo: as pegadas e a ponta têm de cair no mesmo lugar,
## porque os clipes e o alcance são os mesmos.
const SHOP_TWIN_BY_PRIZE: Dictionary[String, String] = {
	"machado_do_rei": "machado",
	"espada_do_brejo": "espada_curta",
	"lanca_do_guardiao": "lanca",
	"espada_do_capitao": "espada_longa",
	"adaga_do_alfa": "adaga",
	"clava_da_presa": "clava",
	"marreta_do_capataz": "maca",
}
const MAX_TRIANGLES: int = 3000
## A ponta fica à frente da base, ao longo do comprimento (+Y), e a mão fica na origem.
const MIN_REACH: float = 0.2


func test_every_weapon_has_its_markers() -> void:
	for weapon_name in MARKERS_BY_WEAPON:
		assert_eq(
			_missing_markers(_load(weapon_name), MARKERS_BY_WEAPON[weapon_name]), [], weapon_name
		)


func test_every_weapon_fits_the_triangle_budget() -> void:
	for weapon_name in MARKERS_BY_WEAPON:
		var triangles: int = _triangles(_load(weapon_name))

		assert_between(triangles, 1, MAX_TRIANGLES, weapon_name)


func test_the_hand_holds_the_origin_and_the_tip_points_up() -> void:
	for weapon_name in [
		"espada_curta", "lanca", "clava", "adaga", "espada_longa", "machado", "maca"
	]:
		var weapon: Node3D = _load(weapon_name)
		var grip: Node3D = weapon.find_child("grip_main", true, false) as Node3D
		var base: Node3D = weapon.find_child("blade_base", true, false) as Node3D
		var tip: Node3D = weapon.find_child("blade_tip", true, false) as Node3D

		assert_almost_eq(grip.position, Vector3.ZERO, Vector3.ONE * 0.001, weapon_name)
		assert_gt(tip.position.y - base.position.y, MIN_REACH, weapon_name)


func test_a_prize_is_held_where_the_shops_weapon_of_its_kind_is() -> void:
	for prize in SHOP_TWIN_BY_PRIZE:
		for marker in ["grip_main", "grip_off", "blade_tip"]:
			assert_almost_eq(
				_marker(prize, marker),
				_marker(SHOP_TWIN_BY_PRIZE[prize], marker),
				Vector3.ONE * 0.011,
				"%s %s" % [prize, marker]
			)


func test_no_two_prizes_share_a_model() -> void:
	var models: Array[String] = []

	for item in BossPrizes.ITEMS:
		var model: String = BossPrizes.ITEMS[item]["model"]

		assert_false(models.has(model), "%s repete %s" % [item, model])
		models.append(model)


func _marker(weapon_name: String, marker: String) -> Vector3:
	return (_load(weapon_name).find_child(marker, true, false) as Node3D).position


func _load(weapon_name: String) -> Node3D:
	var scene: PackedScene = load(WEAPON_PATH % weapon_name) as PackedScene

	return autofree(scene.instantiate()) as Node3D


func _missing_markers(weapon: Node3D, markers: Array) -> Array:
	var missing: Array = []

	for marker in markers:
		if weapon.find_child(marker, true, false) == null:
			missing.append(marker)

	return missing


func _triangles(weapon: Node3D) -> int:
	var total: int = 0

	for mesh_instance in weapon.find_children("*", "MeshInstance3D", true, false):
		total += _mesh_triangles((mesh_instance as MeshInstance3D).mesh)

	return total


func _mesh_triangles(mesh: Mesh) -> int:
	var total: int = 0

	for surface in mesh.get_surface_count():
		total += mesh.surface_get_array_index_len(surface) / 3

	return total
