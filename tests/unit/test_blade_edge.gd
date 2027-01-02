extends GutTest
## O fio da arma vai na frente do corte, como na mão de uma pessoa (pedido do dono em 2026-12-10:
## "o fio da espada tem que acompanhar o corte"). Medido antes: a mão só apontava a lâmina e
## deixava o giro em volta dela solto, e o corte horizontal de duas mãos batia de chapa (99 graus
## entre o fio e o caminho da lâmina), os de cima a 43-64 e só os diagonais perto de 25.
## O gerador (tools_src/sword_rig.py, edge_rolls) gira a mão em volta do cabo no trecho rápido.
## Os cortes da espada nos clipes dela (SwordFlow, tools_src/sword_flow.py) não eram medidos, e o
## diagonal, os que sobem e o que sai do rolamento batiam de chapa (média de 27 a 53 graus).

const CUT_CLIPS: Array[StringName] = [
	&"melee/Slash_Diagonal",
	&"melee/Slash_Horizontal",
	&"melee/Chop",
	&"melee/Smash",
	&"melee/Jump_Chop",
	&"melee/Slash_Windup",
	&"melee/Heavy_Slash",
	&"melee/Run_Slash",
	&"melee/Great_Diagonal",
	&"melee/Great_Horizontal",
	&"melee/Great_Chop",
	&"melee/Great_Smash",
	&"melee/Great_Heavy",
	&"melee/Great_Run_Slash",
	&"melee/Jump_Chop_2H",
]
## Onde o caminho da lâmina é lido, em metros a partir da pegada (o meio de uma espada).
const BLADE_MIDDLE: float = 0.45
## O corte é o trecho em volta do instante mais rápido em que a lâmina vai a pelo menos esta
## parte da velocidade máxima.
const FAST_SHARE: float = 0.5
## Graus entre o fio e o caminho da lâmina: 0 é o fio na frente, 90 a chapa, 180 as costas.
const MAX_MEAN_DEGREES: float = 15.0
const MAX_WORST_DEGREES: float = 35.0
## Nos clipes da espada o corte é o trecho rápido em volta do golpe, a até estas amostras dele: nos
## cortes curtos a lâmina vai tão depressa na armada quanto nele.
const STRIKE_SAMPLES: int = 4
## A estocada não corta com o fio.
const THRUST: FighterMoves.Move = FighterMoves.Move.DRIVING_THRUST
const THRUSTS_OF_TWO: Array[FighterMoves.Move] = [
	FighterMoves.Move.TWIN_HEAVY_THRUST, FighterMoves.Move.TWIN_ROLL_THRUST
]
## A blade is on its way this long before it passes (TwinFlow.LEADS).
const LEAD_SECONDS: float = 0.06
const KNIGHT_THRUSTS: Dictionary[StringName, int] = {&"lunging_thrust": 0, &"storm_step": 1}

var _poser: MeleePoser


func before_each() -> void:
	_poser = MeleePoser.new()
	_poser.learn_from_the_knight()
	add_child_autofree(_poser)


func test_the_edge_leads_the_cut(clip: StringName = use_parameters(CUT_CLIPS)) -> void:
	_assert_the_edge_leads(clip, _edge_off_the_cut(clip))


func test_the_edge_leads_the_cuts_of_the_sword(cut: Array = use_parameters(_sword_cuts())) -> void:
	var strike: float = MoveTimes.STRIKE_SECONDS_BY_MOVE[cut[1]]

	_assert_the_edge_leads(
		cut[0], _edge_off_the_cut(cut[0], roundi(strike / MeleePoser.SAMPLE_SECONDS))
	)


## Each blade of two weapons struck together (TwinFlow), round the moment it passes itself: in some
## of their blows one comes down after the other. A club has no edge.
func test_an_edge_leads_each_blade_of_two_weapons(
	cut: Array = use_parameters(_cuts_of_two_weapons())
) -> void:
	for slot in TwinFlow.HANDS:
		var is_main: bool = slot == ItemCatalog.Slot.MAIN_HAND
		var strike: float = (
			MoveTimes.STRIKE_SECONDS_BY_MOVE[cut[1]]
			- maxf(TwinFlow.lead_of(cut[0]) - TwinFlow.lag_of(cut[0], slot) - LEAD_SECONDS, 0.0)
		)
		var off: Array[float]

		_poser.hand = WeaponHands.MAIN_BONE if is_main else WeaponHands.OFF_BONE
		off = _edge_off_the_cut(cut[0], roundi(strike / MeleePoser.SAMPLE_SECONDS))

		# an axe has only the edge by the knuckles, and a sword or a dagger two
		if cut[2] != FighterMoves.Moveset.SMASH:
			off.assign(off.map(func(angle: float) -> float: return minf(angle, 180.0 - angle)))

		_assert_the_edge_leads(cut[0], off)


## A great sword in both hands has two edges: either of them may go ahead.
func test_an_edge_leads_the_cuts_of_a_great_sword() -> void:
	var clips: Dictionary = GreatFlow.move_clips(WeaponPoses.Hold.TWO_HAND, "espada_renegada")

	for move: FighterMoves.Move in clips:
		var strike: float = MoveTimes.STRIKE_SECONDS_BY_MOVE[move]
		var off: Array[float] = _edge_off_the_cut(
			clips[move], roundi(strike / MeleePoser.SAMPLE_SECONDS)
		)

		off.assign(off.map(func(angle: float) -> float: return minf(angle, 180.0 - angle)))
		_assert_the_edge_leads(clips[move], off)


## The blow out of a jump, with everything he can hold; an axe has one edge only.
func test_an_edge_leads_the_blow_out_of_a_jump(
	clip: StringName = use_parameters(LeapChop.every_clip())
) -> void:
	var strike: float = MoveTimes.STRIKE_SECONDS_BY_MOVE[FighterMoves.Move.SLASH_PLUNGE]
	var off: Array[float] = _edge_off_the_cut(clip, roundi(strike / MeleePoser.SAMPLE_SECONDS))

	if clip != LeapChop.HEAVY:
		off.assign(off.map(func(angle: float) -> float: return minf(angle, 180.0 - angle)))

	_assert_the_edge_leads(clip, off)


func test_the_edge_leads_the_cuts_of_the_knight() -> void:
	for blow: StringName in KnightMoves.MOVES:
		var clip: StringName = StringName("knight/" + blow)

		if not _poser.has_clip(clip):
			continue

		for index: int in KnightMoves.MOVES[blow]["strikes"].size():
			var strike: Vector4 = KnightMoves.MOVES[blow]["strikes"][index]

			# a thrust, or a strike that cuts nobody
			if KNIGHT_THRUSTS.get(blow) == index or strike.y == 0.0:
				continue

			var off: Array[float] = _edge_off_the_cut(
				clip, roundi(strike.x / MeleePoser.SAMPLE_SECONDS)
			)

			# his great sword has two edges: either of them may go ahead
			off.assign(off.map(func(angle: float) -> float: return minf(angle, 180.0 - angle)))
			_assert_the_edge_leads(clip, off)


func _assert_the_edge_leads(clip: StringName, off: Array[float]) -> void:
	var total: float = off.reduce(func(sum: float, angle: float) -> float: return sum + angle, 0.0)

	assert_lt(total / off.size(), MAX_MEAN_DEGREES, "%s: o fio não vai na frente do corte" % clip)
	assert_lt(off.max(), MAX_WORST_DEGREES, "%s: a lâmina vira de chapa no meio do corte" % clip)


## Cada corte da espada nos clipes dela: o clipe e o golpe.
func _sword_cuts() -> Array:
	var cuts: Array = []

	for hold in SwordFlow.END_BY_HOLD:
		for weapon: String in ["espada_curta", "espada_renegada"]:
			var clips: Dictionary = SwordFlow.move_clips(hold, weapon, FighterMoves.Moveset.CUT)

			for move: FighterMoves.Move in clips:
				if move != THRUST:
					cuts.append([clips[move], move])

	return cuts


## Every cut of two weapons of a kind: its clip, its move and its moveset.
func _cuts_of_two_weapons() -> Array:
	var cuts: Array = []

	for kind: FighterMoves.Moveset in [
		FighterMoves.Moveset.CUT, FighterMoves.Moveset.SMASH, FighterMoves.Moveset.STAB
	]:
		for is_long: bool in [false, true] if kind == FighterMoves.Moveset.CUT else [false]:
			var clips: Dictionary = TwinFlow.move_clips(kind, is_long)

			for move: FighterMoves.Move in clips:
				if not THRUSTS_OF_TWO.has(move):
					for clip in TwinFlow.ways_into(clips[move]):
						cuts.append([clip, move, kind])

	return cuts


## Em cada amostra do trecho rápido do clipe (em volta da amostra `strike`, quando ela é dada), os
## graus entre o fio e o caminho da lâmina.
func _edge_off_the_cut(clip: StringName, strike: int = -1) -> Array[float]:
	var points: Array[Vector3] = []
	var blades: Array[Vector3] = []
	var edges: Array[Vector3] = []
	var ways: Array[Vector3] = []
	var off: Array[float] = []
	var stretch: Vector2i

	for seconds in _poser.moments_of(clip):
		_poser.pose(clip, seconds)
		points.append(_poser.blade_point(BLADE_MIDDLE))
		blades.append(_poser.blade_direction())
		edges.append(_poser.edge_direction())

	for index in points.size():
		var travel: Vector3 = (
			points[mini(index + 1, points.size() - 1)] - points[maxi(index - 1, 0)]
		)

		ways.append(travel - blades[index] * travel.dot(blades[index]))

	stretch = _fast_stretch(ways, strike)

	for index in range(stretch.x, stretch.y + 1):
		off.append(rad_to_deg(edges[index].angle_to(ways[index])))

	return off


## Primeira e última amostra do trecho rápido em volta da mais rápida (a mais rápida perto do golpe,
## quando ele é dado).
func _fast_stretch(ways: Array[Vector3], strike: int) -> Vector2i:
	var speeds: Array = ways.map(func(way: Vector3) -> float: return way.length())
	var first: int = maxi(strike - STRIKE_SAMPLES, 0) if strike >= 0 else 0
	var near: Array = speeds.slice(first, strike + STRIKE_SAMPLES + 1) if strike >= 0 else speeds
	var fastest: float = near.max()
	var stretch: Vector2i = Vector2i.ONE * (first + near.find(fastest))

	while stretch.x > 0 and speeds[stretch.x - 1] >= fastest * FAST_SHARE:
		stretch.x -= 1

	while stretch.y < speeds.size() - 1 and speeds[stretch.y + 1] >= fastest * FAST_SHARE:
		stretch.y += 1

	return stretch
