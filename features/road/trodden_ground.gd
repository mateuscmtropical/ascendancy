class_name TroddenGround
extends Decal
## Chão batido de onde alguém para fora da estrada (acampamento, encontro, banca): terra pisada com
## palha e pegadas pintada no terreno, e o capim, as flores e as miudezas do mundo abrem espaço
## enquanto ele existe. Entra e sai com quem o pôs. Números do Claude, dono não escolheu.

const EARTH: Texture2D = preload("res://art/road/T_trodden_BaseColor.png")
const EARTH_RELIEF: Texture2D = preload("res://art/road/T_trodden_Normal.png")
## O desenho da terra passa um pouco do raio sem capim: a beira rala cobre a dos tufos baixos.
const SIZE_SHARE: float = 2.3
const DEPTH: float = 3.0
const SEEN_FROM: float = 110.0

var radius: float
## A relva e as miudezas do mundo ficam: o lugar já abriu o dele (WornYard).
var spares_grass: bool = false

## O que ele tirou das miudezas, para devolver igual.
var _area: Rect2


func _init(spot: Vector3, clear_radius: float) -> void:
	name = "Trodden"
	radius = clear_radius
	position = spot
	# Cada lugar com o seu desenho.
	rotation.y = spot.x * 1.7 + spot.z
	size = Vector3(radius * SIZE_SHARE, DEPTH, radius * SIZE_SHARE)
	texture_albedo = EARTH
	texture_normal = EARTH_RELIEF
	cull_mask = 1
	# Pinta o chão, não o corpo de quem está em pé nele.
	normal_fade = 0.55
	upper_fade = 0.6
	lower_fade = 0.6
	distance_fade_enabled = true
	distance_fade_begin = SEEN_FROM
	distance_fade_length = 30.0


func _enter_tree() -> void:
	var middle: Vector2 = Vector2(global_position.x, global_position.z)

	if spares_grass:
		return

	_area = Rect2(middle - Vector2.ONE * radius, Vector2.ONE * radius * 2.0)
	for grass: WildsGrass in get_tree().get_nodes_in_group(WildsGrass.GROUP):
		grass.treads.add(get_instance_id(), global_position, radius)

	get_tree().call_group(WildsNearClutter.GROUP, &"exclude_scar", _area)


func _exit_tree() -> void:
	if spares_grass:
		return

	for grass: WildsGrass in get_tree().get_nodes_in_group(WildsGrass.GROUP):
		grass.treads.remove(get_instance_id())

	get_tree().call_group(WildsNearClutter.GROUP, &"restore_scar", _area)
