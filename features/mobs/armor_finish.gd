class_name ArmorFinish
extends RefCounted
## O acabamento da armadura viva pelo grau dela (ArmorRank), para se ver de longe qual é mais forte:
## ferrugem fosca nas de fora, o aço do arquivo no salão dos juramentos, azinhavre na cripta, filete
## de ouro na galeria e aço azul polido na sala das estrelas. Só muda valores do material de cada
## superfície (cor, metal, aspereza), nunca liga um recurso novo: a placa já tem a receita dele
## pronta e nada engasga. Uma cópia por material e grau, para todas as armaduras.

const PLATE: String = "M_ArmorPlate"
const RIM: String = "M_ArmorRim"
const CLOTH: String = "M_ArmorCloth"
const LEATHER: String = "M_ArmorLeather"
## Por superfície: [cor que multiplica a do arquivo, vezes o metal, vezes a aspereza]. Sem linha, a
## superfície fica a do arquivo.
const LOOKS: Dictionary[ArmorRank.Grade, Dictionary] = {
	ArmorRank.Grade.RUSTED:
	{
		PLATE: [Color(1.05, 0.66, 0.44), 0.4, 1.35],
		RIM: [Color(0.62, 0.5, 0.42), 0.35, 1.4],
		CLOTH: [Color(0.86, 0.8, 0.66), 1.0, 1.0],
		LEATHER: [Color(0.9, 0.82, 0.7), 1.0, 1.0],
	},
	ArmorRank.Grade.GRAVEBOUND:
	{
		PLATE: [Color(0.74, 0.88, 0.84), 0.9, 1.05],
		RIM: [Color(0.5, 0.95, 0.78), 0.6, 1.15],
		CLOTH: [Color(0.62, 0.68, 0.72), 1.0, 1.0],
	},
	ArmorRank.Grade.GILDED:
	{
		PLATE: [Color(1.12, 1.06, 0.96), 1.1, 0.72],
		RIM: [Color(1.75, 1.35, 0.8), 1.3, 0.55],
		CLOTH: [Color(1.2, 0.95, 0.85), 1.0, 1.0],
	},
	ArmorRank.Grade.STARBOUND:
	{
		PLATE: [Color(0.52, 0.64, 1.0), 1.15, 0.6],
		RIM: [Color(1.05, 1.35, 2.1), 1.3, 0.5],
		CLOTH: [Color(0.5, 0.62, 1.15), 1.0, 1.0],
	},
}
## Os olhos acordados brilham mais quanto mais forte ela é.
const EYES: Dictionary[ArmorRank.Grade, float] = {
	ArmorRank.Grade.RUSTED: 0.55,
	ArmorRank.Grade.SWORN: 1.0,
	ArmorRank.Grade.GRAVEBOUND: 1.1,
	ArmorRank.Grade.GILDED: 1.25,
	ArmorRank.Grade.STARBOUND: 1.6,
}

## Grau -> material do arquivo -> o dele.
static var _worn: Dictionary[ArmorRank.Grade, Dictionary] = {}


## Veste mesh (a casca, com os materiais do arquivo) com o acabamento do grau.
static func wear(mesh: MeshInstance3D, grade: ArmorRank.Grade) -> void:
	for surface in mesh.mesh.get_surface_count():
		var plain: StandardMaterial3D = mesh.mesh.surface_get_material(surface)

		if LOOKS.get(grade, {}).has(plain.resource_name):
			mesh.set_surface_override_material(surface, _finished(plain, grade))


static func _finished(plain: StandardMaterial3D, grade: ArmorRank.Grade) -> StandardMaterial3D:
	var look: Array = LOOKS[grade][plain.resource_name]
	var done: Dictionary = _worn.get_or_add(grade, {})

	if not done.has(plain):
		var finished: StandardMaterial3D = plain.duplicate()

		finished.albedo_color = Color(
			minf(plain.albedo_color.r * look[0].r, 1.0),
			minf(plain.albedo_color.g * look[0].g, 1.0),
			minf(plain.albedo_color.b * look[0].b, 1.0)
		)
		finished.metallic = minf(plain.metallic * look[1], 1.0)
		finished.roughness = minf(plain.roughness * look[2], 1.0)
		done[plain] = finished

	return done[plain]
