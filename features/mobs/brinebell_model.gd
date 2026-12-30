class_name BrinebellModel
extends ArtModel
## O corpo da Brinebell, a medusa do templo afundado (tools_src/build_brinebell.py): o sino que
## pulsa, a lanterna de quatro lóbulos, quatro braços de babado e oito tentáculos de ferrão. Uma
## pele só com ossos, sem AnimationPlayer: cada elo das correntes persegue uma direção no mundo e
## atrasa mais quanto mais longe do sino, e o golpe só diz para onde elas querem ir. A luz sobe no
## aviso. Montado no _init para o corpo do bicho já achar a malha (o clarão de quem apanha).

const MODEL: PackedScene = preload("res://art/creatures/brinebell/brinebell.glb")
const GLOW: String = "M_BrineGlow"
## A altura da boca do sino em guarda, no bote e caída.
const HOVER: float = 1.25
const LOW: float = 0.95
const FALLEN: float = 0.12
## A barra e o cristal ficam em cima disto.
const TOP: float = 1.95
const STINGS: int = 8
const STING_LINKS: int = 4
const ARMS: int = 4
const ARM_LINKS: int = 2
## Pulsos por segundo: parada, nadando e no aviso.
const BEATS: Vector3 = Vector3(0.55, 1.1, 2.4)
## O que o pulso faz ao sino: a boca fecha fundo e o alto estica (ref: jellyfish-brinebell-example).
const SQUEEZE: float = 0.28
const STRETCH: float = 0.18
const SHINE: Vector2 = Vector2(1.0, 6.0)
const SHINES_BEFORE: float = 0.5
const LIGHT_COLOR: Color = Color(0.35, 0.95, 0.85)
const LIGHT_RANGE: float = 5.0
## O clarão do choque e quanto ele dura.
const FLASH: float = 9.0
const FLASH_SECONDS: float = 0.3
const SHOCK_REACH: float = 3.1
## Rapidez do primeiro elo e o que cada elo seguinte perde (atraso fluido em S da ref real).
const SWIFT: float = 9.0
const LAG: float = 0.58
const LEAN: float = 0.46
## Na cuspida: deitada, com a boca para o herói; no tiro deita mais e recua, por este tempo.
const AIMED: float = -0.75
const FIRED: float = -1.2
const KICK: float = 0.42
const SHOT_SECONDS: float = 0.13
## A rapidez do corpo e das correntes no estalo do golpe.
const SNAP: float = 34.0
const LASH_SECONDS: float = 0.12
const TRAIL: Color = Color(0.5, 1.0, 0.92, 0.5)
## Os tentáculos que riscam o ar (frente, direita e esquerda) e onde o rastro se segura neles.
const RIBBONS: Array[int] = [0, 2, 5]
const STING_LINK: float = 0.3

var _body: Node3D = Node3D.new()
var _bones: Skeleton3D
var _phase: float = 0.0
var _seconds: float = 0.0
var _high: float = HOVER
var _lean: float = 0.0
## A guinada e o tombo do golpe, para o lado de onde ele vem.
var _yaw: float = 0.0
var _roll: float = 0.0
## O tranco de cada cuspida: o corpo vai para trás (metros).
var _kick: float = 0.0
var _last_spot: Vector3
var _last_move: StringName = &""
var _last_done: int = 0
var _flash: float = 0.0
var _dead: float = 0.0
var _chains: Array[BoneChain] = []
var _trail_bases: Array[Node3D] = []
var _trail_tips: Array[Node3D] = []


func _init() -> void:
	var source: Node3D = MODEL.instantiate()

	add_child(_body)
	_body.position.y = HOVER
	_body.add_child(source)
	TowerRoc.paint(source)
	_bones = source.find_children("*", "Skeleton3D", true, false)[0]

	for index in STINGS:
		_chains.append(BoneChain.new(_bones, "sting%d_" % index, STING_LINKS, "core", Vector3.DOWN))

	for index in ARMS:
		_chains.append(BoneChain.new(_bones, "arm%d_" % index, ARM_LINKS, "core", Vector3.DOWN))

	for index in RIBBONS:
		_trail_bases.append(_chains[index].mark(STING_LINKS - 2, 0.0))
		_trail_tips.append(_chains[index].mark(STING_LINKS - 1, STING_LINK))

	_carry_light(_body, Vector3(0.0, 0.1, 0.5), LIGHT_COLOR, LIGHT_RANGE)
	_shine = _own_look(GLOW)


func _ready() -> void:
	_creature = CreatureShape.creature_above(self)
	_seconds = randf() * 10.0
	_phase = randf()
	_last_spot = global_position
	pose(0.0)


func top() -> float:
	return TOP


## De onde sai a bolha: a boca do sino.
func muzzle() -> Vector3:
	return _body.to_global(Vector3.DOWN * 0.3)


## O corpo deste instante, delta segundos depois do último.
func pose(delta: float) -> void:
	var speed: float = global_position.distance_to(_last_spot) / maxf(delta, 0.001)
	var alarm: float = _alarm(SHINES_BEFORE)
	var beats: float = lerpf(BEATS.x, BEATS.y, clampf(speed / 4.0, 0.0, 1.0))

	_last_spot = global_position
	_seconds += delta
	_flash = move_toward(_flash, 0.0, delta / FLASH_SECONDS)

	if _creature != null and _creature.vitals.is_dead():
		_dead = move_toward(_dead, 1.0, delta * 2.2)

	_phase = fmod(_phase + delta * lerpf(beats, BEATS.z, alarm) * (1.0 - _dead), 1.0)
	_track_move(delta)
	_watch_the_shock()
	_float(delta, speed)
	_squeeze(alarm)
	_shine.emission_energy_multiplier = (
		(lerpf(SHINE.x, SHINE.y, alarm) + FLASH * _flash) * (1.0 - 0.85 * _dead)
	)
	_light.light_energy = (lerpf(0.8, 2.8, alarm) + FLASH * _flash) * (1.0 - _dead)

	if _is_near():
		_hang(delta, alarm)

	_update_ribbons()


## O anel no chão quando o choque começa a juntar, e os raios quando ele sai.
func _watch_the_shock() -> void:
	var move: StringName = _move_name()
	var done: int = _artist()._done if move != &"" else 0

	if move == &"shock" and _creature.is_inside_tree():
		var reach: float = SHOCK_REACH * _creature.size

		if _last_move != &"shock":
			WarnRing.lay(
				_creature.get_parent(),
				_creature.global_position,
				reach,
				_artist().seconds_to_strike()
			)
		elif done > _last_done:
			_flash = 1.0
			SparkFan.burst(
				_creature.get_parent(), _creature.global_position, _high * _creature.size, reach
			)

	_last_move = move
	_last_done = done


## A altura e a inclinação: boia ao pulso; no golpe puxa para trás e se atira com o sino inteiro,
## um acerto de cada lado; cai de lado quando apanha.
func _float(delta: float, speed: float) -> void:
	var high: float = HOVER + 0.09 * sin(_seconds * 1.6) + 0.1 * _pulse()
	var turn: Vector3 = Vector3(LEAN * clampf(speed / 4.0, 0.0, 1.0), 0.0, 0.0)
	var swift: float = 5.0
	var kick: float = 0.0

	match _move_name():
		&"spit":
			swift = 17.0
			turn.x = FIRED if _fires(SHOT_SECONDS) else AIMED * _alarm(SHINES_BEFORE)
			kick = KICK if _fires(SHOT_SECONDS) else -0.18 * _alarm(SHINES_BEFORE)
			high = HOVER + (0.1 if _fires(SHOT_SECONDS) else 0.3)
		&"":
			pass
		_:
			swift = lerpf(16.0, SNAP, _strike)
			turn = _turn_in_blow()
			high = _height_in_blow()
			kick = -0.2 * _swing

	if _creature != null and _creature._stun > 0.0:
		high = LOW
		turn = Vector3(sin(_seconds * 14.0) * 0.35, 0.0, 0.0)

	if _dead > 0.0:
		high = lerpf(high, FALLEN, _dead * _dead)
		turn = Vector3(0.25 * _dead, 0.0, 0.0)

	var pull: float = minf(delta * swift, 1.0)

	_high = lerpf(_high, high, pull)
	_lean = lerpf(_lean, turn.x, pull)
	_yaw = lerpf(_yaw, turn.y, pull)
	_roll = lerpf(_roll, turn.z, pull)
	_kick = lerpf(_kick, kick, pull)
	_apply_body(
		_body,
		Vector3(0.0, _high, -_kick),
		Basis.from_euler(Vector3(_lean, _yaw, _roll + sin(_seconds * 1.1) * 0.07 * (1.0 - _dead))),
		delta
	)


## Inclinação, guinada e tombo (rad) neste instante do golpe.
func _turn_in_blow() -> Vector3:
	var turn: Vector3 = Vector3.ZERO

	match _move_name():
		&"lash":
			turn = Vector3(-0.5 * _coil + 0.55 * _strike, 0.5 * _arc, -0.3 * _arc)
		&"whorl":
			# Já vem girando: o tombo troca de lado a cada volta, como um pião.
			turn = Vector3(0.12 * _strike, 0.0, (0.3 * _strike - 0.15 * _coil) * _hit_side)
		&"ram":
			if _artist().seconds_to_strike() < 0.32:
				turn = Vector3(1.25, 0.0, 0.4 * _base_side)
			else:
				turn = Vector3(-0.5 * _coil + 1.1 * _strike, 0.0, 0.5 * _base_side * _strike)
		&"plunge":
			turn = Vector3(-0.3 * _coil + 0.35 * _strike, 0.0, 0.2 * _base_side * _coil)
		&"shock":
			turn = Vector3(-0.2 * _strike, 0.0, 0.05 * sin(_seconds * 60.0) * _coil)
		&"ebb":
			turn = Vector3(-0.7, 0.0, 0.35 * _base_side * sin(_move_progress * PI))

	return turn


func _height_in_blow() -> float:
	var high: float = HOVER

	match _move_name():
		&"lash":
			high += 0.16 * _coil - (0.12 + 0.08 * _hit_height) * _strike
		&"whorl":
			high += 0.14 * _hit_height * _strike - 0.12 * _coil
		&"ram":
			high = LOW if _artist().seconds_to_strike() < 0.32 else HOVER + 0.15 - 0.4 * _strike
		&"plunge":
			high = LOW * 0.75 if _since() < 0.5 else HOVER
		&"shock":
			high = lerpf(HOVER + 0.1, LOW, _coil) + 0.22 * _strike

	return high


## O pulso de agora (0 aberta, 1 fechada): fecha depressa e abre longo, como água-viva real.
func _pulse() -> float:
	return smoothstep(0.0, 0.24, _phase) * (1.0 - smoothstep(0.32, 1.0, _phase))


func _squeeze(alarm: float) -> void:
	var shut: float = _pulse()
	var high: float = 1.0
	var lip: float

	match _move_name():
		&"lash", &"whorl", &"ram":
			shut = 0.7 * _coil - 0.7 * _strike
		&"shock":
			# Aperta tudo o que pode e estoura aberta.
			shut = lerpf(shut, 1.8, alarm) if _artist().is_striking() else -1.0
		&"spit":
			# Enche e aperta, e cospe com a boca aberta.
			shut = -1.0 if _fires(SHOT_SECONDS) else lerpf(shut, 1.7, alarm)
		&"plunge":
			shut = 1.0 if _artist().is_striking() else -1.2

	shut = lerpf(shut, -0.9, _dead)
	high = (1.0 + STRETCH * shut) * lerpf(1.0, 0.5, _dead)
	lip = 1.0 - SQUEEZE * shut
	_bones.set_bone_pose_scale(
		_bones.find_bone("bell"), Vector3(1.0 - 0.06 * shut, high, 1.0 - 0.06 * shut)
	)
	_bones.set_bone_pose_scale(_bones.find_bone("lip"), Vector3(lip, high, lip))

	for index in STINGS:
		var root: int = _chains[index].bones[0]

		_bones.set_bone_pose_position(
			root, _bones.get_bone_rest(root).origin * Vector3(lip, 1.0, lip)
		)


func _hang(delta: float, alarm: float) -> void:
	var facing: Basis = _body.global_basis.orthonormalized()

	for index in _chains.size():
		var chain: BoneChain = _chains[index]
		var wishes: PackedVector3Array = []

		for link in chain.bones.size():
			wishes.append(_wish(index, chain.out, link, alarm))

		chain.ground = _floor()
		chain.follow(facing, wishes, delta, SWIFT * _haste(), LAG)


## Para onde este elo quer apontar, no corpo dela (+Z é a frente).
func _wish(index: int, out: Vector3, link: int, alarm: float) -> Vector3:
	var is_arm: bool = index >= STINGS
	var tip: float = float(link + 1) / STING_LINKS
	var sway: Vector3 = Vector3(
		sin(_seconds * 1.7 + index * 1.3 - link * 0.9),
		0.0,
		cos(_seconds * 1.4 + index * 2.1 - link * 0.8)
	)
	var hanging: Vector3 = (
		Vector3.DOWN + out * (0.18 - 0.36 * _pulse() * tip) + sway * (0.14 + 0.22 * tip)
	)

	if _dead > 0.0:
		return hanging.lerp(out + Vector3.UP * 0.06 + sway * 0.25, _dead)

	if _creature != null and _creature._stun > 0.0:
		return hanging + sway * 0.8

	return _wish_in_blow(hanging, out, tip, is_arm, alarm)


## A direção do golpe; quem não entra nele segue pendendo (hanging).
func _wish_in_blow(
	hanging: Vector3, out: Vector3, tip: float, is_arm: bool, alarm: float
) -> Vector3:
	var since: float = _since()
	var wish: Vector3 = hanging

	match _move_name():
		&"lash" when is_arm or out.z > -0.5:
			# Sobem e viram para trás, como um braço que arma, e cruzam à frente, cada vez de um lado.
			var back: Vector3 = out * 0.7 + Vector3.UP * (1.15 - tip) + Vector3.FORWARD * tip
			var ahead: Vector3 = Vector3.BACK * 2.0 + out * 0.3 + Vector3.DOWN * 0.12
			# A ponta chega depois do sino: a chicotada espera por ela antes de recolher.
			var reach: float = 1.0 if since < LASH_SECONDS else _strike

			back.x -= 0.5 * _hit_side
			ahead += Vector3(0.75 * _arc, 0.18 * _hit_height, 0.0)
			wish = hanging + (back - hanging) * _coil + (ahead - hanging) * reach
		&"whorl" when not is_arm:
			# Encolhem entre as voltas e se abrem em cada uma, ora mais alto, ora mais baixo.
			wish = out * (1.4 - 0.8 * _coil) + Vector3.DOWN * (0.18 + 0.5 * _coil)
			wish.y += 0.32 * _hit_height * _strike
		&"shock":
			wish = hanging.lerp(Vector3.DOWN * 0.8 - out * 1.1 * tip, alarm)

			if since < 0.4:
				wish = out + Vector3.UP * 0.25 * tip
		&"plunge":
			if since < 0.5:
				wish = out + Vector3.DOWN * 0.2
			elif _artist().seconds_to_strike() < 0.4:
				wish = Vector3.UP * 0.8 + out
		&"ram":
			# Vão juntos atrás do sino e se abrem quando ele bate.
			wish = Vector3.DOWN + out * 1.2 * _through
		&"spit":
			# Abertos em roda da boca enquanto ela mira; no tiro, chicoteiam com ele.
			wish = hanging.lerp(out * 1.1 + Vector3.UP * 0.35 * tip, alarm)

			if _fires(SHOT_SECONDS):
				wish = Vector3.DOWN + out * (0.2 if is_arm else 0.45)

	return wish


## No golpe as correntes correm, e mais ainda no estalo; em guarda, boiam.
func _haste() -> float:
	match _move_name():
		&"":
			return 0.8
		&"lash", &"whorl":
			return lerpf(2.6, 5.0, _strike)

	return 2.6


func _update_ribbons() -> void:
	var move: StringName = _move_name()
	var cuts: bool = _move_cutting and _dead <= 0.0 and (move == &"lash" or move == &"whorl")

	for slot in RIBBONS.size():
		_drive_ribbon(slot, cuts, _trail_bases[slot], _trail_tips[slot], TRAIL)
