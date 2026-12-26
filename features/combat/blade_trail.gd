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
const MAX_SAMPLES: int = 24
## Pedaços em curva entre um quadro e o outro: num golpe rápido a 30 quadros por segundo a arma anda
## um metro de um para o outro, e a fita reta parecia uma tábua dobrada.
const CURVE_STEPS: int = 4
## A fita corre deste tempo antes do acerto até este depois (tempo do clipe).
const LEAD_SECONDS: float = 0.16
const TAIL_SECONDS: float = 0.08

## The look of this ribbon; whoever holds the blade may give it another (KnightArms, blue power).
var color: Color = COLOR
var inner_share: float = INNER_SHARE
var life_seconds: float = LIFE_SECONDS
## The inner edge is see-through: a ribbon as wide as the blade does not look like a plate.
var is_soft_inside: bool = false

var _base: Node3D
var _tip: Node3D
var _is_cutting: bool = false
## Cada amostra: base, ponta e idade em segundos.
var _bases: PackedVector3Array = []
var _tips: PackedVector3Array = []
var _ages: PackedFloat32Array = []
var _strip: ImmediateMesh = ImmediateMesh.new()
var _material: StandardMaterial3D = StandardMaterial3D.new()


## O golpe de agora é um corte de espada perto do acerto: a lâmina risca o ar.
static func is_cutting(fighter: UnarmedFighter) -> bool:
	var strike_seconds: float = UnarmedFighter.STRIKE_SECONDS_BY_MOVE[fighter.current_move()]
	var from_strike: float = fighter.move_seconds() - strike_seconds
	var is_slashing: bool = (
		fighter.is_attacking() and UnarmedFighter.BLADES_BY_ATTACK.has(fighter.current_attack())
	)

	return is_slashing and from_strike >= -LEAD_SECONDS and from_strike <= TAIL_SECONDS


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


func start_cut() -> void:
	_is_cutting = true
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
	global_transform = Transform3D.IDENTITY
	_age_samples(delta)

	if _is_cutting:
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

	_strip.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP, _material)

	for index in _ages.size() - 1:
		for step in CURVE_STEPS:
			_add_edge(index, float(step) / CURVE_STEPS)

	_add_edge(_ages.size() - 1, 0.0)
	_strip.surface_end()


## Um corte da fita, a share do caminho entre a amostra index e a seguinte, em curva.
func _add_edge(index: int, share: float) -> void:
	var next: int = mini(index + 1, _ages.size() - 1)
	var freshness: float = 1.0 - lerpf(_ages[index], _ages[next], share) / life_seconds
	var faded: Color = Color(color, color.a * freshness * freshness)
	var tip: Vector3 = _on_curve(_tips, index, share)
	var narrowed_base: Vector3 = tip.lerp(_on_curve(_bases, index, share), freshness)

	_strip.surface_set_color(Color(faded, 0.0) if is_soft_inside else faded)
	_strip.surface_add_vertex(narrowed_base)
	_strip.surface_set_color(faded)
	_strip.surface_add_vertex(tip)


static func _on_curve(points: PackedVector3Array, index: int, share: float) -> Vector3:
	var last: int = points.size() - 1
	var next: int = mini(index + 1, last)

	return points[index].cubic_interpolate(
		points[next], points[maxi(index - 1, 0)], points[mini(index + 2, last)], share
	)
