class_name RoadMeeting
extends Node3D
## Um encontro na estrada de pé no mundo, perto do jogador (RoadLife o acorda e o desfaz). Quem
## herda monta a cena no _build e diz ao calendário o que o jogador fez (_decide).

signal decided(outcome: StringName)

const HAIR: Array[Color] = PlaceCrew.HAIR_COLORS

var met: RoadCalendar.Meeting
var calendar: RoadCalendar
var ground: RoadGround
var listener: Node3D

var _foes: Array[Creature] = []


static func of(meeting: RoadCalendar.Meeting) -> RoadMeeting:
	match meeting.kind:
		RoadCalendar.Kind.AMBUSH:
			return RoadAmbush.new()
		RoadCalendar.Kind.TOLL:
			return RoadToll.new()
		RoadCalendar.Kind.GETAWAY:
			return RoadGetaway.new()

	return RoadSplinter.new()


func _ready() -> void:
	name = "Meeting_%d_%d" % [met.stretch, met.shift]
	_build(calendar.outcome_of(met))


func foes() -> Array[Creature]:
	return _foes


## Os que estão brigando não somem na frente do jogador.
func is_busy() -> bool:
	return _foes.any(func(foe: Creature) -> bool: return foe.prey != null)


func _build(_outcome: StringName) -> void:
	pass


func _decide(outcome: StringName) -> void:
	calendar.outcomes[met.id()] = outcome
	decided.emit(outcome)


## O rumo da estrada no ponto do encontro.
func _heading() -> Vector2:
	return met.line.heading_at(met.travelled)


## Uma peça no chão do mundo, virada para `toward`.
func _set_down(goods: String, spot: Vector2, toward: Vector2) -> Node3D:
	var model: Node3D = RoadGoods.piece(
		goods, Transform3D(Basis(Vector3.UP, atan2(toward.x, toward.y)), ground.at(spot))
	)

	add_child(model)

	return model


## Um inimigo que ainda não viu ninguém: sem presa, fica por ali.
func _add_foe(species: Creature.Species, spot: Vector2, toward: Vector2) -> Creature:
	var foe: Creature = Creature.new()

	foe.species = species

	return _enlist(foe, spot, toward)


## Põe `foe` no mundo e no bando.
func _enlist(foe: Creature, spot: Vector2, toward: Vector2) -> Creature:
	foe.ground = ground.height
	foe.is_water = ground.is_water
	foe.group = _foes
	foe.position = ground.at(spot)
	foe.rotation.y = atan2(toward.x, toward.y)
	foe.home = foe.position
	foe.home_yaw = foe.rotation.y
	foe.died.connect(_on_foe_died)
	_foes.append(foe)
	add_child(foe)

	return foe


func _set_on_hero() -> void:
	for foe in _foes:
		if foe.prey == null:
			foe.prey = listener
			foe.alert()


func _on_foe_died(foe: Creature) -> void:
	_foes.erase(foe)

	if _foes.is_empty():
		_on_all_down()


func _on_all_down() -> void:
	pass


## Metros do herói ao ponto do encontro, no chão.
func _hero_away() -> float:
	return Vector2(listener.global_position.x, listener.global_position.z).distance_to(met.spot)


func _new_person(body: int, spot: Vector2, toward: Vector2, pose: StringName) -> RoadWalker:
	var person: RoadWalker = BeatWalker.new_walker(RoadWalker) as RoadWalker
	var bodies: Array[PackedScene] = VillageFolk.BODIES

	person.body_scene = bodies[body % bodies.size()]
	person.hair_color = HAIR[body % HAIR.size()]
	person.ground = ground.height
	person.gives_way_to = listener
	person.idle_animation = pose
	person.position = ground.at(spot)
	person.rotation.y = atan2(toward.x, toward.y)
	person.ready.connect(
		VillageFolk._dress.bind(person, VillageFolk.DYES[body % VillageFolk.DYES.size()])
	)
	add_child(person)

	return person
