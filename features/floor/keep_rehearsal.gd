class_name KeepRehearsal
extends RefCounted
## O ensaio da masmorra fechada (KeepHalls). A placa de vídeo só aprende a desenhar um efeito quando
## o vê pela primeira vez, e para o jogo enquanto aprende: a primeira morte, o primeiro véu da
## assassina e o primeiro raio do Aldric travavam a luta (de 2 a 7 s numa placa de dois núcleos,
## 01/01). Aqui tudo o que as lutas dos salões desenham aparece uma vez, minúsculo, diante do herói
## que acaba de entrar e com a tela ainda escura (KeepOpening): espera-se na porta, e não no meio do
## golpe. Quem diz o que falta aqui é o CompileWatch (keep_halls_film --watch).

## Onde, para quem entra: no meio da tela. A câmera fica atrás dele e olha em frente.
const AHEAD: Vector3 = Vector3(0.0, 1.6, -2.5)
const NODE_NAME: String = "Rehearsal"
## O herói acende no golpe de ferro e no de luz, um depois do outro: o corpo dele só veste um.
const SECOND_FLASH_AFTER: float = 0.15
## O guerreiro só tem ferro; a cor de luz de qualquer classe serve.
const LIGHT_OF: String = ArmorTactics.MAGE
## O que os golpes do Aldric deixam no chão e no ar é feito na hora, com este tamanho (m) aqui, e
## some sozinho depois de tantos segundos.
const SPECK: float = 0.01
const SPECK_SECONDS: float = 0.5


## Ensaia tudo de uma vez em halls, diante de quem está em spot.
static func play(halls: Node3D, spot: Vector3, combat: PlayerCombat) -> Node3D:
	var stage: Node3D = set_stage(halls, spot)

	for part in parts_on(stage, combat):
		part.call()

	return stage


## O palco fica: o shader de um material feito em código só vive enquanto algum material daquele
## jeito existe (EffectPrewarm).
static func set_stage(halls: Node3D, spot: Vector3) -> Node3D:
	var stage: Node3D = Node3D.new()

	stage.name = NODE_NAME
	# Cada amostra fica DEPTH abaixo do palco.
	stage.position = spot + AHEAD + Vector3.UP * EffectPrewarm.DEPTH
	halls.add_child(stage)

	return stage


## As partes do ensaio, para quem quer um quadro entre uma e outra (KeepOpening).
static func parts_on(stage: Node3D, combat: PlayerCombat) -> Array[Callable]:
	var parts: Array[Callable] = [
		ArmorSoul.warm.bind(stage),
		ArmorStrikes.warm.bind(stage),
		ShadowVeil.warm.bind(stage),
		KnightStorm.warm.bind(stage),
		BossTriumph.warm.bind(stage),
		KeepPortal.warm.bind(stage),
		LightPassage.warm.bind(stage),
		_show_shots.bind(stage),
	]

	for role: String in LivingArmorModel.BODY_BY_ROLE:
		parts.append(_show_armor.bind(role, stage))

	parts.append(_show_knight.bind(stage))
	parts.append(_strike_floor.bind(stage))
	parts.append(_strike_hero.bind(combat, stage))
	parts.append(_leave_echo.bind(combat.model, stage))

	return parts


## O que voa e o que estala: o virote com o risco dele, as faíscas da carne e do escudo, a poeira
## da queda e o risco da lâmina fria.
static func _show_shots(stage: Node3D) -> void:
	var shots: Node3D = Node3D.new()
	var streak: ShotStreak = ShotStreak.new(CreatureArrow.STREAK, CreatureArrow.STREAK_WIDTH)
	var shaft: MeshInstance3D = MeshInstance3D.new()

	streak.top_level = false
	shaft.mesh = ArcheryKit.arrow()
	shots.add_child(shaft)
	shots.add_child(streak)
	shots.add_child(HitSparks.build(Vector3.FORWARD, false))
	shots.add_child(HitSparks.build(Vector3.FORWARD, true))
	shots.add_child(FallDust.build(1.0, true))
	shots.add_child(SoulEdge.sliver())
	EffectPrewarm.keep(shots, stage)


## Uma armadura da classe role como se vê numa luta: o fim dela, a ferro e no fogo, o clarão do
## golpe, o corpo que se vê através e o véu (a assassina). Cada uma tem a própria casca, com os
## próprios materiais.
static func _show_armor(role: String, stage: Node3D) -> void:
	var body: CreatureBody = CreatureBody.new()

	body.build(Creature.Species.LIVING_ARMOR, false)
	(body._model as LivingArmorModel).role = role
	stage.add_child(body)
	CreatureVanish.warm_body(body)

	for twin in _bare_twins(body):
		twin.material_overlay = CreatureFlinch.flash_look(false)

	_see_through(body)

	if role == ArmorTactics.ASSASSIN:
		for twin in _bare_twins(body):
			twin.material_override = ShadowVeil._look_of_all()


## Aldric entre a câmera e o herói, aceso na fúria, e o fim dele.
static func _show_knight(stage: Node3D) -> void:
	var body: BossBody = BossBody.new()
	var facts: Dictionary = BossCatalog.of(KeepHalls.BOSS)

	body.wear(facts)
	body.build(facts["species"], false)
	stage.add_child(body)
	CreatureVanish.warm_body(body)
	_see_through(body)
	body.kindle()


## Quem fica entre a câmera e o herói (SightClearer), vivo ou estátua, e a assassina a caminho do
## véu: o mesmo material, mas outro desenho, que a placa só aprende ao desenhar. Era o pior dos
## engasgos: 11 s na câmara das estrelas.
static func _see_through(body: CreatureBody) -> void:
	for twin in _bare_twins(body):
		twin.transparency = 0.5


## O aviso, o anel, a poeira e a marca dos golpes do Aldric.
static func _strike_floor(stage: Node3D) -> void:
	var spot: Vector3 = stage.global_position + Vector3.DOWN * EffectPrewarm.DEPTH
	var flat: Transform3D = Transform3D(Basis(), spot)

	KnightDust.raise(stage, spot, SPECK)
	KnightMark.leave(
		stage, flat, Vector2.ONE * SPECK, SPECK_SECONDS, Vector3.ONE, KnightWake.MARK_COLOR
	)
	WarnRing.lay(stage, spot, SPECK, SPECK_SECONDS)

	for kind: StrikeGlint.Kind in StrikeGlint.Kind.values():
		StrikeGlint.flash(stage, spot, kind).scale = Vector3.ONE * SPECK


## As malhas de body outra vez, com os materiais do arquivo: as dele já estão se desfazendo.
static func _bare_twins(body: CreatureBody) -> Array[GeometryInstance3D]:
	var twins: Array[GeometryInstance3D] = CreatureVanish.twins_of(body._meshes)

	twins.map(_bare)

	return twins


static func _bare(twin: GeometryInstance3D) -> void:
	var mesh: MeshInstance3D = twin as MeshInstance3D

	for surface in mesh.get_surface_override_material_count():
		mesh.set_surface_override_material(surface, null)


## O corpo de luz que o dash do herói deixa no ar.
static func _leave_echo(model: CharacterModel, stage: Node3D) -> void:
	var echo: DashEcho = DashEcho.new()

	stage.add_child(echo)
	echo.take(model.skeleton(), Vector3.FORWARD)
	EffectPrewarm.pass_by(echo)


static func _strike_hero(combat: PlayerCombat, stage: Node3D) -> void:
	var second: Tween = stage.create_tween()

	ShotContact.whiten(combat)
	second.tween_interval(SECOND_FLASH_AFTER)
	second.tween_callback(ShotContact.whiten.bind(combat, ArmorStrikes.tint_of(LIGHT_OF)))
