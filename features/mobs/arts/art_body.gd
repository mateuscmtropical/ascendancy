class_name ArtBody
extends RefCounted
## O corpo do bicho no golpe do repertório (CreatureArtist). Três jeitos de mostrar um golpe:
## - clip: um clipe de poses (PoseClips) do esqueleto dele, já assado em art/creatures/arts/
##   (tools_src/bake_creature_arts.gd), ou biblioteca/clipe de ArtBook.LIBRARIES (os das armaduras
##   vivas, tools_src/armor_moves.py), com todos os acertos dentro;
## - clips: um clipe do herói por acerto, [nome, segundo em que acerta], para quem tem o esqueleto
##   dele. StrikeSequence costura todos no relógio do golpe, uma vez por repertório.
## - nada: o Attack da espécie (CreatureBody.wind_up), com heavy o Attack_Heavy; com still, nem
##   ele, só o que vem por cima.
## Por cima, o salto (hop), o giro (spin), o achatar de quem é mole (squash) e o empinar de quem não
## tem clipe nenhum (rear).

const MOTION: StrikeSequence = preload("res://features/mobs/arts/melee_motion.tres")
## Onde a beira do corpo mole apoia quando ele pende (parte da largura; o fundo é arredondado).
const SOFT_EDGE: float = 0.4
const LEAN: HopLean = preload("res://features/mobs/arts/slime_lean.tres")
const LIBRARY: StringName = &"arts"
const BAKED: String = "res://art/creatures/arts/%s_arts.res"
const BLEND_SECONDS: float = 0.1
const LINK_BLEND_SECONDS: float = 0.14
const HOLD_SPEED: float = 0.06
## Quanto o corpo mole abaixa antes do salto, estica no ar e amassa na queda, e em quanto tempo
## (do golpe) volta.
const SQUASH: Vector3 = Vector3(0.66, 1.28, 0.6)
const SPRING_SECONDS: float = 0.3
## Quem empina desce a frente isto além do chão no acerto (parte do que subiu) e se endireita.
const DIP: float = 0.45
const DIP_SECONDS: float = 0.1
## Metade do tempo que quem sai de lado (aside) leva para virar o corpo e para desvirar.
const ASIDE_SECONDS: float = 0.08

static var _worn: Dictionary[String, AnimationLibrary] = {}


## Dá ao corpo os clipes do repertório: a mesma biblioteca para todos os iguais.
static func learn(body: CreatureBody, book: Dictionary) -> void:
	var player: AnimationPlayer = body._animation_player
	var library: AnimationLibrary = library_of(book)

	if player != null and library != null and not player.has_animation_library(LIBRARY):
		player.add_animation_library(LIBRARY, library)

	ArmorArms.give(body, book["moves"])


## Os clipes de book numa biblioteca só; null sem nenhum.
static func library_of(book: Dictionary) -> AnimationLibrary:
	var key: String = book.get("name", "")

	if _worn.has(key):
		return _worn[key]

	var library: AnimationLibrary = AnimationLibrary.new()

	if book.has("baked"):
		library = load(BAKED % book["baked"])

		# Quem junta clipes do herói aos dele não mexe na biblioteca do disco.
		if book["moves"].values().any(func(move: Dictionary) -> bool: return move.has("clips")):
			library = library.duplicate()

	for move_name: StringName in book.get("moves", {}):
		var move: Dictionary = book["moves"][move_name]

		if move.has("clips") and not move["strikes"].is_empty():
			library.add_animation(move_name, MOTION.build(move, move["clips"], ArtBook.LIBRARIES))

		for clip: Array in move.get("clips", []):
			_lend(library, clip[0])

		if String(move.get("clip", "")).contains("/"):
			_lend(library, move["clip"])

	_worn[key] = library if not library.get_animation_list().is_empty() else null

	return _worn[key]


## Põe na biblioteca do repertório um clipe das do herói (biblioteca/clipe).
static func _lend(library: AnimationLibrary, path: String) -> void:
	var clip: StringName = path.get_file()

	if not library.has_animation(clip):
		library.add_animation(
			clip, ArtBook.LIBRARIES[StringName(path.get_base_dir())].get_animation(clip)
		)


static func begin(
	body: CreatureBody,
	move_name: StringName,
	move: Dictionary,
	clock: float,
	pace: float,
	is_linked: bool
) -> void:
	var strikes: Array = move.get("strikes", [])
	var blend: float = move.get("blend", LINK_BLEND_SECONDS if is_linked else BLEND_SECONDS)
	var clip: StringName = _timed_clip(move_name, move)
	var arms: ArmorArms = ArmorArms.of(body)

	if strikes.is_empty():
		KeepSounds.retreat(body, move_name)
	if is_linked:
		_level(body)

	if arms != null and not move.has("roams"):
		arms.stop(blend)

	if arms != null and move.has("roams"):
		_play_above(body, arms, clip, Vector2(clock, pace), is_linked)
	elif clip != &"":
		_play(body, clip, blend, pace, clock)
	elif move.has("clips"):
		# O recuo só tem um clipe e não tem contato.
		var dodge: Array = move["clips"][0]
		_play(body, String(dodge[0]).get_slice("/", 1), blend, pace, 0.0)
	elif not strikes.is_empty() and not move.get("still", false):
		_play_own(body, move, (strikes[0].x - clock) / pace)

	# O tranco de um golpe leve não corta o clipe.
	body._windup_seconds = (strikes[-1].x - clock) / pace if not strikes.is_empty() else 0.0


## O clipe do golpe neste segundo dele; is_now, já neste quadro: a pose do contato, que a pausa do
## acerto (HitFreeze) segura.
static func show_at(
	body: CreatureBody, move_name: StringName, move: Dictionary, second: float, is_now: bool = false
) -> void:
	var player: AnimationPlayer = body._animation_player
	var clip: StringName = _timed_clip(move_name, move)

	# Num tranco ou no ataque da espécie, o relógio do golpe não é o do clipe.
	if player != null and clip != &"" and player.current_animation == _path_of(player, clip):
		player.seek(second, is_now)


## Só reinicia o ataque padrão da espécie. As sequências já incluem a volta.
static func struck(
	body: CreatureBody, move: Dictionary, count: int, clock: float, pace: float
) -> void:
	var strikes: Array = move["strikes"]

	if count >= strikes.size() or move.has("clip") or move.get("still", false):
		return

	if not move.has("clips"):
		_play_own(body, move, (strikes[count].x - clock) / pace)


## O clipe do golpe a share do ritmo em que entrou.
static func hurry(body: CreatureBody, share: float) -> void:
	if body._animation_player != null:
		body._animation_player.speed_scale = share


## A arma fica no alto (is_held) ou desce.
static func hold(body: CreatureBody, is_held: bool) -> void:
	if body._animation_player != null:
		body._animation_player.speed_scale = HOLD_SPEED if is_held else 1.0


## O salto, o giro e o achatar deste instante do golpe; side, o lado para onde ele sai (aside).
static func shape(body: CreatureBody, move: Dictionary, clock: float, side: float = 1.0) -> void:
	var lift: Node3D = body._lift

	if move.has("hop") or move.has("hops") or move.has("rear"):
		lift.position.y = _hop_height(move, clock) / body.scale.y

	if move.has("spin"):
		var turn: Vector3 = move["spin"]

		lift.rotation.y = deg_to_rad(turn.z) * smoothstep(turn.x, turn.y, clock)

	if move.has("aside"):
		lift.rotation.y = side * PI * 0.5 * _turned_aside(move["aside"], clock)

	if move.has("rear"):
		lift.rotation.x = -move["rear"] * _reared(move["strikes"], clock)
		# Gira na ponta do corpo, não no meio: a outra ponta não entra no chão.
		lift.position.y += (
			absf(sin(lift.rotation.x)) * CreatureStats.BODY_BY_SPECIES[body._species].y * 0.4
		)

	if move.has("squash"):
		var lean: Vector2 = LEAN.at(move["squash"], clock)
		var wide: float = CreatureStats.BODY_BY_SPECIES[body._species].x

		lift.rotation.x = lean.x
		lift.rotation.z = lean.y
		lift.scale = _squash(move["squash"], clock)
		wide *= lift.scale.x * SOFT_EDGE
		# Pende na beira de baixo, não no meio, sem boiar: a beira mole amassa um pouco no chão.
		lift.position.y = _hop_height(move, clock) / body.scale.y + wide * sin(lean.length())


## O golpe acabou ou foi largado: o corpo volta ao passo e ao chão.
static func settle(body: CreatureBody) -> void:
	var player: AnimationPlayer = body._animation_player
	var arms: ArmorArms = ArmorArms.of(body)

	body._windup_seconds = 0.0
	body._leap_tween = CreatureLeap.drop(body._lift, body._leap_tween)

	if arms != null:
		arms.stop(ArmorArms.OUT_SECONDS)

	if player != null:
		player.speed_scale = 1.0

		if not CreatureFlinch.is_reacting(player):
			body._is_busy = false

	if body._leap_tween != null and body._leap_tween.is_valid():
		return

	if not body._lift.transform.is_equal_approx(Transform3D.IDENTITY) and body.is_inside_tree():
		body._leap_tween = body._lift.create_tween()
		body._leap_tween.tween_property(
			body._lift, "transform", Transform3D.IDENTITY, CreatureLeap.DROP_SECONDS
		)


## O golpe ligado começa com o corpo no chão e de frente, sem o resto do salto de antes.
static func _level(body: CreatureBody) -> void:
	if body._leap_tween != null:
		body._leap_tween.kill()

	body._lift.transform = Transform3D.IDENTITY


static func _hop_height(move: Dictionary, clock: float) -> float:
	var steps: Array = move.get("steps", [])

	for index in steps.size():
		var step: Vector3 = steps[index]

		if clock >= step.x and clock < step.y:
			return sin(inverse_lerp(step.x, step.y, clock) * PI) * BossSteps.hop_of(move, index)

	return 0.0


## Vira para o lado quando sai e volta a frente para o herói quando chega.
static func _turned_aside(way: Vector3, clock: float) -> float:
	return (
		smoothstep(way.x - ASIDE_SECONDS, way.x + ASIDE_SECONDS, clock)
		- smoothstep(way.y - ASIDE_SECONDS, way.y + ASIDE_SECONDS, clock)
	)


## Quanto ele está empinado (1) ou de frente baixa (negativo) entre um acerto e outro.
static func _reared(strikes: Array, clock: float) -> float:
	var before: float = 0.0

	for strike: Vector4 in strikes:
		var down: float = strike.x - DIP_SECONDS

		if clock < down:
			return smoothstep(before, lerpf(before, down, 0.7), clock)

		if clock < strike.x:
			return lerpf(1.0, -DIP, inverse_lerp(down, strike.x, clock))

		before = strike.x

	return -DIP * (1.0 - smoothstep(before, before + SPRING_SECONDS, clock))


## jumps: um Vector2(sai do chão, cai) por pulo.
static func _squash(jumps: Array, clock: float) -> Vector3:
	var tall: float = 1.0

	for jump: Vector2 in jumps:
		var before: float = clampf(inverse_lerp(jump.x - SPRING_SECONDS, jump.x, clock), 0.0, 1.0)
		var after: float = clampf(inverse_lerp(jump.y, jump.y + SPRING_SECONDS, clock), 0.0, 1.0)

		if clock < jump.x:
			tall = minf(tall, lerpf(1.0, SQUASH.x, smoothstep(0.0, 1.0, before)))
		elif clock < jump.y:
			tall = lerpf(SQUASH.y, 1.0, inverse_lerp(jump.x, jump.y, clock))
		elif after < 1.0:
			tall = lerpf(SQUASH.z, 1.0, 1.0 - pow(1.0 - after, 2.0) * cos(after * TAU * 0.75))

	return Vector3(1.0 / sqrt(tall), tall, 1.0 / sqrt(tall))


static func _play_own(body: CreatureBody, move: Dictionary, left: float) -> void:
	var usual: float = CreatureStats.WINDUP_BY_SPECIES[body._species]

	body.wind_up(left, usual / left, move.get("heavy", false))


## O clipe que traz o golpe inteiro, no relógio dele; vazio, nenhum.
static func _timed_clip(move_name: StringName, move: Dictionary) -> StringName:
	if move.has("clip"):
		return StringName(String(move["clip"]).get_file())

	return move_name if move.has("clips") and not move.get("strikes", []).is_empty() else &""


## Onde o clipe está: no repertório dele ou, senão, no próprio modelo (o tiro do goblin).
static func _path_of(player: AnimationPlayer, clip: StringName) -> StringName:
	var path: StringName = StringName("%s/%s" % [LIBRARY, clip])

	return path if player.has_animation(path) else clip


## O golpe que sai andando: só da cintura para cima, e as pernas continuam no passo. when: de que
## segundo do clipe, e em que ritmo.
static func _play_above(
	body: CreatureBody, arms: ArmorArms, clip: StringName, when: Vector2, is_linked: bool
) -> void:
	var player: AnimationPlayer = body._animation_player

	body._is_busy = false
	arms.play(
		player.get_animation(_path_of(player, clip)),
		when.y,
		ArmorArms.LINK_SECONDS if is_linked else ArmorArms.IN_SECONDS,
		when.x
	)


static func _play(
	body: CreatureBody, clip: StringName, blend: float, speed: float, from: float
) -> void:
	var player: AnimationPlayer = body._animation_player
	var path: StringName

	if player == null:
		return

	path = _path_of(player, clip)

	if not player.has_animation(path):
		return

	body._is_busy = true
	player.speed_scale = 1.0

	# O mesmo clipe de novo recomeça do princípio.
	if player.current_animation == path:
		player.stop(true)

	player.play(path, blend, speed)
	player.seek(from)
