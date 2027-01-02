class_name BladeTrail
extends MeshInstance3D
## Rastro do corte: uma fita entre a base e a ponta da lâmina, gravada a cada quadro enquanto o
## golpe corta o ar, que afina e some sozinha. Fica fora da hierarquia da mão (top_level), no
## mundo, para a fita ficar onde a lâmina passou. Anda no tempo do jogo: na parada do golpe ela
## congela junto com o braço.

## Quanto tempo cada pedaço da fita vive (arco curto de golpe leve, ~0,26 s na referência).
const LIFE_SECONDS: float = 0.1
## Frio e claro, translúcido: aço riscando o ar, não fogo.
const COLOR: Color = Color(0.86, 0.92, 1.0, 0.3)
## A fita começa nesta parte da lâmina (da guarda à ponta): da guarda, ela varria o peito no corte
## diagonal e parecia uma placa branca colada no corpo.
const INNER_SHARE: float = 0.8
## Room for a ribbon of 0.5 s at 144 frames per second.
const MAX_SAMPLES: int = 72
## Pedaços em curva entre um quadro e o outro: num golpe rápido a 30 quadros por segundo a arma anda
## um metro de um para o outro, e a fita reta parecia uma tábua dobrada.
const CURVE_STEPS: int = 4
## Metres of the point's way a curved piece is good for: with many frames per second the samples lie
## close and need no pieces between them, so the ribbon costs the same at any frame rate.
const CURVE_PIECE: float = 0.12
## Over this much of its way (m) a ribbon with a look of its own comes to nothing at its end.
const END_FADE: float = 0.5
## A fita corre deste tempo antes do acerto até este depois (tempo do clipe).
const LEAD_SECONDS: float = 0.16
const TAIL_SECONDS: float = 0.08

## The look of this ribbon; whoever holds the blade may give it another (KnightArms, blue power).
var color: Color = COLOR
var inner_share: float = INNER_SHARE
var life_seconds: float = LIFE_SECONDS
## The inner edge is see-through: a ribbon as wide as the blade does not look like a plate.
var is_soft_inside: bool = false
## The colour the ribbon turns to as it ages; see-through (the default) keeps `color` to the end.
var aged_color: Color = Color.TRANSPARENT
## The share of the ribbon, from its oldest end, that grows from nothing to its full width: a
## crescent. At 0 the ribbon starts with the whole blade.
var taper: float = 0.0
## How far past the point the ribbon goes, in widths of its own (0 = up to the point).
var overreach: float = 0.0
## Thin arcs beside the ribbon, each (from, to, strength): from its inner edge (0) to the point (1),
## or past it. They fade later than the ribbon, and what is left of a great cut is its lines.
var echoes: Array[Vector3] = []
## The blow that landed holds the arm (HitFreeze) and the ribbon with it: it takes no place and
## grows no older.
var waits: bool = false
## How long after start_cut this blade is on its way, when another one strikes before it (s).
var lag_seconds: float = 0.0

var _base: Node3D
var _tip: Node3D
var _is_cutting: bool = false
var _seconds_to_start: float = 0.0
## Cada amostra: base, ponta e idade em segundos.
var _bases: PackedVector3Array = []
var _tips: PackedVector3Array = []
var _ages: PackedFloat32Array = []
## What is drawn, laid again each time (_lay_places).
var _place_bases: PackedVector3Array = []
var _place_tips: PackedVector3Array = []
var _place_freshness: PackedFloat32Array = []
## How far behind the blade each is, along the way of the point (m). Only for a look of its own.
var _place_ways: PackedFloat32Array = []
var _strip: ImmediateMesh = ImmediateMesh.new()
var _material: StandardMaterial3D = StandardMaterial3D.new()
var _skin: Material
var _narrows: bool = false


## O golpe de agora é um corte de espada perto do acerto: a lâmina risca o ar.
static func is_cutting(fighter: UnarmedFighter) -> bool:
	var strike_seconds: float = UnarmedFighter.STRIKE_SECONDS_BY_MOVE[fighter.current_move()]
	var from_strike: float = fighter.move_seconds() - strike_seconds
	var is_slashing: bool = (
		fighter.is_attacking() and UnarmedFighter.BLADES_BY_ATTACK.has(fighter.current_attack())
	)

	var lead: float = FlowClips.lead_of(fighter.animation_of(fighter.current_move()))

	return is_slashing and from_strike >= -lead and from_strike <= TAIL_SECONDS


func _init() -> void:
	top_level = true
	mesh = _strip
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_material.vertex_color_use_as_albedo = true


## Segue a lâmina entre os marcadores base e tip da arma.
func _enter_tree() -> void:
	RenderingServer.frame_pre_draw.connect(_catch_up)


func _exit_tree() -> void:
	RenderingServer.frame_pre_draw.disconnect(_catch_up)


## Just before the frame is drawn, after the skeleton moved the hand: the newest edge goes where
## the blade is drawn. Read in _process it lagged a frame behind, and in a fast cut the ribbon
## hung in the air apart from the blade (blind review, 2026-12-13).
func _catch_up() -> void:
	var last: int = _tips.size() - 1

	if (
		not _is_cutting
		or _seconds_to_start > 0.0
		or last < 0
		or not is_instance_valid(_base)
		or not is_instance_valid(_tip)
		or not _base.is_inside_tree()
		or not _tip.is_inside_tree()
	):
		return

	_bases[last] = _base.global_position.lerp(_tip.global_position, inner_share)
	_tips[last] = _tip.global_position
	_draw_strip()


func follow(base: Node3D, tip: Node3D) -> void:
	_base = base
	_tip = tip


## A ribbon of light: `glow` times brighter than white.
func shine(glow: float) -> void:
	_material.albedo_color = Color(glow, glow, glow)


## Its own look instead of the flat colour. UV is where it is on the ribbon: how far behind the
## blade (m, along the way of the point) and from its inner edge (0) to the point (1). UV2 is how
## fresh it is there (1 at the blade, 0 where the ribbon ends) and how wide it is (m).
## When it narrows it keeps the shape of the plain ribbon, closing on the point as it ages, and
## UV.x is how fresh it is there.
func look(material: Material, narrows: bool = false) -> void:
	_skin = material
	_narrows = narrows


## A bit of ribbon of that material that only stands there, for who draws it before its time.
static func sample(material: Material) -> MeshInstance3D:
	var bit: MeshInstance3D = MeshInstance3D.new()
	var strip: ImmediateMesh = ImmediateMesh.new()

	strip.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP, material)

	for corner: Vector2 in [Vector2.ZERO, Vector2.DOWN, Vector2.RIGHT, Vector2.ONE]:
		strip.surface_set_uv2(Vector2.ONE)
		strip.surface_set_color(Color.WHITE)
		strip.surface_set_uv(corner)
		strip.surface_add_vertex(Vector3(corner.x, corner.y, 0.0))

	strip.surface_end()
	bit.mesh = strip

	return bit


func start_cut() -> void:
	_is_cutting = true
	_seconds_to_start = lag_seconds
	set_process(true)


func stop_cut() -> void:
	_is_cutting = false


func is_cutting_now() -> bool:
	return _is_cutting


func is_fading() -> bool:
	return not _ages.is_empty()


## A lâmina no começo do corte de agora e neste instante: base e ponta de lá, base e ponta de cá
## (a base é a da fita, a INNER_SHARE da lâmina). Vazio fora de um corte.
func sweep() -> PackedVector3Array:
	var last: int = _tips.size() - 1

	if not _is_cutting or last < 1:
		return PackedVector3Array()

	return PackedVector3Array([_bases[0], _tips[0], _bases[last], _tips[last]])


func _process(delta: float) -> void:
	if waits:
		return

	global_transform = Transform3D.IDENTITY
	_age_samples(delta)
	_seconds_to_start -= delta

	if _is_cutting and _seconds_to_start <= 0.0:
		if (
			is_instance_valid(_base)
			and is_instance_valid(_tip)
			and _base.is_inside_tree()
			and _tip.is_inside_tree()
		):
			_bases.append(_base.global_position.lerp(_tip.global_position, inner_share))
			_tips.append(_tip.global_position)
			_ages.append(0.0)
		else:
			_base = null
			_tip = null
			_is_cutting = false

	_drop_old_samples()

	# Cutting, _catch_up draws it just before the frame, with the blade where it is by then.
	if not _is_cutting or _seconds_to_start > 0.0:
		_draw_strip()

	# Parada e já apagada: não gasta nada até o próximo corte.
	if not _is_cutting and _ages.is_empty():
		set_process(false)


func _age_samples(delta: float) -> void:
	for index in _ages.size():
		_ages[index] += delta


func _drop_old_samples() -> void:
	var excess: int = _ages.size() - MAX_SAMPLES

	while not _ages.is_empty() and (_ages[0] >= life_seconds or excess > 0):
		_bases.remove_at(0)
		_tips.remove_at(0)
		_ages.remove_at(0)
		excess -= 1


## A ponta da fita mais velha some e afina para a base; a mais nova fica cheia.
func _draw_strip() -> void:
	_strip.clear_surfaces()

	if _ages.size() < 2:
		return

	_lay_places()
	_strip.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP, _material if _skin == null else _skin)

	for place in _place_tips.size():
		_add_edge(place)

	_strip.surface_end()

	for echo in echoes:
		_strip.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP, _material)

		for place in _place_tips.size():
			_add_echo_edge(place, echo)

		_strip.surface_end()


## The places of the ribbon from the oldest to the newest, once for it and for its arcs: the samples
## and, on a curve, as many between two of them as the way of the point asks for.
func _lay_places() -> void:
	var last: int = _ages.size() - 1
	var way: float
	var pieces: int

	_place_bases.clear()
	_place_tips.clear()
	_place_freshness.clear()

	for index in last:
		way = _tips[index].distance_to(_tips[index + 1])
		pieces = clampi(ceili(way / CURVE_PIECE), 1, CURVE_STEPS)

		for step in pieces:
			_lay_place(index, float(step) / pieces)

	_lay_place(last, 0.0)

	if _skin != null and not _narrows:
		_measure()


## From the blade back to the oldest place. The ribbon ends in nothing even where it stood still.
func _measure() -> void:
	var last: int = _place_tips.size() - 1

	_place_ways.resize(last + 1)
	_place_ways[last] = 0.0

	for place in range(last - 1, -1, -1):
		_place_ways[place] = (
			_place_ways[place + 1] + _place_tips[place].distance_to(_place_tips[place + 1])
		)

	for place in last + 1:
		_place_freshness[place] = minf(
			_place_freshness[place], (_place_ways[0] - _place_ways[place]) / END_FADE
		)


## Um corte da fita, a share do caminho entre a amostra index e a seguinte, em curva.
func _lay_place(index: int, share: float) -> void:
	var last: int = _ages.size() - 1
	var age: float = lerpf(_ages[index], _ages[mini(index + 1, last)], share)
	var grown: float = 1.0 if taper == 0.0 else (index + share) / (last * taper)

	_place_bases.append(_on_curve(_bases, index, share))
	_place_tips.append(_on_curve(_tips, index, share))
	_place_freshness.append((1.0 - age / life_seconds) * minf(grown, 1.0))


func _add_edge(place: int) -> void:
	var freshness: float = _place_freshness[place]
	var faded: Color = Color(_aged(freshness), color.a * freshness * freshness)
	var base: Vector3 = _place_bases[place]
	var tip: Vector3 = _place_tips[place] + (_place_tips[place] - base) * overreach
	var is_whole: bool = _skin != null and not _narrows
	var way: float = _place_ways[place] if is_whole else freshness

	if _skin != null:
		_strip.surface_set_uv2(Vector2(freshness, base.distance_to(tip)))

	_strip.surface_set_color(Color(faded, 0.0) if is_soft_inside else faded)
	_strip.surface_set_uv(Vector2(way, 0.0))
	_strip.surface_add_vertex(tip.lerp(base, 1.0 if is_whole else freshness))
	_strip.surface_set_color(faded)
	_strip.surface_set_uv(Vector2(way, 1.0))
	_strip.surface_add_vertex(tip)


## The same place on one of the thin arcs: it narrows to its middle and fades in a straight line.
func _add_echo_edge(place: int, echo: Vector3) -> void:
	var freshness: float = _place_freshness[place]
	var base: Vector3 = _place_bases[place]
	var tip: Vector3 = _place_tips[place]
	var middle: float = (echo.x + echo.y) * 0.5

	_strip.surface_set_color(Color(_aged(freshness), color.a * freshness * echo.z))
	_strip.surface_add_vertex(base.lerp(tip, lerpf(middle, echo.x, freshness)))
	_strip.surface_add_vertex(base.lerp(tip, lerpf(middle, echo.y, freshness)))


func _aged(freshness: float) -> Color:
	return color if aged_color.a == 0.0 else aged_color.lerp(color, pow(freshness, 3.0))


static func _on_curve(points: PackedVector3Array, index: int, share: float) -> Vector3:
	var last: int = points.size() - 1
	var next: int = mini(index + 1, last)

	return points[index].cubic_interpolate(
		points[next], points[maxi(index - 1, 0)], points[mini(index + 2, last)], share
	)
