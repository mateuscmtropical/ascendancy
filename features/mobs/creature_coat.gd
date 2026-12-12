class_name CreatureCoat
extends RefCounted
## A cor do pelo por cima da textura do modelo. O lobo veio do Tripo cinza-azulado claro, quase da
## cor da névoa: de longe era uma mancha pálida no chão (relatório de 2026-12-09, A15; os lobos do
## Elden Ring e do Witcher 3 têm pelo escuro, de contraste forte com terra e grama). A tinta
## multiplica a textura; o material tingido é um só por espécie, guardado no material do modelo
## (morre com ele).

const TINT_BY_SPECIES: Dictionary[Creature.Species, Color] = {
	Creature.Species.WOLF: Color(0.34, 0.3, 0.28),
}
const DYED_META: StringName = &"creature_coat"


## Tinge os meshes do modelo da espécie (nada, se ela fica na cor em que veio).
static func dye(meshes: Array[GeometryInstance3D], species: Creature.Species) -> void:
	if not TINT_BY_SPECIES.has(species):
		return

	for mesh in meshes:
		_dye_surfaces(mesh as MeshInstance3D, TINT_BY_SPECIES[species])


static func _dye_surfaces(mesh: MeshInstance3D, tint: Color) -> void:
	if mesh == null or mesh.mesh == null:
		return

	for surface in mesh.mesh.get_surface_count():
		var source: BaseMaterial3D = mesh.mesh.surface_get_material(surface) as BaseMaterial3D

		if source != null:
			mesh.set_surface_override_material(surface, _dyed(source, tint))


static func _dyed(source: BaseMaterial3D, tint: Color) -> BaseMaterial3D:
	var dyed: BaseMaterial3D

	if source.has_meta(DYED_META):
		return source.get_meta(DYED_META)

	dyed = source.duplicate()
	dyed.albedo_color = tint
	source.set_meta(DYED_META, dyed)

	return dyed
