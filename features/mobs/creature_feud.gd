class_name CreatureFeud
extends RefCounted
## Bicho que caça bicho, com o herói perto ou não: o slime grande que passeia e sente um lobo ou um
## javali vai atrás dele, e a presa e o bando dela brigam de volta. Usa a mesma caça e os mesmos
## golpes de sempre (Creature, CreatureArtist): só troca quem é a presa (Creature.prey) enquanto
## dura. Quem apanha do herói larga a briga e se vira para ele; quem o vê de perto, só depois dela.
## O que um bicho mata não dá experiência nem saque (CreatureBlows.credit_kill).
## Pedido do dono (24/12): slimes atacarem lobos e javalis. Números do Claude.

## Quem caça quem.
const QUARRY_BY_SPECIES: Dictionary[Creature.Species, Array] = {
	Creature.Species.SLIME_BRUTE: [Creature.Species.WOLF, Creature.Species.BOAR],
}
## De quão longe ele sente a presa (m), e de quanto em quanto tempo procura (s).
const SCENT: float = 26.0
const LOOK_SECONDS: float = 1.4
## Depois de uma caçada, farto, deixa os outros em paz por isto (s).
const SATED_SECONDS: Vector2 = Vector2(45.0, 110.0)
## Quem caça sente menos o golpe da presa: a caçada quase sempre acaba com a presa no chão.
const HIDE_SHARE: float = 0.4
## E a presa aguenta mais que contra o herói: a briga dura o bastante para ser vista.
const QUARRY_SHARE: float = 0.55
## Presa que ele não alcança em tanto tempo (s), cercada ou do outro lado da água, ele larga.
const PATIENCE: float = 60.0
## Parte da vida que ele recobra comendo o que caçou.
const MEAL: float = 0.35

var _creature: Creature
var _hero: Node3D
var _foe: Creature
var _is_on: bool = false
var _is_hunter: bool = false
var _look_left: float = 0.0
var _since: float = 0.0


func _init(creature: Creature) -> void:
	_creature = creature
	_look_left = creature._random.randf() * LOOK_SECONDS


## Brigando com outro bicho agora.
func is_on() -> bool:
	return _is_on


func foe() -> Creature:
	return _foe if is_instance_valid(_foe) else null


## Passeando: sente uma presa por perto e sai atrás dela. Quem mora cercado (a aldeia) não caça.
func seeks(delta: float) -> bool:
	var quarry: Creature

	if not QUARRY_BY_SPECIES.has(_creature.species) or _creature.pen.has_area():
		return false

	_look_left -= delta

	if _look_left > 0.0:
		return false

	_look_left = LOOK_SECONDS
	quarry = _nearest()

	if quarry == null:
		return false

	_is_hunter = true
	call_pack(quarry)
	quarry._feud.call_pack(_creature)

	return true


## Ele e quem do bando dele passeia se viram contra other: a matilha contra quem a caça, os slimes
## pequenos atrás da presa do grande.
func call_pack(other: Creature) -> void:
	turn_on(other)

	for member in _creature.group:
		if member != _creature and is_instance_valid(member) and not member.vitals.is_dead():
			if member.mood() == Creature.Mood.WANDER:
				member._feud.turn_on(other)


## A presa dele passa a ser other.
func turn_on(other: Creature) -> void:
	if not _is_on:
		_hero = _creature.prey

	_is_on = true
	_since = 0.0
	_foe = other
	_swap(other)
	_creature._mood = Creature.Mood.HUNT


## Cada quadro, antes de tudo: a briga acaba quando o outro cai, some ou foge para longe.
func tick(delta: float) -> void:
	if not _is_on:
		return

	_since += delta

	if not is_instance_valid(_foe) or not _foe.is_inside_tree():
		_end(Creature.Mood.WANDER)
	elif _foe.vitals.is_dead():
		if _is_hunter:
			_creature.vitals.restore(
				Vitals.Pool.HEALTH, MEAL * _creature.vitals.maximum(Vitals.Pool.HEALTH)
			)

		_end(Creature.Mood.WANDER)
	elif _since > PATIENCE:
		_end(Creature.Mood.GO_HOME)
	elif _creature.mood() in [Creature.Mood.GO_HOME, Creature.Mood.WANDER]:
		_end(_creature.mood())


## O herói bateu nele: a briga com o outro fica para depois.
func drop() -> void:
	if _is_on:
		_end(_creature.mood())


## O acerto strike (alcance e arco já no tamanho dele, energia pronta) no outro bicho.
func bite(strike: Vector4) -> void:
	var way: Vector3
	var reach: float

	if not _is_on or not is_instance_valid(_foe):
		return

	way = _creature._flat(_foe.global_position - _creature.global_position)
	reach = strike.z + _foe.body_size().x

	if way.length() > reach:
		return

	if strike.w < 360.0 and _creature.global_basis.z.angle_to(way) > deg_to_rad(strike.w * 0.5):
		return

	_foe._feud.suffer(Vitals.damage_from_energy(strike.y), _creature)


## O que ele jogou estourou em spot (BogGlob).
func burst(spot: Vector3, radius: float, energy: float) -> void:
	if not _is_on or not is_instance_valid(_foe):
		return

	if _creature._flat(_foe.global_position - spot).length() <= radius + _foe.body_size().x:
		_foe._feud.suffer(Vitals.damage_from_energy(energy), _creature)


## Levou de outro bicho.
func suffer(damage: float, biter: Creature) -> void:
	if _creature.vitals.is_dead():
		return

	_creature._last_striker = biter
	_creature._was_burned = false
	_creature._body.show_hit()
	_creature.vitals.take_damage(damage * (HIDE_SHARE if _is_hunter else QUARRY_SHARE))
	_creature._stagger(false)

	if not _is_on and _creature.mood() == Creature.Mood.WANDER:
		call_pack(biter)


func _nearest() -> Creature:
	var nearest: Creature = null
	var least: float = SCENT
	var kinds: Array = QUARRY_BY_SPECIES[_creature.species]

	for node in _creature.get_tree().get_nodes_in_group(Destruction.WORLD_IMPACT_GROUP):
		var other: Creature = node as Creature

		if other == null or other is Boss or not other.species in kinds:
			continue

		var away: float = other.global_position.distance_to(_creature.global_position)

		if away < least and other.mood() == Creature.Mood.WANDER and not other.vitals.is_dead():
			nearest = other
			least = away

	return nearest


func _end(mood: Creature.Mood) -> void:
	_creature._artist.drop()
	_swap(_hero)
	_hero = null
	_foe = null
	_is_on = false
	_creature._mood = mood

	if _is_hunter:
		_look_left = _creature._random.randf_range(SATED_SECONDS.x, SATED_SECONDS.y)
		_is_hunter = false


func _swap(prey: Node3D) -> void:
	_creature.prey = prey
	_creature._artist.forget_prey()
	_creature._is_closing = false
