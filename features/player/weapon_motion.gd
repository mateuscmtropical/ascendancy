extends RefCounted
## Acentos sobre os clipes de arma do herói. Eixos do corpo como em StrikeShape.
## Os braços saem da linha do golpe na preparação e voltam a ela antes do contato.
## O quadril muda de apoio antes de Footwork resolver os pés.

# gdlint: disable=constant-name
const Move = FighterMoves.Move
const Moveset = FighterMoves.Moveset
const Attack = UnarmedFighter.Attack
# gdlint: enable=constant-name

## Do grip_main ao blade_tip dos dois modelos de cada família, em metros.
const SPEAR_LENGTH := 1.28
const DAGGER_LENGTH := 0.335

var trunk: Vector3
var hips: Vector3
var right: Vector3
var left: Vector3

var _height: float
var _guide: float
var _length: float
var _is_left: bool
var _hips: Vector3
var _right: Vector3
var _left: Vector3


func follow(fighter: UnarmedFighter, is_cut: bool) -> bool:
	_guide = 0.0
	hips = Vector3.ZERO
	right = Vector3.ZERO
	left = Vector3.ZERO
	trunk = Vector3.ZERO
	if fighter.is_attacking() and fighter.current_attack() == Attack.BASH:
		_buckler(fighter.current_move(), fighter.move_seconds())
		return true
	if not is_cut or TidewakeMove.applies(fighter):
		return false

	var attack := fighter.current_attack()
	var weapon := fighter._weapon_of(attack)
	if weapon.moveset == Moveset.CUT:
		return false

	var move := fighter.current_move()
	var strike: float = MoveTimes.STRIKE_SECONDS_BY_MOVE[move]
	var now := fighter.move_seconds()
	var after := now - strike
	# Uma carga longa já se arma no início, mas só dispara no fim do clipe.
	var wind := smoothstep(0.0, minf(strike * 0.52, 0.32), now)
	var release := smoothstep(-minf(strike * 0.48, 0.18), -0.028, after)
	var load := wind * (1.0 - release)
	var rest := minf(ComboRhythm.link_seconds(move) - strike, 0.32)
	# A maça permanece baixa antes de voltar. O machado já começa a subir pelo lado.
	var dwell := 0.12 if weapon.moveset == Moveset.CLUB else 0.28
	if weapon.moveset == Moveset.SMASH:
		dwell = 0.54 if weapon.is_blunt else 0.16
	var hit := release * (1.0 - smoothstep(rest * dwell, rest, after))
	var through := smoothstep(0.0, rest * 0.4, after) * hit
	var twin := attack == Attack.TWIN
	if move == Move.SLASH_PLUNGE:
		# Só a aterrissagem. Amortece o peso sem deslocar a ponta para o lado.
		hips = Vector3.DOWN * hit * (0.08 if weapon.is_blunt else 0.04)
		trunk.x = hit * 0.16
		return true
	match weapon.moveset:
		Moveset.STAB:
			_dagger(move, load, hit, through, twin)
		Moveset.THRUST:
			_spear(move, load, hit, through, twin)
		_:
			_swing(move, load, hit, through, weapon, twin)

	if FighterMoves.HEAVY_MOVES.has(move):
		_charge(weapon, now / strike, load)
	elif FighterMoves.RUNNING_MOVES.has(move):
		trunk.x += 0.115 * load
		hips.z = maxf(hips.z, 0.0)
	var stab := weapon.moveset == Moveset.STAB and move not in [Move.SLICE, Move.SLASH_HORIZONTAL]
	if not twin and not fighter.is_two_handed and (weapon.moveset == Moveset.THRUST or stab):
		_guide = smoothstep(-0.125, -0.01, after) * (1.0 - smoothstep(0.04, rest, after))
		_is_left = attack == Attack.OFF_SLASH
		_length = SPEAR_LENGTH if weapon.moveset == Moveset.THRUST else DAGGER_LENGTH
		_height = 1.02
		if weapon.moveset == Moveset.THRUST:
			# Saída da cintura, resposta mais alta, avanço comprido por baixo.
			if move == Move.STAB_QUICK:
				_height = 1.24
			elif move != Move.THRUST:
				_height = 0.87
	if fighter.is_two_handed:
		if weapon.moveset == Moveset.THRUST:
			trunk.x -= (0.265 if move == Move.GREAT_STAB else 0.185) * hit
		# Um cabo só. As mãos giram juntas com o peito.
		right = Vector3.ZERO
		left = Vector3.ZERO
	elif attack == Attack.OFF_SLASH:
		trunk *= Vector3(1, -1, -1)
		hips.x = -hips.x
		left = right * Vector3(1, -1, -1)
		right = Vector3.ZERO
	return true


## Crucible, 40,8–42,6 s. Encolhe atrás do escudo, empurra com a perna de
## trás e estende. As duas mãos permanecem solidárias ao escudo do clipe.
func _buckler(move: Move, now: float) -> void:
	var strike: float = MoveTimes.STRIKE_SECONDS_BY_MOVE[move]
	var heavy := move == Move.BASH_HEAVY
	var side := -1.0 if move == Move.BASH_2 else 1.0
	var settle := ComboRhythm.link_seconds(move) - strike
	var release := smoothstep(-minf(0.18, strike * 0.55), 0.0, now - strike)
	var brace := smoothstep(0.0, strike * 0.44, now) * (1.0 - release)
	var drive := release * (1.0 - smoothstep(0.15 * settle, settle, now - strike))
	var lift := smoothstep(0.0, settle * 0.58, now - strike) * drive
	hips = Vector3(-0.038 * side, -0.055, -0.04) * brace
	hips += Vector3(0.026 * side, -0.018, 0.046) * drive
	trunk = Vector3(0.13, -0.15 * side, -0.1 * side) * brace
	trunk += Vector3(0.065, 0.08 * side, 0.04 * side) * drive
	if heavy:
		# A carga espera baixa. O clipe já faz a descida da borda no contato.
		hips.y -= 0.052 * smoothstep(0.28, 0.8, now) * brace
		hips.z += 0.048 * drive
		trunk.x -= 0.21 * lift
	else:
		hips.y += lift * (0.065 if move == Move.BASH_2 else 0.032)
		trunk.x -= 0.18 * lift


## Antes do golpe segurado, a arma troca de apoio. O braço direito prepara
## a linha da lança de Messmer (19,3–20,8 s), o machado sobe do lado (73–75 s)
## e a maça demora embaixo antes de ir ao ombro (59,3–63,3 s).
func _charge(weapon: WieldedWeapon, phase: float, load: float) -> void:
	var gather := smoothstep(0.22, 0.73, phase)
	var lift := (gather * 2.0 - 1.0) * load
	hips.y -= 0.028 * load
	trunk.y *= 1.25
	match weapon.moveset:
		Moveset.THRUST:
			trunk.z += 0.18 * lift
			hips.z -= 0.06 * gather * load
			right.x -= 0.25 * lift
		Moveset.STAB:
			hips.x += 0.055 * lift
			trunk.y += 0.21 * lift
			right.y -= 0.18 * gather * load
			if not left.is_zero_approx():
				left.y += 0.18 * gather * load
		_:
			if weapon.is_blunt:
				trunk.x -= 0.22 * lift
				hips.y -= 0.043 * (1.0 - gather) * load
			else:
				trunk.y -= 0.25 * lift
				trunk.z -= 0.17 * lift
				hips.x -= 0.05 * lift


## Adagas duplas, 32–34 s. Fecha subindo, abre no contragiro, entra por baixo.
## A direita passa por cima da esquerda na tesoura, como no clipe de base.
func _dagger(move: Move, load: float, hit: float, through: float, twin: bool) -> void:
	match move:
		Move.TWIN_SCISSOR:
			trunk = Vector3(0.24, -0.32, -0.16) * load + Vector3(-0.06, 0.15, 0.11) * hit
			hips = Vector3(-0.05, -0.085, -0.02) * load + Vector3(0.035, -0.01, 0.04) * hit
			right = Vector3(-0.25, -0.2, 0.0) * load + Vector3(-0.22, 0.14, 0) * through
			left = Vector3(0.18, 0.12, 0) * load + Vector3(0.22, -0.16, 0) * through
		Move.TWIN_OPEN:
			trunk = Vector3(0.11, 0.23, 0.15) * load + Vector3(-0.12, -0.22, -0.14) * hit
			hips = Vector3(0.04, -0.045, 0) * load + Vector3(-0.04, 0, 0) * hit
			right = Vector3(-0.15, 0.08, 0) * load + Vector3(0.26, -0.12, 0) * through
			left = Vector3(0.12, -0.06, 0) * load + Vector3(-0.30, 0.14, 0) * through
		Move.SLICE, Move.SLASH_HORIZONTAL:
			var side := 1.0 if move == Move.SLICE else -1.0
			trunk = Vector3(0.16, -0.34 * side, -0.16 * side) * load
			trunk += Vector3(-0.04, 0.23 * side, 0.12 * side) * hit
			hips = Vector3(-0.045 * side, -0.06, 0) * load + Vector3(0.04 * side, 0, 0) * hit
			right = Vector3(0.18, -0.22, 0) * side * (load - through)
		_:
			var quick := move == Move.STAB_QUICK
			var deep := move not in [Move.THRUST, Move.STAB_QUICK]
			var side := -1.0 if quick else 1.0
			trunk = Vector3(0.12, -0.28 * side, -0.19 * side) * load
			trunk += Vector3(0.18 if deep else 0.09, 0.08 * side, 0.08 * side) * hit
			hips = Vector3(-0.032 * side, -0.065, -0.035) * load
			hips += Vector3(0.0, -0.045 if deep else 0.0, 0.075 if deep else 0.035) * hit
			right = Vector3(0.23 * side, -0.18, 0) * load + Vector3(-0.12, -0.08, 0) * through
			if twin:
				left = Vector3(-0.17, 0.14, 0) * load + Vector3(0.13, 0.13, 0) * through


## Messmer, 1,3–4,4 s e 17,5–18,5 s. Siluria, 49–56 s. A segunda sai de cima, a longa
## recolhe o quadril e transfere o peso todo antes de recuperar a haste.
func _spear(move: Move, load: float, hit: float, through: float, twin: bool) -> void:
	var high := move in [Move.STAB_QUICK, Move.GREAT_STAB, Move.TWIN_JAB]
	var long := not high and move not in [Move.THRUST, Move.GREAT_THRUST, Move.TWIN_THRUST]
	var side := -1.0 if high else 1.0
	trunk = Vector3(-0.17 if high else 0.09, -0.28 * side, 0.13 * side) * load
	trunk += Vector3(0.115 if long else 0.045, 0, -0.035 * side) * hit
	hips = Vector3(0.025 * side, -0.04, -0.085 if long else -0.045) * load
	hips += Vector3(0, -0.06 if long else -0.02, 0.095 if long else 0.045) * hit
	right = Vector3(0.15 * side, -0.08, 0) * load - Vector3(0.07 * side, 0, 0) * through
	if twin:
		left = Vector3(-0.09 * side, 0.12, 0) * load
		# No segundo toque só a direita avança. A esquerda já começa a
		# recolher e sobe para fora, liberando a linha da estocada longa.
		if high:
			left += Vector3(-0.22, 0.18, 0) * through
		elif long:
			trunk.x -= 0.08 * hit
	else:
		trunk.y -= 0.14 * side * through
		hips.z -= 0.065 * through


## Godfrey, 18–26 s e troll, 23–32 s. O gume acompanha o arco, a cabeça
## pesada afunda no fim e rebate um pouco antes da volta à guarda.
func _swing(
	move: Move, load: float, hit: float, through: float, weapon: WieldedWeapon, twin: bool
) -> void:
	var rise := move in [Move.SLASH_RISING, Move.GREAT_RISING]
	var side := -1.0 if BlowFlourish.RIGHTWARD.has(move) else 1.0
	var drop := (
		move
		in [
			Move.SLASH_CHOP,
			Move.SLASH_CHOP_HIGH,
			Move.SLASH_SMASH,
			Move.SMASH_HEAVY,
			Move.GREAT_CHOP,
			Move.GREAT_CHOP_HIGH,
			Move.GREAT_SMASH,
			Move.GREAT_HEAVY,
			Move.TWIN_SMASH,
			Move.TWIN_HEAVY_SMASH
		]
	)
	if weapon.moveset == Moveset.CLUB:
		_club(move, load, hit, through, drop, twin)
		return
	var sink := 0.085 if weapon.is_blunt else 0.045
	var axe := not weapon.is_blunt
	var finish := move in [Move.SLASH_CHOP_HIGH, Move.GREAT_CHOP_HIGH]
	# A cabeça da maça levanta depois do impacto. O gume sai em diagonal.
	# Invertemos o ombro para o segundo golpe de cima do mesmo combo.
	if drop:
		trunk = Vector3(-0.22, -0.19, -0.09) * load + Vector3(0.19, 0.07, 0.04) * hit
		trunk.x += through * (0.16 if weapon.is_blunt else 0.08)
		hips = Vector3(0, 0, -0.045) * load + Vector3(0, -sink, 0.035) * hit
		right.x = -0.15 * load
		if axe:
			var lead := -1.0 if finish else 1.0
			trunk.y = lead * (-0.33 * load + 0.20 * through)
			trunk.z = lead * (-0.16 * load + 0.11 * hit)
			hips.x = lead * (0.05 * through - 0.045 * load)
			right.y = lead * (0.20 * through - 0.16 * load)
		else:
			trunk.y *= 0.4
			right.x += 0.06 * through
			if finish:
				trunk.x -= 0.12 * load
				hips.z -= 0.045 * load
	elif rise:
		trunk = Vector3(0.24, -0.27, -0.17) * load + Vector3(-0.11, 0.18, 0.1) * hit
		hips = Vector3(-0.05, -sink, 0) * load + Vector3(0.025, 0, 0.025) * hit
		right.x = 0.13 * load - 0.17 * through
		if axe:
			trunk.y += 0.22 * through
			hips.x += 0.045 * through
		else:
			trunk.x += 0.15 * load
			hips.z -= 0.055 * load
	else:
		trunk = Vector3(0.09, -0.35 * side, -0.13 * side) * load
		trunk += Vector3(0.05, 0.2 * side, 0.12 * side) * hit
		hips = Vector3(0.065 * side * (hit - load), -sink * hit, 0.025 * hit)
		right = Vector3(-0.1, -0.16 * side, 0) * (load - through)
		if axe:
			trunk.y += 0.20 * side * (through - load)
			trunk.z -= 0.10 * side * load
		else:
			trunk.x += 0.12 * through
			hips.z -= 0.065 * load
	if twin:
		left = right * 0.7
		if weapon.is_blunt:
			# Duas maças, knight-boss 22–23 e 27–28 s. A segunda cabeça
			# sobe do lado oposto e demora mais a rebater.
			left += Vector3(-0.09, 0.14, 0) * load + Vector3(0.11, -0.08, 0) * through


## Great Mace, 8,1–10,7 s. Encurtar o arco para a clava. A mão já volta
## no rebote enquanto o peso ainda vai para a frente. O último abre pelo lado.
func _club(move: Move, load: float, hit: float, rebound: float, drop: bool, twin: bool) -> void:
	var side := -1.0 if BlowFlourish.RIGHTWARD.has(move) else 1.0
	var wide := move in [Move.SMASH_SIDE, Move.GREAT_SMASH_SIDE, Move.TWIN_SMASH_RETURN]
	var diagonal := move in [Move.SLASH_DIAGONAL, Move.GREAT_DIAGONAL]
	if drop:
		trunk = Vector3(-0.18, -0.17, -0.09) * load + Vector3(0.24, 0.09, 0.05) * hit
		hips = Vector3(-0.03, 0, -0.038) * load + Vector3(0.012, -0.065, 0.05) * hit
		right.x = -0.21 * load - 0.28 * rebound
		trunk.x -= 0.10 * rebound
	else:
		var arc := 0.46 if wide else 0.28
		trunk = Vector3(-0.09 if diagonal else 0.12, -arc * side, -0.12 * side) * load
		trunk += Vector3(0.16 if diagonal else 0.06, arc * side * 0.78, 0.09 * side) * hit
		hips = Vector3(0.048 * side * (hit - load), -0.042 * hit, 0.043 * hit)
		right = Vector3(-0.23 if diagonal else 0.11, -0.13 * side, 0) * load
		right += Vector3(-0.14, -0.17 * side, 0) * rebound
		trunk.y += 0.12 * side * rebound
	if twin:
		left = Vector3(0.15, 0.19 * side, 0) * load
		left += Vector3(-0.08, 0.24 * side, 0) * rebound


func apply(rig: Skeleton3D, blend: float) -> bool:
	_hips = _hips.lerp(hips, blend)
	_right = _right.lerp(right, blend)
	_left = _left.lerp(left, blend)
	if _hips.length() + _right.length() + _left.length() < 0.001:
		return false
	var pelvis := rig.find_bone(&"pelvis")
	rig.set_bone_pose_position(
		pelvis, rig.get_bone_pose_position(pelvis) + BattleBreath.above(rig, pelvis) * _hips
	)
	_turn(rig, &"upperarm_r", _right)
	_turn(rig, &"upperarm_l", _left)
	return true


## Estocada de uma mão. A rotação do peito e a do clipe somadas desviavam
## a lança até um metro. Depois da coluna, orientar o braço inteiro (sem dobrar
## o pulso) para que a ponta cruze a linha central à altura do peito do alvo.
func guide(rig: Skeleton3D) -> void:
	if _guide <= 0.0:
		return
	var arm: StringName = &"upperarm_l" if _is_left else &"upperarm_r"
	var hand: StringName = &"hand_l" if _is_left else &"hand_r"
	var palm := WeaponHands.OFF_GRIP_OFFSET if _is_left else WeaponHands.MAIN_GRIP_OFFSET
	var shoulder := rig.get_bone_global_pose(rig.find_bone(arm)).origin
	var fist := rig.get_bone_global_pose(rig.find_bone(hand))
	var tip := fist * (palm + Vector3.BACK * _length)
	# A ponta descreve uma esfera em torno do ombro. Conservar o raio evita
	# que, vindo da lateral, ela atravesse a linha central no fim do gesto.
	var target := Vector3(0.0, _height, shoulder.z)
	var reach := shoulder.distance_squared_to(tip) - shoulder.distance_squared_to(target)
	target.z += sqrt(maxf(0.04, reach))
	var aim := Quaternion(shoulder.direction_to(tip), shoulder.direction_to(target))
	if aim.get_angle() > 0.001:
		CastTension.turn_in_body(
			rig, arm, aim.get_axis().normalized(), minf(aim.get_angle(), deg_to_rad(52.0)) * _guide
		)


func _turn(rig: Skeleton3D, bone: StringName, turn: Vector3) -> void:
	if turn.length() > 0.001:
		CastTension.turn_in_body(rig, bone, turn.normalized(), turn.length())
