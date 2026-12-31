class_name BlowRibbons
extends RefCounted
## O risco no ar dos golpes dos bichos e dos chefes (BladeTrail, o mesmo do herói e do cavaleiro):
## da lâmina de quem tem arma, das garras, da cauda, das presas, do pé que chuta e do braço de
## lodo. Mostra de onde o golpe veio e até onde foi, que num combate rápido o olho não acha
## sozinho. Só nasce no primeiro golpe de cada bicho. Referências: os riscos das armas dos inimigos
## em Genshin Impact, Devil May Cry 5 e Elden Ring. Números do Claude.

const WEAPON: StringName = &"weapon"
const ARMS: StringName = &"arms"
const CLAWS: StringName = &"claws"
const TAIL: StringName = &"tail"
const TUSKS: StringName = &"tusks"
const FEET: StringName = &"feet"
const NONE: StringName = &""

## Com que parte do corpo é o golpe; o que não está aqui é com a arma, se ele tem uma.
const EDGE_BY_MOVE: Dictionary[StringName, StringName] = {
	&"rake": CLAWS,
	&"pounce": CLAWS,
	&"tail_whirl": TAIL,
	&"quick_hook": TUSKS,
	&"side_swipe": TUSKS,
	&"tusk_toss": TUSKS,
	&"long_charge": TUSKS,
	&"wheel_charge": TUSKS,
	&"stampede": TUSKS,
	&"charge": TUSKS,
	&"slap": ARMS,
	&"both_fists": ARMS,
	&"arm_jab": ARMS,
	&"clap": ARMS,
	&"tendril_lash": ARMS,
	&"bog_hammer": ARMS,
	&"kick": FEET,
	&"side_kick": FEET,
	&"round_house": FEET,
	&"stock_kick": FEET,
	&"heel_spin": FEET,
	&"shield_bash": NONE,
	&"shield_charge": NONE,
	&"buckler_punch": NONE,
	&"rim_punch": NONE,
	&"dust_kick": FEET,
	&"powder_throw": NONE,
	&"keg_toss": NONE,
	&"cleaver_hurl": NONE,
	&"king_roar": NONE,
	&"chain_haul": NONE,
	&"cave_in": NONE,
	&"bow_whack": NONE,
	&"arrow_stab": NONE,
}
## E o que a armadura viva usa em cada acerto (ArmorIron, a chave with do repertório): o pé que
## chuta risca, a face do escudo não. A arma segue o golpe.
const EDGE_BY_IRON: Dictionary[StringName, StringName] = {
	ArmorIron.FOOT: FEET,
	ArmorIron.FACE: NONE,
}
const COLORS: Dictionary[StringName, Color] = {
	WEAPON: Color(0.9, 0.94, 1.0, 0.45),
	ARMS: Color(0.5, 0.95, 0.4, 0.35),
	CLAWS: Color(0.96, 0.96, 1.0, 0.6),
	TAIL: Color(0.9, 0.92, 1.0, 0.35),
	TUSKS: Color(1.0, 0.95, 0.85, 0.5),
	FEET: Color(1.0, 0.94, 0.82, 0.3),
}
## A fita da arma toma este tanto da lâmina, da ponta para dentro, e some para dentro.
const INNER_SHARE: float = 0.4
const LIFE_SECONDS: float = 0.15
## De quanto antes de cada acerto até quanto depois ela corre, em segundos do golpe.
const SPAN: Vector2 = Vector2(0.14, 0.1)
## Onde cada coisa fica com o corpo em repouso, no espaço do modelo: [osso, dentro, ponta].
const WOLF_EDGES: Dictionary[StringName, Array] = {
	CLAWS:
	[
		["forefoot.L", Vector3(0.082, 0.032, 0.339), Vector3(0.082, 0.014, 0.369)],
		["forefoot.L", Vector3(0.108, 0.032, 0.348), Vector3(0.108, 0.014, 0.378)],
		["forefoot.L", Vector3(0.134, 0.032, 0.339), Vector3(0.134, 0.014, 0.369)],
		["forefoot.R", Vector3(-0.082, 0.032, 0.339), Vector3(-0.082, 0.014, 0.369)],
		["forefoot.R", Vector3(-0.108, 0.032, 0.348), Vector3(-0.108, 0.014, 0.378)],
		["forefoot.R", Vector3(-0.134, 0.032, 0.339), Vector3(-0.134, 0.014, 0.369)],
	],
	TAIL: [["tail_end", Vector3(0.0, 0.29, -0.59), Vector3(0.0, 0.13, -0.68)]],
}
const BOAR_EDGES: Dictionary[StringName, Array] = {
	TUSKS:
	[
		["head", Vector3(0.12, 0.38, 0.62), Vector3(0.14, 0.44, 0.7)],
		["head", Vector3(-0.1, 0.38, 0.62), Vector3(-0.12, 0.44, 0.7)],
	],
}
const SLIME_EDGES: Dictionary[StringName, Array] = {
	ARMS:
	[
		["forearm.L", Vector3(0.38, 0.66, 0.0), Vector3(0.49, 0.62, 0.0)],
		["forearm.R", Vector3(-0.38, 0.66, 0.0), Vector3(-0.49, 0.62, 0.0)],
	],
}
const HERO_FEET: Array[String] = ["foot_l", "foot_r"]
## Da canela à ponta do pé de quem tem o esqueleto do herói, no quadro do osso do pé.
const FOOT_REACH: float = 0.2

var _body: CreatureBody
var _color: Color
var _edges: Dictionary[StringName, Array] = {}
var _running: StringName = NONE


## tint, a cor do chefe; transparente, a de cada coisa (COLORS).
func _init(body: CreatureBody, tint: Color = Color.TRANSPARENT) -> void:
	_body = body
	_color = tint


## O golpe move corta o ar agora (is_cutting) ou não; iron, com o que é este acerto dele.
func cut(is_cutting: bool, move: StringName, iron: StringName = ArmorIron.MAIN) -> void:
	var edge: StringName = NONE

	if is_cutting:
		edge = EDGE_BY_IRON.get(iron, EDGE_BY_MOVE.get(move, WEAPON))

	if edge == _running:
		return

	for trail: BladeTrail in _trails(_running):
		trail.stop_cut()

	for trail: BladeTrail in _trails(edge):
		trail.start_cut()

	_running = edge


func _trails(edge: StringName) -> Array:
	if edge == NONE or not _body.has_model():
		return []

	if not _edges.has(edge):
		_edges[edge] = _pairs(edge).map(_ribbon.bind(edge))

	return _edges[edge]


func _ribbon(pair: Array, edge: StringName) -> BladeTrail:
	var trail: BladeTrail
	var color: Color = COLORS[edge]
	var worn: LivingArmorModel = _body._model as LivingArmorModel

	# A armadura viva risca com o fogo dela.
	if worn != null:
		trail = SoulEdge.of_color(ArmorStrikes.tint_of(worn.role))
		_body.add_child(trail)
		trail.follow(pair[0], pair[1])

		return trail

	trail = BladeTrail.new()
	trail.color = color if _color.a <= 0.0 else Color(_color, maxf(_color.a, color.a))
	trail.inner_share = INNER_SHARE if edge == WEAPON else 0.0
	trail.life_seconds = LIFE_SECONDS
	trail.is_soft_inside = edge != CLAWS
	_body.add_child(trail)
	trail.follow(pair[0], pair[1])

	return trail


## Os pares [dentro, ponta] dos fios desta parte do corpo.
func _pairs(edge: StringName) -> Array:
	var skeleton: Skeleton3D = _skeleton()

	if skeleton == null:
		return []

	if edge == WEAPON:
		return _blades(skeleton)

	if edge == FEET:
		return _feet(skeleton)

	for table: Dictionary in [WOLF_EDGES, BOAR_EDGES, SLIME_EDGES]:
		if table.has(edge) and skeleton.find_bone(table[edge][0][0]) >= 0:
			return table[edge].map(
				func(line: Array) -> Array:
					return [_pin(skeleton, line[0], line[1]), _pin(skeleton, line[0], line[2])]
			)

	return []


func _skeleton() -> Skeleton3D:
	var found: Array[Node] = _body._model.find_children("*", "Skeleton3D", true, false)

	return null if found.is_empty() else found[0]


## As armas com marcas de fio (as do herói) e, sem elas, a cimitarra do goblin, que é da malha
## dele, ou o que o chefe goblin leva no lugar dela.
func _blades(skeleton: Skeleton3D) -> Array:
	var tip: Vector3 = BossTrappings.GOBLIN_BLADE[1]
	var marked: Array = []

	for end in _body._model.find_children(WeaponHands.BLADE_TIP_MARKER, "Node3D", true, false):
		var start: Node = end.get_parent().find_child(WeaponHands.BLADE_BASE_MARKER, true, false)

		if start != null:
			var tine: Node = end.get_node_or_null(^"trident_tip")

			marked.append([start, tine if tine != null else end])

	if not marked.is_empty():
		return marked

	if skeleton.find_bone(PoseClips.GOBLIN["weapon"][2]) < 0:
		return []

	if _body is BossBody:
		tip = (_body as BossBody).weapon_tip(tip)

	return [
		[
			_pin(skeleton, PoseClips.GOBLIN["weapon"][2], PoseClips.GOBLIN["grip"]),
			_pin(skeleton, PoseClips.GOBLIN["weapon"][2], tip)
		]
	]


static func _feet(skeleton: Skeleton3D) -> Array:
	var pairs: Array = []

	for foot in HERO_FEET:
		var bone: int = skeleton.find_bone(foot)
		var ankle: Vector3

		if bone < 0:
			continue

		ankle = skeleton.get_bone_global_rest(bone).origin
		pairs.append(
			[
				_pin(skeleton, foot, ankle),
				_pin(skeleton, foot, ankle + Vector3(0.0, -ankle.y * 0.6, FOOT_REACH))
			]
		)

	return pairs


## Um ponto preso ao osso, dado onde ele fica com o corpo em repouso.
static func _pin(skeleton: Skeleton3D, bone: String, at: Vector3) -> Node3D:
	var holder: BoneAttachment3D = BoneAttachment3D.new()
	var pin: Node3D = Node3D.new()

	holder.bone_name = bone
	skeleton.add_child(holder)
	holder.add_child(pin)
	pin.position = skeleton.get_bone_global_rest(skeleton.find_bone(bone)).affine_inverse() * at

	return pin
