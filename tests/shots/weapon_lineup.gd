extends Node3D
## Vitrine das armas iniciais (art/weapons) para o dono aprovar: todas em pé, lado a lado, o lado
## chato para a câmera da frente. Câmeras: LineupFront, LineupThree (três quartos). Com
## -- --weapons=a,b,c mostra outras (as dos chefes).

const WEAPON_PATH: String = "res://art/weapons/%s.glb"
const LINEUP: PackedStringArray = ["espada_curta", "broquel", "lanca", "clava"]
const SPACING: float = 0.62
## Folga entre o ponto mais baixo da arma e o chão: de pé, como numa estante.
const FLOOR_GAP: float = 0.04
const CAMERA_TARGET: Vector3 = Vector3(0.0, 0.95, 0.0)


func _ready() -> void:
	var lineup: PackedStringArray = _asked()
	var first_x: float = -SPACING * (lineup.size() - 1) / 2.0

	for index in lineup.size():
		_stand(lineup[index], first_x + SPACING * index)

	for camera_name in ["LineupFront", "LineupThree"]:
		(get_node(camera_name) as Camera3D).look_at(CAMERA_TARGET)


func _asked() -> PackedStringArray:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--weapons="):
			return argument.trim_prefix("--weapons=").split(",")

	return LINEUP


func _stand(weapon_name: String, x: float) -> void:
	var weapon: Node3D = (load(WEAPON_PATH % weapon_name) as PackedScene).instantiate()

	add_child(weapon)
	weapon.position = Vector3(x, FLOOR_GAP - _lowest_point(weapon), 0.0)


func _lowest_point(weapon: Node3D) -> float:
	var meshes: Array[Node] = weapon.find_children("*", "MeshInstance3D", true, false)
	var lows: Array = meshes.map(
		func(mesh: Node) -> float: return (mesh as MeshInstance3D).get_aabb().position.y
	)

	return lows.min()
