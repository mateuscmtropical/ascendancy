class_name CreatureCoat
extends RefCounted
## A própria malha do lobo já distingue lombo, máscara e peito. A tinta aquece a pelagem
## e o brilho de borda destaca a silhueta. Um único material por pelagem para o bando.

const TINT_BY_SPECIES: Dictionary[Creature.Species, Color] = {
	Creature.Species.WOLF: Color(0.78, 0.66, 0.54),
}
const RIM_AMOUNT: float = 0.25
const RIM_TINT: float = 0.3
const DYED_META: StringName = &"creature_coat"
const TINTED_META: StringName = &"is_tinted"


## Tinge os meshes do modelo da espécie (nada, se ela fica na cor em que veio).
static func dye(meshes: Array[GeometryInstance3D], species: Creature.Species) -> void:
	if not TINT_BY_SPECIES.has(species):
		return

	for mesh in meshes:
		_dye_surfaces(mesh as MeshInstance3D, species)


## Se a cor deste material é a tinta de um pelo (e não o branco sob uma pintura por vértice).
static func is_dyed(material: BaseMaterial3D) -> bool:
	return material.has_meta(TINTED_META)


static func _dye_surfaces(mesh: MeshInstance3D, species: Creature.Species) -> void:
	if mesh == null or mesh.mesh == null:
		return

	for surface in mesh.mesh.get_surface_count():
		var source: BaseMaterial3D = mesh.mesh.surface_get_material(surface) as BaseMaterial3D

		if source != null:
			mesh.set_surface_override_material(surface, _dyed(source, species))


static func _dyed(source: BaseMaterial3D, species: Creature.Species) -> BaseMaterial3D:
	var dyed: BaseMaterial3D

	if source.has_meta(DYED_META):
		return source.get_meta(DYED_META)

	dyed = source.duplicate()
	dyed.albedo_color = TINT_BY_SPECIES[species]
	dyed.rim_enabled = true
	dyed.rim = RIM_AMOUNT
	dyed.rim_tint = RIM_TINT
	dyed.set_meta(TINTED_META, true)
	source.set_meta(DYED_META, dyed)

	return dyed
