extends BladeTrail
## O metal desenha o arco. A ponta deixa um fio luminoso mais curto, visível
## mesmo na estocada em que a lâmina inteira passa na mesma linha.
const LimbRibbon = preload("res://features/player/limb_ribbon.gd")
const GOLD := Color(1.0, 0.43, 0.09)
const ICE := Color(0.12, 0.56, 1.0)
const EDGE: Array[Vector3] = [Vector3(1.22, 1.27, 0.62)]

var glint: LimbRibbon
var _special := false


func prepare(
	model: CharacterModel, weapon: WieldedWeapon, off: bool, strong: bool, thrust: bool
) -> void:
	_special = weapon.moveset != FighterMoves.Moveset.CUT and not weapon.is_tidewake
	if not _special:
		return

	# Sem faixa unindo a recuperação da arma ao próximo ataque.
	_bases.clear()
	_tips.clear()
	_ages.clear()
	if glint == null:
		glint = LimbRibbon.new()
		glint.model = model
		glint.clearance = 0.08
		glint.taper = 0.68
		glint.shine(1.9)
		add_child(glint)

	var dagger := weapon.moveset == FighterMoves.Moveset.STAB
	var spear := weapon.moveset == FighterMoves.Moveset.THRUST
	var cold := spear or (dagger and off)
	aged_color = ICE if cold else GOLD
	color = Color(0.78, 0.95, 1, 0.57) if cold else Color(1, 0.93, 0.73, 0.57)
	taper = 0.62
	overreach = 0.0
	echoes = []
	shine(1.65 if strong else 1.32)
	if dagger:
		inner_share = 0.28 if thrust else 0.13
		life_seconds = 0.17 if strong else 0.135
		overreach = 0.12
		if not thrust:
			echoes = EDGE
	elif spear:
		inner_share = 0.64
		life_seconds = 0.16
	else:
		inner_share = 0.48 if weapon.is_blunt else 0.23
		life_seconds = 0.18 if weapon.is_blunt else 0.23
		if weapon.is_blunt:
			aged_color = Color(0.62, 0.34, 0.19)
			color.a = 0.36
		elif strong:
			echoes = EDGE

	glint.life_seconds = life_seconds * 0.77
	glint.aged_color = aged_color
	glint.color = Color(color.lightened(0.6), 0.78 if strong else 0.58)
	glint.width = 0.062 if thrust else 0.033
	if strong:
		glint.width *= 1.35
	glint.follow(_tip, _tip)
	glint.start_cut()


func stop_cut() -> void:
	super()
	if glint != null:
		glint.stop_cut()


func follow(base: Node3D, tip: Node3D) -> void:
	if _special:
		stop_cut()
		_bases.clear()
		_tips.clear()
		_ages.clear()
		_strip.clear_surfaces()
		_special = false
	super(base, tip)
