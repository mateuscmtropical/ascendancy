class_name RocTower
extends StaticBody3D
## Uma elo-torre (LinkTowers) com o ninho no alto: a escada dá uma volta por fora do tambor até o
## passeio de vigia. As peças são de tools_src/build_link_tower.py. Números do Claude.

const KIT: String = "res://art/dungeons/link_tower_kit.glb"
const HEIGHT: float = 20.0
## Onde a Roc solta quem ela traz, no passeio, ao lado do fim da escada.
const DROP: Vector3 = Vector3(5.1, HEIGHT, -1.6)
const EGG: Vector3 = Vector3(-1.3, HEIGHT + 0.12, 1.2)
## Do meio do ninho: quem está neste raio, no alto, está com ela.
const TOP_RADIUS: float = 7.0
const FAR: float = 1400.0

var egg: Node3D


func _init(has_egg: bool) -> void:
	_add(&"link_tower", Transform3D.IDENTITY)
	_add(&"roc_nest", Transform3D(Basis.IDENTITY, Vector3.UP * HEIGHT))

	if has_egg:
		egg = _add(&"roc_egg", Transform3D(Basis(Vector3.RIGHT, 0.2), EGG))


## O meio do ninho, no mundo.
func nest() -> Vector3:
	return global_position + Vector3.UP * HEIGHT


func drop_spot() -> Vector3:
	return global_position + DROP


func has_on_top(who: Node3D) -> bool:
	var away: Vector3 = who.global_position - nest()

	return Vector2(away.x, away.z).length() < TOP_RADIUS and absf(away.y) < 4.0


func _add(piece: StringName, at: Transform3D) -> MeshInstance3D:
	var kit: DungeonKit = DungeonKit.of(KIT)
	var shown: MeshInstance3D = MeshInstance3D.new()

	shown.mesh = kit.mesh_of(piece)
	shown.transform = at
	shown.visibility_range_end = FAR if piece == &"link_tower" else FAR * 0.35
	add_child(shown)

	for part: Array in kit.shapes_of(piece):
		var solid: CollisionShape3D = CollisionShape3D.new()

		solid.shape = part[0]
		solid.transform = at * (part[1] as Transform3D)
		add_child(solid)

	return shown
