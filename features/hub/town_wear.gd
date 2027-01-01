@tool
class_name TownWear
extends RefCounted
## Troca, na importação dos modelos da vila, as paredes, os telhados e o calçamento lisos pelos
## que têm o tempo pintado por cima (art/shaders/town_masonry.gdshader): manchas de tom, limo no
## rejunte, o pé do muro úmido, cada telha com o seu tom. Um material por nome para todos os
## modelos. As lojas (só o lado de dentro) seguem limpas, e da sede da fazenda, que é parede de
## dentro e de fora na mesma peça, só muda o telhado.

const FOLDER: String = "res://art/materials/town/"
const FILE_BY_NAME: Dictionary[String, String] = {
	"M_TownPlaster": "plaster",
	"M_TownStone": "stone",
	"M_TownBrick": "brick",
	"M_TownTiles": "tiles",
	"M_TownSlate": "slate",
	"M_GateStone": "gate_stone",
	"M_GateRoof": "gate_roof",
	"M_GroundStreet": "street",
	"M_GroundStone": "pavement",
	"M_GroundBrick": "brick_paving",
}
const INDOOR_FOLDER: String = "/shops/"
const LIVED_IN_MODEL: String = "farmhouse.gltf"
const ROOFS: Array[String] = ["M_TownTiles", "M_TownSlate"]


static func apply_to(scene: Node, source_path: String) -> void:
	if source_path.contains(INDOOR_FOLDER):
		return

	var is_lived_in: bool = source_path.ends_with(LIVED_IN_MODEL)

	for node in scene.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = (node as MeshInstance3D).mesh

		if mesh == null:
			continue

		for surface in mesh.get_surface_count():
			var material: Material = mesh.surface_get_material(surface)

			if material == null or not FILE_BY_NAME.has(material.resource_name):
				continue

			if not is_lived_in or material.resource_name in ROOFS:
				mesh.surface_set_material(surface, worn(material.resource_name))


static func worn(called: String) -> ShaderMaterial:
	return load(FOLDER + FILE_BY_NAME[called] + ".tres")
