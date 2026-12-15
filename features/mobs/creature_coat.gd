class_name CreatureCoat
extends RefCounted
## A cor do pelo por cima da textura do modelo. O lobo veio do Tripo cinza-azulado claro, quase da
## cor da névoa: de longe era uma mancha pálida no chão (relatório de 2026-12-09, A15). Tingido
## inteiro de escuro virou uma mancha escura sem forma na grama (reauditoria de 12/12). Os lobos do
## Elden Ring (refs er_wolf_hit_death) e do Witcher 3 (w3_wolves_pack) têm dois tons: lombo e
## cabeça escuros, barriga, peito e pernas claros; é o contraste entre os dois que desenha o bicho.
## A tinta (TINT_BY_SPECIES) multiplica a textura e dá o tom claro; uma segunda passada
## (creature_saddle.gdshader) escurece o lombo pela altura no modelo, de SADDLE_SHARES da altura
## da malha para cima. A borda acesa (rim) separa o contorno do chão. O material tingido é um só
## por espécie, guardado no material do modelo (morre com ele).

const TINT_BY_SPECIES: Dictionary[Creature.Species, Color] = {
	Creature.Species.WOLF: Color(0.78, 0.66, 0.54),
}
## O quanto o lombo escurece o tom claro. Na revisão de 13/12 o lombo de 0,4 com o claro frio
## virou uma bola preta sobre pernas azuladas, sem cabeça nem focinho: o claro puxa para o quente
## (a textura é azulada) e o lombo escurece menos, só da metade da altura para cima.
const SADDLE_BY_SPECIES: Dictionary[Creature.Species, Color] = {
	Creature.Species.WOLF: Color(0.52, 0.5, 0.48),
}
## Abaixo da primeira parte da altura, claro; acima da segunda, o lombo inteiro.
const SADDLE_SHARES: Vector2 = Vector2(0.5, 0.8)
const RIM_AMOUNT: float = 0.25
const RIM_TINT: float = 0.3
const SADDLE_SHADER: Shader = preload("res://features/mobs/creature_saddle.gdshader")
const DYED_META: StringName = &"creature_coat"


## Tinge os meshes do modelo da espécie (nada, se ela fica na cor em que veio).
static func dye(meshes: Array[GeometryInstance3D], species: Creature.Species) -> void:
	if not TINT_BY_SPECIES.has(species):
		return

	for mesh in meshes:
		_dye_surfaces(mesh as MeshInstance3D, species)


static func _dye_surfaces(mesh: MeshInstance3D, species: Creature.Species) -> void:
	if mesh == null or mesh.mesh == null:
		return

	for surface in mesh.mesh.get_surface_count():
		var source: BaseMaterial3D = mesh.mesh.surface_get_material(surface) as BaseMaterial3D

		if source != null:
			mesh.set_surface_override_material(
				surface, _dyed(source, species, mesh.mesh.get_aabb().end.y)
			)


static func _dyed(source: BaseMaterial3D, species: Creature.Species, top: float) -> BaseMaterial3D:
	var dyed: BaseMaterial3D

	if source.has_meta(DYED_META):
		return source.get_meta(DYED_META)

	dyed = source.duplicate()
	dyed.albedo_color = TINT_BY_SPECIES[species]
	dyed.rim_enabled = true
	dyed.rim = RIM_AMOUNT
	dyed.rim_tint = RIM_TINT

	if SADDLE_BY_SPECIES.has(species):
		dyed.next_pass = _saddle(SADDLE_BY_SPECIES[species], top)

	source.set_meta(DYED_META, dyed)

	return dyed


static func _saddle(saddle: Color, top: float) -> ShaderMaterial:
	var material: ShaderMaterial = ShaderMaterial.new()

	material.shader = SADDLE_SHADER
	material.set_shader_parameter(&"saddle", saddle)
	material.set_shader_parameter(&"light_below", top * SADDLE_SHARES.x)
	material.set_shader_parameter(&"dark_from", top * SADDLE_SHARES.y)

	return material
