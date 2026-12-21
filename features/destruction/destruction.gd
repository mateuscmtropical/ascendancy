class_name Destruction
extends RefCounted
## Regras da destruição: quanto cada material aguenta, o que um impacto quebra e o som que faz.
## Um impacto (Impact) acha os pedaços quebráveis (BreakablePiece) no alcance, solta quem recebe
## mais energia do que aguenta e, com eles, os que estavam apoiados por cima. A mesma energia
## decide o impulso dos pedaços e o volume e o grave do som.
## Rede: a quebra é só o impacto (ponto, direção, raio, energia); outro cliente refaz o mesmo
## impacto e simula o entulho por conta própria, que é só visual.

enum Substance { WOOD, PLASTER, STONE, EARTH }

const WORLD_LAYER: int = 1
const PLAYER_LAYER: int = 1 << 1
const DEBRIS_LAYER: int = 1 << 4
const BREAKABLE_LAYER: int = 1 << 5
## Energia que um pedaço comum de cada material aguenta. Soco e chute quebram madeira; pedra só
## com magia.
const RESISTANCE_BY_SUBSTANCE: Dictionary[Substance, float] = {
	Substance.WOOD: 16.0,
	Substance.PLASTER: 120.0,
	Substance.STONE: 200.0,
	Substance.EARTH: 150.0,
}
const HIT_WOOD: AudioStream = preload("res://art/audio/hit_wood.tres")
const HIT_STONE: AudioStream = preload("res://art/audio/hit_stone.tres")
const BREAK_WOOD: AudioStream = preload("res://art/audio/break_wood.tres")
const BREAK_STONE: AudioStream = preload("res://art/audio/break_stone.tres")
const KNOCK_WOOD: AudioStream = preload("res://art/audio/debris_wood.tres")
const KNOCK_STONE: AudioStream = preload("res://art/audio/debris_stone.tres")
## Golpe que não quebra, quebra e entulho batendo no chão; reboco e terra soam como pedra.
const HIT_SOUND_BY_SUBSTANCE: Dictionary[Substance, AudioStream] = {
	Substance.WOOD: HIT_WOOD,
	Substance.PLASTER: HIT_STONE,
	Substance.STONE: HIT_STONE,
	Substance.EARTH: HIT_STONE,
}
const BREAK_SOUND_BY_SUBSTANCE: Dictionary[Substance, AudioStream] = {
	Substance.WOOD: BREAK_WOOD,
	Substance.PLASTER: BREAK_STONE,
	Substance.STONE: BREAK_STONE,
	Substance.EARTH: BREAK_STONE,
}
const KNOCK_SOUND_BY_SUBSTANCE: Dictionary[Substance, AudioStream] = {
	Substance.WOOD: KNOCK_WOOD,
	Substance.PLASTER: KNOCK_STONE,
	Substance.STONE: KNOCK_STONE,
	Substance.EARTH: KNOCK_STONE,
}
## Faixa de energia que o som cobre: de um soco fraco a uma magia cheia.
const QUIET_ENERGY: float = 20.0
const LOUD_ENERGY: float = 3000.0
const QUIET_VOLUME_DB: float = -16.0
const LOUD_VOLUME_DB: float = -2.0
## Quanto mais forte, mais grave; pouco, porque o peso já está nos próprios sons (sub-grave,
## cauda) e tocar devagar demais embota o estalo do ataque.
const QUIET_PITCH: float = 1.1
const LOUD_PITCH: float = 0.88
## Golpe forte se ouve de longe.
const QUIET_UNIT_SIZE: float = 4.0
const LOUD_UNIT_SIZE: float = 40.0
const SOUND_BUS: StringName = &"Effects"
## Sons de entulho batendo ao mesmo tempo; passou disso, o pedaço cai calado.
const MAX_KNOCK_VOICES: int = 6
## Pedaços soltos na cena; passou disso, os mais velhos somem primeiro.
const MAX_LOOSE_PIECES: int = 260
const MAX_QUERY_RESULTS: int = 512
## Tempo sem novos golpes até o cenário fora da vila voltar ao normal.
## Câmeras que tremem com as explosões (método shake(0 a 1)).
const SHAKE_GROUP: StringName = &"camera_shake"
## Até onde uma explosão cheia ainda treme a câmera, e a velocidade com que o tranco chega.
const SHAKE_REACH: float = 620.0
const SHAKE_SPEED: float = 340.0
const REGROW_SECONDS: float = 60.0
const RESTORABLE_GROUP: StringName = &"restorable"
## Quem quebra por conta própria o que não é BreakablePiece (as plantas do mundo gerado): recebe
## cada impacto em take_world_impact(impact, context).
const WORLD_IMPACT_GROUP: StringName = &"world_impact"

static var _knock_voices: int = 0
static var _loose_pieces: Array[BreakablePiece] = []
## Tique de física em que cada pedaço de _loose_pieces se soltou, na mesma ordem.
static var _loose_ticks: PackedInt64Array = PackedInt64Array()
static var _is_expiry_due: bool = false


## Um impacto assim deve vir daqui a pouco (a magia que carrega já sabe onde cai): quem faz muita
## conta por golpe (WildsBreakables) já vai fazendo em foresee_world_impact(impact, context).
static func foresee(impact: Impact, context: Node3D) -> void:
	context.get_tree().call_group(WORLD_IMPACT_GROUP, &"foresee_world_impact", impact, context)


## Aplica o impacto ao cenário em volta e toca o som dele. Devolve quantos pedaços soltou.
## Chamar no passo de física (consulta o espaço físico).
static func strike(impact: Impact, context: Node3D) -> int:
	var pieces: Array[BreakablePiece] = find_pieces_in_reach(impact, context.get_world_3d())
	var broken: Array[BreakablePiece] = []
	var loudest_hit: BreakablePiece = null
	var loudest_energy: float = 0.0

	context.get_tree().call_group(WORLD_IMPACT_GROUP, &"take_world_impact", impact, context)

	for piece in pieces:
		var energy: float = piece.energy_from(impact)

		# Entulho solto empurrado já soa ao bater no chão; o som do golpe é de quem estava preso.
		if not piece.is_loose and energy > loudest_energy:
			loudest_hit = piece
			loudest_energy = energy

		if piece.take_impact(impact):
			broken.append(piece)

	_release_supported(broken, context.get_world_3d())
	_play_strike_sound(impact, loudest_hit, broken, context)

	return broken.size()


## Pedaços quebráveis (presos ou soltos) que o alcance do impacto toca.
static func find_pieces_in_reach(impact: Impact, world: World3D) -> Array[BreakablePiece]:
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	var found: Array[BreakablePiece] = []
	var hits: Array[Dictionary]

	query.shape = _reach_shape(impact)
	query.transform = _reach_transform(impact)
	query.collision_mask = BREAKABLE_LAYER
	hits = world.direct_space_state.intersect_shape(query, MAX_QUERY_RESULTS)

	for hit in hits:
		var piece: BreakablePiece = hit.collider as BreakablePiece

		if piece != null:
			found.append(piece)

	return found


## Treme as câmeras perto de origin: mais forte com a energia, mais fraco com a distância, e o
## tranco chega atrasado pela distância como o som.
static func shake_cameras(origin: Vector3, energy: float, context: Node) -> void:
	var loudness: float = loudness_of(energy)
	var reach: float = SHAKE_REACH * loudness ** 3.0

	for camera in context.get_tree().get_nodes_in_group(SHAKE_GROUP):
		var distance: float = (camera as Node3D).global_position.distance_to(origin)
		var amount: float = loudness * (1.0 - clampf(distance / maxf(reach, 0.001), 0.0, 1.0))

		if amount > 0.0:
			_shake_later(camera, amount, distance / SHAKE_SPEED)


static func _shake_later(camera: Node, amount: float, delay: float) -> void:
	await camera.get_tree().create_timer(delay, false).timeout

	if is_instance_valid(camera):
		camera.call(&"shake", amount)


## O chão afundou (cratera): o que estava preso em cima dele dentro de radius e perdeu todo o apoio
## cai. Espera um quadro de física para a colisão nova do chão valer.
static func release_unsupported(center: Vector3, radius: float, context: Node3D) -> void:
	var world: World3D = context.get_world_3d()
	var reach: Impact = Impact.new(center, Vector3.DOWN, radius, 0.0)

	await context.get_tree().physics_frame

	for piece in find_pieces_in_reach(reach, world):
		if not piece.is_loose and not piece.rests_on_frozen_piece(world):
			piece.break_free()


## Chão embaixo de spot (até probe metros acima e abaixo): o que tem colisão ali ou, longe de quem
## joga, onde os pedaços do mundo não têm, a altura dada pelo chão do grupo `blast_ground`. Sem
## chão, um ponto infinito.
static func ground_under(spot: Vector3, probe: float, context: Node3D) -> Vector3:
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		spot + Vector3.UP * probe, spot + Vector3.DOWN * probe, WORLD_LAYER
	)
	var hit: Dictionary = context.get_world_3d().direct_space_state.intersect_ray(query)

	if not hit.is_empty():
		return hit.position

	for ground in context.get_tree().get_nodes_in_group(&"blast_ground"):
		if ground.covers(spot):
			return Vector3(spot.x, ground.height_at(spot), spot.z)

	return Vector3.INF


## 0 a 1: onde a energia cai entre um soco fraco e uma magia cheia (escala de ouvido, logarítmica).
static func loudness_of(energy: float) -> float:
	var span: float = log(LOUD_ENERGY / QUIET_ENERGY)

	return clampf(log(maxf(energy, 0.001) / QUIET_ENERGY) / span, 0.0, 1.0)


## Toca um som solto no mundo, no volume e no grave da energia; o nó some quando o som acaba.
static func play_sound_at(
	stream: AudioStream, position: Vector3, energy: float, context: Node
) -> AudioStreamPlayer3D:
	var player: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
	var loudness: float = loudness_of(energy)

	player.stream = stream
	player.bus = SOUND_BUS
	player.volume_db = lerpf(QUIET_VOLUME_DB, LOUD_VOLUME_DB, loudness)
	player.pitch_scale = lerpf(QUIET_PITCH, LOUD_PITCH, loudness)
	player.unit_size = lerpf(QUIET_UNIT_SIZE, LOUD_UNIT_SIZE, loudness)
	player.finished.connect(player.queue_free)
	context.get_tree().root.add_child(player)
	player.global_position = position
	player.play()

	return player


## Sobe o som de player em db acima do normal, com o teto (max_db, 3 dB por padrão) junto para
## não cortar; o limitador do Master segura o pico.
static func boost(player: AudioStreamPlayer3D, db: float) -> AudioStreamPlayer3D:
	player.volume_db += db
	player.max_db = maxf(player.max_db, player.volume_db)

	return player


## Batida de entulho no chão, se ainda houver voz livre.
static func play_knock(
	substance: Substance, position: Vector3, energy: float, context: Node
) -> void:
	var player: AudioStreamPlayer3D

	if _knock_voices >= MAX_KNOCK_VOICES:
		return

	_knock_voices += 1
	player = play_sound_at(KNOCK_SOUND_BY_SUBSTANCE[substance], position, energy, context)
	player.tree_exited.connect(_free_knock_voice)


## Conta um pedaço que acabou de se soltar; os mais velhos somem se passar do limite, e cada um
## some BreakablePiece.LOOSE_SECONDS depois de se soltar.
static func register_loose(piece: BreakablePiece) -> void:
	_loose_pieces.append(piece)
	_loose_ticks.append(Engine.get_physics_frames())
	_expire_later(piece.get_tree())

	while _loose_pieces.size() > MAX_LOOSE_PIECES:
		_fade_oldest()


## O pedaço some: sai da conta dos soltos, para de colidir, a malha encolhe e ele sai
## (BreakablePiece.leave).
static func fade_out(piece: BreakablePiece) -> void:
	if not piece.is_fading:
		forget_loose(piece)
		_shrink_away(piece)


static func _shrink_away(piece: BreakablePiece) -> void:
	var tween: Tween

	if piece.is_fading:
		return

	piece.is_fading = true
	piece.collision_layer = 0
	piece.collision_mask = 0
	tween = piece.create_tween().set_parallel()

	# Só a malha encolhe: forma de colisão com escala zero é inválida no Jolt.
	for child in piece.get_children():
		if child is VisualInstance3D:
			tween.tween_property(child, "scale", Vector3.ONE * 0.01, BreakablePiece.FADE_SECONDS)

	tween.chain().tween_callback(piece.leave)


static func forget_loose(piece: BreakablePiece) -> void:
	var index: int = _loose_pieces.find(piece)

	if index >= 0:
		_loose_pieces.remove_at(index)
		_loose_ticks.remove_at(index)


static func loose_piece_count() -> int:
	return _loose_pieces.size()


## Os pedaços soltos na cena agora (não mexer na lista).
static func loose_pieces() -> Array[BreakablePiece]:
	return _loose_pieces


## Restaura todo o cenário destrutível na hora: estruturas inteiras, chão liso, fogo apagado
## e entulho solto removido.
static func restore_world(tree: SceneTree) -> void:
	var restorables: Array[Node]
	var loose_snapshot: Array[BreakablePiece]

	if tree == null:
		return

	restorables = tree.get_nodes_in_group(RESTORABLE_GROUP)
	loose_snapshot = _loose_pieces.duplicate()

	for restorable in restorables:
		# Quem já saiu da cena nesta mesma volta (chão de cratera que o dono fechou) não volta.
		if is_instance_valid(restorable) and restorable.is_inside_tree():
			restorable.call(&"restore")

	for piece in loose_snapshot:
		if not is_instance_valid(piece) or not piece.is_inside_tree():
			continue

		piece.queue_free()

		if piece.get_parent() != null:
			piece.get_parent().remove_child(piece)

	_loose_pieces.clear()
	_loose_ticks.clear()


static func _fade_oldest() -> void:
	var oldest: BreakablePiece = _loose_pieces.pop_front()

	_loose_ticks.remove_at(0)

	# Já saiu da conta: procurar por ele de novo na lista é o que fade_out faria a mais.
	if is_instance_valid(oldest):
		_shrink_away(oldest)


## Um timer só para todos os soltos (eram centenas numa explosão, um por pedaço): toca quando o
## mais velho faz LOOSE_SECONDS e então espera o seguinte. A idade conta em tiques de física.
static func _expire_later(tree: SceneTree) -> void:
	var age: float

	if _is_expiry_due or _loose_pieces.is_empty():
		return

	age = float(Engine.get_physics_frames() - _loose_ticks[0]) / Engine.physics_ticks_per_second
	_is_expiry_due = true
	tree.create_timer(maxf(BreakablePiece.LOOSE_SECONDS - age, 0.0)).timeout.connect(
		_expire.bind(tree)
	)


static func _expire(tree: SceneTree) -> void:
	var loose_ticks: int = roundi(BreakablePiece.LOOSE_SECONDS * Engine.physics_ticks_per_second)
	var newest_due: int = Engine.get_physics_frames() - loose_ticks

	_is_expiry_due = false

	while not _loose_pieces.is_empty() and _loose_ticks[0] <= newest_due:
		_fade_oldest()

	_expire_later(tree)


static func _free_knock_voice() -> void:
	_knock_voices = maxi(_knock_voices - 1, 0)


## Solta, de baixo para cima, o que perdeu o apoio: cada pedaço solto larga os presos que estavam
## sentados nele, e a física decide quem cai e quem fica equilibrado.
static func _release_supported(released: Array[BreakablePiece], world: World3D) -> void:
	var queue: Array[BreakablePiece] = released.duplicate()

	while not queue.is_empty():
		var piece: BreakablePiece = queue.pop_back()

		queue.append_array(piece.release_pieces_on_top(world))


static func _play_strike_sound(
	impact: Impact, loudest_hit: BreakablePiece, broken: Array[BreakablePiece], context: Node3D
) -> void:
	var sound_by_substance: Dictionary[Substance, AudioStream] = BREAK_SOUND_BY_SUBSTANCE
	var substance: Substance

	if loudest_hit == null:
		return

	if broken.is_empty():
		sound_by_substance = HIT_SOUND_BY_SUBSTANCE

	substance = loudest_hit.substance
	play_sound_at(sound_by_substance[substance], impact.origin, impact.energy, context)


static func _reach_shape(impact: Impact) -> Shape3D:
	if impact.length <= 0.0:
		var sphere: SphereShape3D = SphereShape3D.new()

		sphere.radius = impact.radius

		return sphere

	if impact.half_width > 0.0:
		var slab: BoxShape3D = BoxShape3D.new()

		slab.size = Vector3(
			(impact.half_width + impact.radius) * 2.0,
			impact.length + impact.radius * 2.0,
			impact.radius * 2.0
		)

		return slab

	var capsule: CapsuleShape3D = CapsuleShape3D.new()

	capsule.radius = impact.radius
	capsule.height = impact.length + impact.radius * 2.0

	return capsule


## A cápsula do Godot fica em pé (eixo Y): deita no comprimento do corte, centrada nele (a
## laje do corte largo também: x de lado, y ao longo, z para cima).
static func _reach_transform(impact: Impact) -> Transform3D:
	var center: Vector3 = impact.origin + impact.direction * impact.length / 2.0
	var side: Vector3 = impact.side_axis()
	var basis: Basis

	if impact.length <= 0.0:
		return Transform3D(Basis.IDENTITY, impact.origin)

	if side.length_squared() < 0.0001:
		side = Vector3.RIGHT

	basis = Basis(side.normalized(), impact.direction, side.cross(impact.direction).normalized())

	return Transform3D(basis.orthonormalized(), center)
