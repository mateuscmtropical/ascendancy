class_name SpellReel
extends SpellStage
## The starter spells and the levels of the fireball filmed in the game itself: the real hero in the
## open world, played through the same input events as the player's, against creatures that fight
## back, with a caption on what is being shown. Chapters: wheel, volt, darts, gust, frost, chain,
## bow, bow_levels, bow_close (the archer seen from beside him: --eye=side, front or behind),
## volt_levels, dart_levels, gust_levels, frost_levels, levels (the fireball's) and
## blasts (its bursts, all in the same place seen from the same place, to compare them).
## Arguments after --: [--only=<chapter>,...] [--flat] (a bare floor instead of the world: quick, to
## look at the effects) [--start=x,z] [--heading=<degrees>] (0 = north) [--time-of-day=0.25]
## [--stills=<folder>] (a picture every --step seconds, 0.1 by default).
## Record with --write-movie and --fixed-fps 60. Closes by itself at the end.

const CHAPTERS: String = (
	"wheel,volt,darts,gust,frost,chain,bow,bow_levels,bow_close,"
	+ "volt_levels,dart_levels,gust_levels,frost_levels,levels,blasts"
)
## The chapters of the charge levels: which spell, against whom and how far (m),
## farther the longer the charge, so that it is ready when they come.
const CHARGES: Dictionary[StringName, Array] = {
	&"dart_levels": [0, RAGGED, 12.0],
	&"gust_levels": [1, GOBLIN, 10.0],
	&"frost_levels": [2, WOLF, 13.0],
	&"volt_levels": [3, RAGGED, 13.0],
}
const CHARGE_ROOM: float = 6.0
const LEVEL_TEXTS: Array[Array] = [
	[
		"3 dardos",
		"5 dardos que estouram mais largo",
		"7 dardos que saltam para outro inimigo",
		"9 dardos e um cometa que estoura no grupo"
	],
	[
		"uma onda à frente",
		"duas ondas, mais longe",
		"em volta do herói, e atordoa",
		"em volta, e um redemoinho que puxa e corta"
	],
	[
		"uma linha",
		"dentes maiores, mais longe",
		"três linhas",
		"três linhas e uma coroa que congela"
	],
	[
		"um raio que já chegou",
		"empurra e salta para mais um",
		"salta para dois, e um raio cai do céu",
		"salta para três, e a coluna atinge todos em volta"
	],
]
const BOW_TEXTS: PackedStringArray = [
	"uma flecha rápida",
	"atravessa mais dois inimigos",
	"cinco flechas, e todas atravessam",
	"a flecha do meio chama uma chuva de flechas onde cai"
]
## Where the camera of the comparison stands, from the burst (m): to the side and up, and how wide
## it sees.
const BLAST_VIEW: Vector3 = Vector3(0.0, 4.5, 30.0)
const BLAST_FOV: float = 50.0
const BLAST_AWAY: float = 14.0
const BLAST_FLIGHT: float = 0.4
const BLAST_REST: float = 1.6
## Where the close camera of the bow stands from the hero (m): to his side, up and back.
const EYES: Dictionary[String, Vector3] = {
	"side": Vector3(4.2, 1.3, -0.5),
	"front": Vector3(2.4, 1.5, -3.4),
	"behind": Vector3(1.5, 1.8, 3.2),
	"left": Vector3(-3.4, 1.4, -1.6),
}
const GOBLIN: Creature.Species = Creature.Species.GOBLIN
const RAGGED: Creature.Species = Creature.Species.GOBLIN_RAGGED
const SLIME: Creature.Species = Creature.Species.SLIME
const WOLF: Creature.Species = Creature.Species.WOLF


func _run() -> void:
	var wanted: PackedStringArray = _arguments.get("--only", CHAPTERS).split(",")

	if _arguments.has("--flat"):
		_build_floor()
	else:
		await _open_world()

	_get_ready()
	await _wait(1.5)

	for chapter: StringName in CHAPTERS.split(","):
		if chapter in wanted:
			_chapter = chapter
			print("REEL %s at %.2f s" % [chapter, _seconds])

			if CHARGES.has(chapter):
				await _show_charges.callv(CHARGES[chapter])
			else:
				await call(&"_show_" + chapter)

			await _clear()

	get_tree().quit()


func _show_volt() -> void:
	_say("Volt Snap (raio): três toques, e o terceiro cai de cima; o corte liga depois")
	_pick(3)
	_send(RAGGED, 3, 11.0)
	await _until_near(8.0)
	await _tap_chain(0.42)
	await _wait(0.6)
	await _until_near(3.0)
	await _tap(&"quick_cast")
	await _wait(0.2)
	await _tap(CUT)
	await _wait(0.3)
	await _tap(&"quick_cast")
	await _wait(1.0)


func _show_darts() -> void:
	_say("Star Darts: três toques seguidos (C ou toque no Q), e o terceiro é o grande")
	_send(RAGGED, 3, 14.0)
	await _wait(0.3)
	_pick(0)
	await _tap_chain(0.36)
	await _wait(0.75)
	Input.action_press(&"move_right")
	await _tap_chain(0.36)
	Input.action_release(&"move_right")
	await _wait(1.0)


func _show_gust() -> void:
	_say("Gust: empurra, varre para o lado e, no terceiro, joga longe; o corte liga depois")
	_pick(1)
	_send(GOBLIN, 3, 7.5)
	await _until_near(3.6)
	await _tap_chain(0.5)
	await _wait(0.45)
	Input.action_press(&"move_forward")
	await _until_near(2.4)
	await _tap(CUT)
	await _wait(0.3)
	await _tap(CUT)
	Input.action_release(&"move_forward")
	await _wait(0.35)
	await _tap(&"quick_cast")
	await _wait(1.1)


func _show_frost() -> void:
	_say("Frost Spikes: linha, serpente e o dente grande; quem é pego fica lento")
	_pick(2)
	_send(WOLF, 4, 11.0)
	await _until_near(8.0)
	await _tap_chain(0.58)
	await _wait(0.7)
	await _tap(CUT)
	await _wait(0.35)
	await _tap(CUT)
	await _wait(1.0)


func _tap_chain(gap: float) -> void:
	for cast in QuickSpell.CHAIN:
		await _tap(&"quick_cast")
		await _wait(gap)


## Each level of a starter spell, held as a player holds it: the key down, the marks filling under
## the crosshair, and up.
func _show_charges(index: int, kind: Creature.Species, away: float) -> void:
	var cast: QuickCast = _player.get_node("QuickCast")
	var numbers: QuickSpellNumbers = cast.spells[index].numbers
	var title: String = numbers.title

	for level in range(1, numbers.level_count() + 1):
		var points: int = numbers.at(level).intelligence
		var text: String = LEVEL_TEXTS[index][level - 1]

		_learn(points)
		_pick(index)
		_say("%s %s, Inteligência %d: %s" % [title, FireballLevels.NUMERALS[level], points, text])
		_send(kind, 4, away + numbers.at(level).charge_seconds * CHARGE_ROOM)
		await _wait(0.5)

		if index == 1 and level == 1:
			await _until_near(4.2)

		_send_action(&"quick_cast", true)
		await _wait(TAP_SECONDS if level == 1 else numbers.at(level).charge_seconds + 0.35)

		if index == 1 and level > 1:
			await _until_near(6.0)

		_send_action(&"quick_cast", false)
		await _wait(2.6 if level == numbers.level_count() else 1.7)
		await _clear()


func _show_wheel() -> void:
	_send(RAGGED, 3, 17.0)
	_say("Segurar Q abre a roda; o mouse aponta; o clique escolhe e lança")
	await _wait(0.5)
	await _click_slice(4)
	await _wait(1.0)
	_say("Depois, um toque no Q (ou C) lança de novo a escolhida")
	await _tap(&"spell_wheel")
	await _wait(0.45)
	await _tap(&"quick_cast")
	await _wait(0.9)
	_say("Outra na roda: Frost Spikes")
	await _click_slice(6)
	await _wait(1.4)
	_say("E o raio, a oitava fatia: Volt Snap")
	await _click_slice(7)
	await _wait(1.4)


func _show_chain() -> void:
	_say("Encadeando com corte, esquiva, pulo e corrida")
	_send(RAGGED, 3, 14.0)
	_pick(0)
	Input.action_press(&"move_forward")
	await _wait(0.35)
	await _tap(&"quick_cast")
	await _wait(0.2)
	await _tap(&"dodge")
	await _wait(0.45)
	await _tap(CUT)
	await _wait(0.3)
	await _tap(CUT)
	Input.action_release(&"move_forward")
	await _wait(0.3)
	_pick(1)
	await _tap(&"quick_cast")
	await _wait(0.3)
	_pick(2)
	await _tap(&"quick_cast")
	await _wait(0.45)
	Input.action_press(&"move_back")
	await _tap(&"dodge")
	await _wait(0.5)
	Input.action_release(&"move_back")
	_pick(0)
	await _tap(&"jump")
	await _wait(0.2)
	await _tap(&"quick_cast")
	await _wait(0.32)
	await _tap(&"quick_cast")
	await _wait(0.6)
	await _tap_chain(0.36)
	await _wait(1.0)


## The bow comes out of the wheel; quick arrows walking, a drawn one, an arrow up in the air and the
## bow put away. The sight goes from one to another by itself, as a hand would take it (_look).
func _show_bow() -> void:
	_say("Spirit Bow: escolhido na roda (segurar Q), ele só aparece na mão")
	_learn(13)
	_send(RAGGED, 3, 22.0)
	await _wait(0.4)
	await _click_slice(8)
	await _wait(0.9)
	_say("Mira livre, com ponto de mira: clique dispara")

	for shot in 3:
		await _tap(CUT)
		await _wait(0.5)

	_say("Andando de lado e mirando")
	Input.action_press(&"move_right")

	for shot in 3:
		await _tap(CUT)
		await _wait(0.45)

	Input.action_release(&"move_right")
	Input.action_press(&"move_left")
	_say("Segurar puxa a corda; soltar dispara")
	_send_action(CUT, true)
	await _wait(1.0)
	_send_action(CUT, false)
	await _wait(0.7)
	Input.action_release(&"move_left")
	_say("Esquiva e pulo não guardam o arco")
	await _tap(&"dodge")
	await _wait(0.6)
	await _tap(&"jump")
	await _wait(0.15)
	await _tap(CUT)
	await _wait(1.0)
	_say("A tecla 1 desfaz o arco e a espada volta")
	await _tap(&"toggle_weapon")
	await _wait(1.3)


## The archer from close by: he calls the bow, shoots a chain, each held level, and undoes it.
func _show_bow_close() -> void:
	var bow: BowSpell = _player.get_node("BowSpell")
	var eye: Camera3D = Camera3D.new()
	var place: Vector3 = EYES[_arguments.get("--eye", "side")]
	var ahead: Vector3 = (_far_point - _home).normalized()

	add_child(eye)
	eye.fov = 45.0
	eye.global_position = _home + Basis.looking_at(ahead) * place
	eye.look_at(_home + Vector3.UP * 1.25 + ahead * 0.5)
	eye.make_current()
	_learn(21)
	bow.take_out()
	await _wait(1.6)

	for shot in QuickSpell.CHAIN:
		await _tap(CUT)
		await _wait(0.62)

	await _wait(0.8)

	for level in range(2, bow.level_count() + 1):
		_send_action(CUT, true)
		await _wait(bow.numbers.at(level).charge_seconds + 0.4)
		_send_action(CUT, false)
		await _wait(1.9)

	_send_action(&"toggle_weapon", true)
	_send_action(&"toggle_weapon", false)
	await _wait(1.0)
	_player.make_camera_current()
	eye.queue_free()


## Each level against the same line of enemies, one behind the other and side by side.
func _show_bow_levels() -> void:
	var bow: BowSpell = _player.get_node("BowSpell")

	for level in range(1, bow.level_count() + 1):
		var power: QuickSpellNumbers = bow.numbers.at(level)

		_learn(power.intelligence)
		_say(
			(
				"Spirit Bow %s, Inteligência %d: %s"
				% [FireballLevels.NUMERALS[level], power.intelligence, BOW_TEXTS[level - 1]]
			)
		)
		_send(RAGGED, 3, 13.0 + power.charge_seconds * CHARGE_ROOM)
		_send(GOBLIN, 3, 16.0 + power.charge_seconds * CHARGE_ROOM)
		bow.take_out()
		await _wait(0.9)
		_send_action(CUT, true)
		await _wait(TAP_SECONDS if level == 1 else power.charge_seconds + 0.45)
		_send_action(CUT, false)
		await _wait(3.4 if level == bow.level_count() else 1.6)
		await _clear()

	bow.put_it_away()
	await _wait(0.6)


func _show_levels() -> void:
	var levels: FireballLevels = FireballLevels.table()
	var spell: FireballSpell = _player.get_node("FireballSpell")

	for level in range(1, levels.count() + 1):
		var points: int = levels.intelligence[level - 1]

		_learn(points)
		_say("Bola de fogo %s  ·  Inteligência %d" % [FireballLevels.NUMERALS[level], points])
		_send(SLIME, 3, 17.0, false)
		await _wait(0.5)
		_send_action(&"spell_wheel", true)
		await _wait(SpellWheel.OPEN_HOLD_SECONDS + 0.15)
		_point_at(2)
		await _wait(0.2)
		_send_action(CUT, true)
		_send_action(&"spell_wheel", false)
		await _wait(spell.top_seconds() + 0.45)
		_send_action(CUT, false)
		await _wait(2.3)
		await _clear()


## The bursts of the fireball level by level, each on the same spot and seen from the same place,
## with the hero standing by for his size.
func _show_blasts() -> void:
	var levels: FireballLevels = FireballLevels.table()
	var ahead: Vector3 = (_far_point - _home).normalized()
	var spot: Vector3 = _home + ahead * BLAST_AWAY
	var eye: Camera3D = Camera3D.new()

	spot.y = _height_at(spot.x, spot.z)
	add_child(eye)
	eye.fov = BLAST_FOV
	eye.global_position = spot + Basis.looking_at(ahead.cross(Vector3.UP)) * BLAST_VIEW
	eye.look_at(spot + Vector3.UP * BLAST_VIEW.y)
	eye.make_current()

	for level in range(1, levels.count() + 1):
		var energy: float = FireballSpell.energy_for(levels.top_of(level), levels.last_seconds())
		var ball: Fireball = (load(FireballSpell.BALL_PATH) as PackedScene).instantiate()

		_say(
			(
				"Bola de fogo %s: %s m de raio, %s s"
				% [
					FireballLevels.NUMERALS[level],
					("%.1f" % levels.burst_radius[level - 1]).replace(".", ","),
					("%.1f" % levels.burst_seconds[level - 1]).replace(".", ",")
				]
			)
		)
		add_child(ball)
		ball.global_position = _home + Vector3.UP * 1.4
		ball.set_charge(FireballSpell.charge_for(energy))
		await _wait(BLAST_REST)
		ball.exploded.connect(
			func(_impact: Impact) -> void: print("BLAST %d at %.3f s" % [level, _seconds])
		)
		ball.launch(ball.global_position.direction_to(spot + Vector3.UP * 0.1), energy, _player)
		await _wait(BLAST_FLIGHT + levels.burst_seconds[level - 1] + 0.6)

	_player.make_camera_current()
	eye.queue_free()
