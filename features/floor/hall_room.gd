class_name HallRoom
extends Node3D
## Um cômodo da masmorra fechada (HallsPlan), já mobiliado (HallsDressing): um desenho por peça
## (MultiMesh), um corpo sólido, os fogos, o luar (HallMoon), as armaduras vazias e o reflexo. O
## KeepHalls só mostra os cômodos que se veem de onde o herói está.

## Mais fundo que isto o piso de colisão não vai; o teto é uma laje na altura da chave da abóbada.
const SLAB: float = 1.0
## As lajes passam isto umas por cima das outras: sem isso sobrava uma fresta no alto das escadas.
const OVERLAP: float = 0.06
## Fogos desta masmorra que as outras não têm: onde nasce a chama na peça, a altura dela e o
## alcance da luz (DungeonFlames). A do lustre acende a abóbada; quem ilumina o chão é o HallMoon.
const OWN_FIRES: Dictionary[String, Array] = {
	"halls_corona": [Vector3(0.0, -4.6, 0.0), 0.0, 12.5],
	"oath_fire": [Vector3(0.0, 1.72, 0.0), 1.5, 19.0],
}
## Aqui a vela também acende o que está em volta dela, a esta distância (m) de outro fogo: são
## poucos cômodos por vez, e na cripta só elas mostravam os túmulos.
const LIGHT_GAP: float = 5.5
## Salões de dezesseis metros de altura: o fogo daqui ilumina mais que o das outras masmorras.
const FIRE_FORCE: float = 1.4
## Peças que não fazem sombra: o chão, o que deita nele, o que fica acima de toda luz e o pano
## encostado na parede.
const NO_SHADOW: Array[String] = [
	"halls_vault", "keep_floor", "keep_carpet", "floor_rosette", "candles", "bones", "oath_banner"
]
const EYES: float = 1.7
const STATUE_SIGHT: Vector2 = Vector2(0.45, 2.2)
const STATUE_BODY: Vector3 = Vector3(0.7, 1.7, 0.7)

var title: String = ""
var body: StaticBody3D = StaticBody3D.new()

var _kit: DungeonKit
## Tudo que se desenha: [peça, lugar dela].
var _pieces: Array = []


static func raise(room_title: String, kit: DungeonKit) -> HallRoom:
	var room: HallRoom = HallRoom.new()

	room.title = room_title
	room.name = room_title.replace("'", "").to_pascal_case()
	room._kit = kit
	room._build()

	return room


## Mais uma peça do kit, com o corpo dela (o trono, o fogo).
func place(piece: String, where: Transform3D) -> void:
	_pieces.append([piece, where])
	DungeonGate.add_solids(body, _solids_of(piece, where))


## Fora de vista, nada dele roda nem se desenha; os sólidos ficam.
func show_while(is_near: bool) -> void:
	visible = is_near
	process_mode = PROCESS_MODE_INHERIT if is_near else PROCESS_MODE_DISABLED


func _build() -> void:
	body.name = "Solid"
	# Parado (show_while), o corpo sairia da física: quem anda no salão ao lado cairia por ele.
	body.disable_mode = CollisionObject3D.DISABLE_MODE_KEEP_ACTIVE
	add_child(body)
	_lay_slabs()

	for piece: Array in HallsPlan.pieces_of(title) + HallsDressing.pieces_of(title):
		place(piece[0], piece[1])

	for piece: Array in HallsDressing.fixtures_of(title):
		place(piece[0], piece[1])

	_draw_pieces()
	add_child(_flames())
	add_child(HallMoon.over(title, _pieces))
	HallsDressing.statues_of(title).map(_stand_statue)

	add_child(_probe())


func _lay_slabs() -> void:
	var box: AABB = HallsPlan.box_of(title)
	var top: float = HallsPlan.ROOMS[title]["level"] + HallsPlan.ceiling_of(title)

	for slab: Array in HallsPlan.floors_of(title):
		_lay_slab((slab[0] as Rect2).grow(OVERLAP), slab[1] - SLAB * 0.5)

	_lay_slab(Rect2(box.position.x, box.position.z, box.size.x, box.size.z), top + SLAB * 0.5)


func _lay_slab(area: Rect2, height: float) -> void:
	var slab: BoxShape3D = BoxShape3D.new()
	var middle: Vector2 = area.get_center()

	slab.size = Vector3(area.size.x, SLAB, area.size.y)
	DungeonGate.add_solids(
		body, [[slab, Transform3D(Basis(), Vector3(middle.x, height, middle.y))]]
	)


func _solids_of(piece: String, where: Transform3D) -> Array:
	return _kit.shapes_of(piece).map(
		func(solid: Array) -> Array: return [solid[0], where * (solid[1] as Transform3D)]
	)


func _draw_pieces() -> void:
	var places: Dictionary[String, Array] = {}

	for piece: Array in _pieces:
		places.get_or_add(piece[0], []).append(piece[1])

	for piece in places:
		add_child(_drawing(piece, places[piece]))


func _drawing(piece: String, places: Array) -> MultiMeshInstance3D:
	var shown: MultiMeshInstance3D = MultiMeshInstance3D.new()

	shown.name = piece.to_pascal_case()
	shown.multimesh = MultiMesh.new()
	shown.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	shown.multimesh.mesh = DungeonKeep.chilled(_kit.mesh_of(piece))
	shown.multimesh.instance_count = places.size()

	for index in places.size():
		shown.multimesh.set_instance_transform(index, places[index])

	if NO_SHADOW.any(piece.begins_with):
		shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	return shown


func _flames() -> DungeonFlames:
	var fires: Dictionary[String, Array] = DungeonKeep.FIRES.merged(OWN_FIRES)
	var listed: Array = _pieces.map(
		func(piece: Array) -> Array: return lit(piece[0], piece[1], fires)
	)

	return DungeonFlames.make(listed, fires, LIGHT_GAP, FIRE_FORCE)


## A linha desta peça para o DungeonFlames, que não sabe do tamanho dela: num braseiro maior a chama
## nascia abaixo da borda.
static func lit(piece: String, where: Transform3D, fires: Dictionary[String, Array]) -> Array:
	var mouth: Vector3 = fires[piece][0] if fires.has(piece) else Vector3.ZERO
	var more: float = where.basis.get_scale().y - 1.0

	return [
		piece, where.origin + Vector3.UP * mouth.y * more, rad_to_deg(where.basis.get_euler().y)
	]


## [classe, pose, lugar, tamanho]: do tamanho da que acorda, para uma não se distinguir da outra.
func _stand_statue(listed: Array) -> void:
	var statue: LivingArmorModel = DungeonKeep.STATUE_SCENE.instantiate()
	var meshes: Array[GeometryInstance3D] = []
	var block: BoxShape3D = BoxShape3D.new()

	statue.is_statue = true
	statue.role = listed[0]
	statue.rest_pose = listed[1]
	meshes.assign(statue.find_children("*", "GeometryInstance3D", true, false))
	CreatureBodyTables.prepare_model(statue, meshes, Creature.Species.LIVING_ARMOR)
	statue.transform = listed[2] * statue.transform
	add_child(statue, true)
	SightClearer.watch(statue, STATUE_SIGHT * listed[3])
	block.size = STATUE_BODY * listed[3]
	DungeonGate.add_solids(
		body,
		[[block, statue.transform.orthonormalized().translated(Vector3.UP * block.size.y * 0.5)]]
	)


## O reflexo da sala, tirado uma vez: metal e piso molhado refletem o salão e não o céu.
func _probe() -> ReflectionProbe:
	var probe: ReflectionProbe = ReflectionProbe.new()
	var box: AABB = HallsPlan.box_of(title)

	probe.name = "Reflection"
	probe.size = box.size
	probe.position = box.get_center()
	probe.origin_offset = Vector3.UP * (HallsPlan.ROOMS[title]["level"] + EYES - box.get_center().y)
	probe.box_projection = true
	probe.interior = true
	probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	probe.ambient_color = KeepGloom.AMBIENT
	probe.ambient_color_energy = KeepGloom.AMBIENT_FORCE
	probe.blend_distance = KeepProbes.BLEND
	probe.update_mode = ReflectionProbe.UPDATE_ONCE

	return probe
