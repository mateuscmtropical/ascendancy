class_name GroundBlast
extends Node
## O que uma magia de área deixa no chão e no cenário, medido pelo raio do estouro: cratera,
## queimado, fogo e fuligem. Filho da magia (o caster de tudo): some com ela, e o trabalho que
## ainda estava espalhado pelos quadros para junto. O estouro em si (som, luz, Impact) é da magia.

## O estrago passa da bola de fogo: tudo que o fogo engole quebra, e a onda ainda derruba um
## pouco além dela.
const IMPACT_SHARE: float = 1.3
## Altura do centro da explosão acima do chão.
const BLAST_HEIGHT: float = 0.6
## Cratera, queimado e fogo medidos pelo tamanho da bola de fogo (ExplosionEffect.blast_radius_of).
const CRATER_SHARE: float = BlastZones.VAPOR_SHARE
const CRATER_DEPTH_SHARE: float = 0.18
const SCORCH_SHARE: float = 1.1
## Em quantos quadros o quadrado de chão da vila é cavado, e em quantos é queimado.
const GROUND_SLICES: int = 6
const FIRE_SHARE: float = BlastZones.BURN_SHARE
## Até onde os pedaços do cenário saem chamuscados, e quanto: preto junto da explosão.
const SOOT_SHARE: float = 1.15
const SOOT_STRENGTH: float = 1.1
## Em volta de quem conjura nem o chão queima nem o fogo pega, mesmo na carga cheia.
const CASTER_SAFE_RADIUS: float = 4.0
## Capim pegando fogo (só visual, ExplosionEffect.burn_grass): corre de GRASS_FIRE_FROM até
## GRASS_FIRE_REACH vezes o raio do fogo de jogo, mas para GRASS_FIRE_CLEARANCE m antes de quem
## conjura: na carga cheia a linha de labaredas chega perto dele na tela sem nunca encostar.
const GRASS_FIRE_FROM: float = 0.6
const GRASS_FIRE_REACH: float = 1.35
const GRASS_FIRE_CLEARANCE: float = 26.0
const FIRE_SOUND: AudioStream = preload("res://art/audio/fire_loop.wav")
const FIRE_SOUND_UNIT_SIZE: float = 6.0

var _caster: Node3D


func _init(caster: Node3D) -> void:
	_caster = caster


## O Impact de um estouro de blast_radius metros em target.
static func impact_at(target: Vector3, blast_radius: float, energy: float) -> Impact:
	var impact: Impact = Impact.new(
		target + Vector3.UP * BLAST_HEIGHT, Vector3.DOWN, blast_radius * IMPACT_SHARE, energy
	)

	impact.blast_radius = blast_radius

	return impact


## Raio do estouro de impact: o que ele traz ou, vindo da explosão, o da energia; 0 se não é um.
static func radius_of(impact: Impact, context: Node3D) -> float:
	if impact.blast_radius <= 0.0 and context is ExplosionSpell:
		return ExplosionEffect.blast_radius_of(impact.energy)

	return impact.blast_radius


## De onde a onde (metros do alvo) o capim pega fogo num estouro de blast_radius metros, com quem
## conjura a caster_distance metros do alvo; (0, 0) quando não sobra lugar antes dele.
static func grass_fire_span(blast_radius: float, caster_distance: float) -> Vector2:
	var fire: float = blast_radius * FIRE_SHARE
	var outer: float = minf(fire * GRASS_FIRE_REACH, caster_distance - GRASS_FIRE_CLEARANCE)

	if outer <= 0.0:
		return Vector2.ZERO

	return Vector2(minf(fire * GRASS_FIRE_FROM, outer), outer)


## Avisa o chão que precisa se preparar (o do mundo gerado abre o chão de cratera aos poucos)
## antes de o estouro cair.
func prepare(target: Vector3, blast_radius: float) -> void:
	for ground in get_tree().get_nodes_in_group(&"blast_ground"):
		if ground.has_method(&"prepare_blast"):
			ground.prepare_blast(target, blast_radius)


## As marcas do estouro que acabou de cair em target. Chamar um quadro depois do Impact: junto com
## o cenário quebrando, travava o quadro do estrondo.
func mark(target: Vector3, blast_radius: float) -> void:
	_scorch_pieces(target, blast_radius * SOOT_SHARE)
	_scar_grounds(target, blast_radius)


## Cratera e queimado de cada chão, e o fogo por cima deles depois. O chão do mundo gerado
## (WildsScars) já tem uma fila que espalha o trabalho.
func _scar_grounds(target: Vector3, blast_radius: float) -> void:
	var crater: Vector2 = Vector2(blast_radius * CRATER_SHARE, blast_radius * CRATER_DEPTH_SHARE)
	var tree: SceneTree = get_tree()

	for ground in tree.get_nodes_in_group(&"blast_ground"):
		ground.keep_clear_of = _caster
		ground.keep_clear_radius = CASTER_SAFE_RADIUS

		if ground is BlastGround:
			await _blast_in_slices(ground, target, crater, blast_radius * SCORCH_SHARE)
		else:
			ground.dig_crater(target, crater.x, crater.y)
			ground.scorch(target, blast_radius * SCORCH_SHARE, 1.0)

		Destruction.release_unsupported(target, crater.x * BlastGround.RIM_REACH, _caster)

	for fire in tree.get_nodes_in_group(&"fire_grid"):
		await tree.process_frame
		_ignite_grid(fire, target, blast_radius)


## Uma faixa do quadrado por quadro: a explosão cheia mexe nele todo, e num quadro só isso travava o
## estrondo. O clarão cobre a demora.
func _blast_in_slices(
	ground: BlastGround, target: Vector3, crater: Vector2, scorch_radius: float
) -> void:
	var tree: SceneTree = get_tree()

	for slice in GROUND_SLICES:
		await tree.process_frame
		ground.dig_crater(target, crater.x, crater.y, Vector2i(slice, GROUND_SLICES))

	for slice in GROUND_SLICES:
		await tree.process_frame
		ground.scorch(target, scorch_radius, 1.0, Vector2i(slice, GROUND_SLICES))


func _ignite_grid(fire: Node, target: Vector3, blast_radius: float) -> void:
	fire.keep_clear_of = _caster
	fire.keep_clear_radius = CASTER_SAFE_RADIUS
	fire.ignite(target, blast_radius * FIRE_SHARE)

	# Grade que não pegou fogo nunca avisa que apagou: o som dela ficaria tocando para sempre.
	if fire.burning_cell_count() > 0:
		_play_fire_sound(target, fire)


## Fuligem nos pedaços do cenário (presos ou já voando) em volta da explosão, mais preta perto.
func _scorch_pieces(target: Vector3, radius: float) -> void:
	var reach: Impact = Impact.new(target + Vector3.UP * BLAST_HEIGHT, Vector3.DOWN, radius, 0.0)

	for piece in Destruction.find_pieces_in_reach(reach, _caster.get_world_3d()):
		var distance: float = piece.closest_point_to(reach.origin).distance_to(reach.origin)

		piece.scorch((1.0 - distance / radius) * SOOT_STRENGTH)


## Estalo do fogo no lugar da explosão, até a grade (FireGrid ou quem faz as vezes dela, como o
## WildsScars) avisar que apagou.
func _play_fire_sound(target: Vector3, fire: Node) -> void:
	var player: AudioStreamPlayer3D = AudioStreamPlayer3D.new()

	player.stream = FIRE_SOUND
	player.bus = &"Effects"
	player.unit_size = FIRE_SOUND_UNIT_SIZE
	get_tree().root.add_child(player)
	player.global_position = target
	player.play()
	fire.fire_died.connect(player.queue_free, CONNECT_ONE_SHOT)
