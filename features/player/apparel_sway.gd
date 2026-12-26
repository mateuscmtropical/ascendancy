class_name ApparelSway
extends SpringBoneSimulator3D
## O balanço do pano de uma peça de roupa (a capa de viagem). A peça traz correntes de ossos soltos
## sway_<corrente>_<elo> (tools_src/build_apparel.py) que o esqueleto do herói não tem: attach os
## põe nele, no lugar em que a peça os tem, e este simulador de molas do Godot os balança com o
## corpo. O pano pende pela gravidade, atrasa no passo, abre para trás na corrida (o ângulo sai de
## velocidade x DRAG / (STIFFNESS + GRAVITY): na barra uns 12 graus andando, 35 correndo; no alto
## TOP_DRAG_SHARE disso) e assenta ao parar. Cápsulas no tronco e nas pernas não o deixam entrar
## no corpo.
## Custa uma dúzia de ossos por quadro, só no herói e só com a peça vestida. Quem veste solta este
## nó junto com a malha da peça; os ossos ficam no esqueleto, parados (o Godot não tira osso).
# ponytail: roda no passo do desenho, e o corpo anda no da física (60 por segundo, sem
# interpolação); acima de 60 quadros o pano pode tremer de leve. Se aparecer, ligar a
# interpolação de física do projeto.

const BONE_PREFIX: String = "sway_"
## Os do penacho do elmo do cavaleiro, que pendem da cabeça e não têm parede no quadril.
const PLUME_PREFIX: String = "plume_"
## Bem mais pesado que a capa, para cair logo: com os valores dela a crina ficava reta no golpe.
const PLUME_DRAG: float = 0.3
const PLUME_GRAVITY: float = 6.0
const ROOT_SUFFIX: String = "_0"
## Quanto o pano volta ao lugar de descanso, quanto pesa e quanto o ar o freia.
const STIFFNESS: float = 0.3
const GRAVITY: float = 1.2
const DRAG: float = 0.2
## Quanto do freio do ar o primeiro elo leva (o último leva todo): o alto do pano fica junto das
## costas e a barra abre para trás. Com o mesmo freio em todos os elos o pano saía reto do ombro,
## como uma tábua afastada das costas.
const TOP_DRAG_SHARE: float = 0.3
## Meia espessura do pano contra as cápsulas do corpo.
const CLOTH_RADIUS: float = 0.03
## Cápsulas do corpo: do osso até o filho dele, com este raio, a esta distância para o lado.
## Sempre até o filho direto: a cápsula gira com o osso em que está, e uma só de spine_01 ao
## pescoço saía 30 graus do tronco quando a animação curva a coluna (o alto empurrava o pano para
## longe e a lombar ficava sem nada; ao parar de correr o colete aparecia através do pano). O
## tronco é largo e chato: duas cápsulas lado a lado por osso, e não uma redonda no meio, que
## deixava o pano entrar pelos flancos.
const BODY_CAPSULES: Array[Array] = [
	[&"pelvis", &"spine_01", 0.13, -0.08],
	[&"pelvis", &"spine_01", 0.13, 0.08],
	[&"spine_01", &"spine_02", 0.12, -0.08],
	[&"spine_01", &"spine_02", 0.12, 0.08],
	[&"spine_02", &"spine_03", 0.12, -0.08],
	[&"spine_02", &"spine_03", 0.12, 0.08],
	[&"spine_03", &"neck_01", 0.12, -0.08],
	[&"spine_03", &"neck_01", 0.12, 0.08],
	# The leather skirt flares out round the hips past the skin: standing after a run its edge poked
	# through the cape at hip height (comparison P4, recorded from behind). Radius of Claude, the
	# owner did not choose it.
	[&"pelvis", &"thigh_l", 0.15, 0.0],
	[&"pelvis", &"thigh_r", 0.15, 0.0],
	[&"thigh_l", &"calf_l", 0.1, 0.0],
	[&"thigh_r", &"calf_r", 0.1, 0.0],
	[&"calf_l", &"foot_l", 0.075, 0.0],
	[&"calf_r", &"foot_r", 0.075, 0.0],
]

## The cloth never swings round to the front of the body: a wall across the hips, this far (m) in
## front of the pelvis bone, keeps it at the back. Stopping from a run and landing from a jump threw
## it through the flank to the belly (recording of 20/12). As in Elden Ring, a cape overshoots
## against the legs and settles. Number of Claude, the owner did not choose it.
const FRONT_WALL: float = 0.02
## Quanto as placas do cavaleiro passam do corpo.
const KNIGHT_PADDING: float = 0.05
## A capa sobre placas é longa e leve, e abre mais na corrida, por cima da canela que vai para trás
## (a barra que voa atrás de quem corre, como nas capas compridas de Elden Ring). Com 0.4 de freio e
## o peso da capa de viagem a canela furava o pano 25 cm. Números do Claude, dono não escolheu.
const KNIGHT_DRAG: float = 0.7
const KNIGHT_GRAVITY: float = 0.4
const KNIGHT_CALF_ROOM: float = 0.05
## A barra comprida dela raspa o chão na rolagem: o chão que ela sente fica isto acima dos pés.
const KNIGHT_GROUND_ROOM: float = 0.03
## A parede dela fica atrás do quadril, dentro do fraldão: o pano que entrava entre as cápsulas
## ficava preso nas placas. Mais para trás (-0.16) ele furava o broquel guardado.
const KNIGHT_WALL: float = -0.12
## O pano do cavaleiro é desenhado levado para a esquerda (blow, em tools_src/build_knight_set.py) e
## os ossos dele pendem retos: para a malha não ser furada pela perna, o osso tem de bater nela isto
## (m) mais à direita.
const KNIGHT_LEG_SHIFT: Dictionary[StringName, float] = {
	&"thigh_l": -0.1,
	&"thigh_r": -0.1,
	&"calf_l": -0.22,
	# menos que a esquerda: mais para fora ela dobrava a língua da direita dele
	&"calf_r": -0.155,
}

var _padding: float = 0.0


## Põe em body os ossos soltos que a peça (esqueleto piece) traz e devolve o simulador que os
## balança, já filho de body; null se a peça não traz nenhum. padding: quanto a armadura sob o pano
## passa do corpo (as cápsulas crescem isso).
static func attach(
	piece: Skeleton3D, body: Skeleton3D, padding: float = 0.0, prefix: String = BONE_PREFIX
) -> ApparelSway:
	var bones: Array = sway_bones(piece, prefix)
	var sway: ApparelSway

	if bones.is_empty():
		return null

	for bone_name: String in bones:
		_graft(bone_name, piece, body)

	sway = ApparelSway.new()
	sway._padding = padding
	body.add_child(sway)
	sway._hang(bones)

	return sway


## Os ossos soltos de um esqueleto, em ordem (corrente a corrente, de cima para baixo).
static func sway_bones(skeleton: Skeleton3D, prefix: String = BONE_PREFIX) -> Array:
	var bones: Array = range(skeleton.get_bone_count()).map(skeleton.get_bone_name).filter(
		func(bone_name: String) -> bool: return bone_name.begins_with(prefix)
	)

	bones.sort()

	return bones


## O osso entra em body pendurado no mesmo pai e no mesmo lugar (do esqueleto) que tem na peça. The
## bones of the last cape stay behind, and two capes share names but not parents (the traveler's
## hangs from spine_03, the knight's from spine_01): the bone takes the parent of the new one.
static func _graft(bone_name: String, piece: Skeleton3D, body: Skeleton3D) -> void:
	var source: int = piece.find_bone(bone_name)
	var parent: int = body.find_bone(piece.get_bone_name(piece.get_bone_parent(source)))
	var bone: int = body.find_bone(bone_name)

	if bone == -1:
		bone = body.add_bone(bone_name)

	body.set_bone_parent(bone, parent)
	body.set_bone_rest(
		bone,
		body.get_bone_global_rest(parent).affine_inverse() * piece.get_bone_global_rest(source)
	)
	body.reset_bone_pose(bone)


func _hang(bones: Array) -> void:
	var roots: Array = bones.filter(
		func(bone_name: String) -> bool: return bone_name.ends_with(ROOT_SUFFIX)
	)

	setting_count = roots.size()

	for index in roots.size():
		_hang_chain(index, roots[index], bones)

	for capsule: Array in BODY_CAPSULES:
		_add_capsule(
			capsule[0],
			capsule[1],
			capsule[2] + _padding + _calf_room(capsule[0]),
			capsule[3] + _leg_shift(capsule[0])
		)

	if roots[0].begins_with(BONE_PREFIX):
		_add_front_wall()
		_add_floor()


func _leg_shift(bone_name: StringName) -> float:
	return KNIGHT_LEG_SHIFT.get(bone_name, 0.0) if _padding > 0.0 else 0.0


func _calf_room(bone_name: StringName) -> float:
	return KNIGHT_CALF_ROOM if _padding > 0.0 and bone_name.begins_with("calf") else 0.0


func _hang_chain(index: int, root: String, bones: Array) -> void:
	var chain: String = root.trim_suffix(ROOT_SUFFIX)
	var links: Array = bones.filter(
		func(bone_name: String) -> bool: return bone_name.begins_with(chain)
	)
	var skeleton: Skeleton3D = get_skeleton()
	var last_rest: Transform3D = skeleton.get_bone_rest(skeleton.find_bone(links.back()))
	var drag_down_the_cloth: Curve = Curve.new()

	drag_down_the_cloth.add_point(Vector2(0.0, TOP_DRAG_SHARE))
	drag_down_the_cloth.add_point(Vector2.ONE)

	set_root_bone_name(index, root)
	set_end_bone_name(index, links.back())
	# O último elo não tem filho: a ponta dele segue o rumo e o tamanho do elo de cima.
	set_extend_end_bone(index, true)
	set_end_bone_direction(index, BONE_DIRECTION_FROM_PARENT)
	set_end_bone_length(index, last_rest.origin.length())
	set_radius(index, CLOTH_RADIUS)
	set_stiffness(index, STIFFNESS)
	set_drag(index, KNIGHT_DRAG if _padding > 0.0 else DRAG)
	set_drag_damping_curve(index, drag_down_the_cloth)
	set_gravity(index, KNIGHT_GRAVITY if _padding > 0.0 else GRAVITY)

	if root.begins_with(PLUME_PREFIX):
		set_drag(index, PLUME_DRAG)
		set_gravity(index, PLUME_GRAVITY)

	set_gravity_direction(index, Vector3.DOWN)


## The plane (its +Y side is where the cloth may be) facing backwards; the model looks to +Z.
func _add_front_wall() -> void:
	var skeleton: Skeleton3D = get_skeleton()
	var wall: SpringBoneCollisionPlane3D = SpringBoneCollisionPlane3D.new()
	var to_pelvis: Basis = (
		skeleton
		. get_bone_global_rest(skeleton.find_bone(&"pelvis"))
		. basis
		. orthonormalized()
		. inverse()
	)

	add_child(wall)
	wall.bone_name = &"pelvis"
	wall.position_offset = (
		to_pelvis * Vector3.BACK * (KNIGHT_WALL if _padding > 0.0 else FRONT_WALL)
	)
	wall.rotation_offset = Quaternion(to_pelvis * Basis(Vector3.RIGHT, -PI * 0.5))


## O chão sob os pés, que a barra não atravessa: na rolagem as pontas da capa saíam por baixo dele.
## Preso ao esqueleto e não a um osso (a origem dele são os pés); a face de cima já é o +Y.
func _add_floor() -> void:
	var ground: SpringBoneCollisionPlane3D = SpringBoneCollisionPlane3D.new()

	add_child(ground)

	if _padding > 0.0:
		ground.position_offset = Vector3.UP * KNIGHT_GROUND_ROOM


## Uma cápsula do corpo, do osso from até o osso to e side para o lado, que o pano não atravessa.
func _add_capsule(from: StringName, to: StringName, radius: float, side: float) -> void:
	var skeleton: Skeleton3D = get_skeleton()
	var capsule: SpringBoneCollisionCapsule3D = SpringBoneCollisionCapsule3D.new()
	var from_rest: Transform3D = skeleton.get_bone_global_rest(skeleton.find_bone(from))
	var along: Vector3 = (
		from_rest.affine_inverse() * skeleton.get_bone_global_rest(skeleton.find_bone(to)).origin
	)

	add_child(capsule)
	capsule.bone_name = from
	capsule.position_offset = along * 0.5 + from_rest.basis.inverse() * Vector3.RIGHT * side
	capsule.rotation_offset = Quaternion(Vector3.UP, along.normalized())
	capsule.radius = radius
	capsule.height = along.length() + radius * 2.0
