class_name CreatureArcher
extends RefCounted
## Caça do arqueiro do bando de goblins (Creature.is_archer): se afasta de quem chega perto, chega
## até o alcance e atira (os tiros são do repertório dele, GoblinArts e ArmorArts). Separado do
## Creature para o arquivo dele caber no limite de linhas.

## Atira de até ARROW_RANGE e se afasta se o jogador chega mais perto que ARCHER_KEEP.
const ARROW_ENERGY: float = 20.0
const ARROW_RANGE: float = 25.0
const ARCHER_KEEP: float = 12.0
## Encurralado (o jogador colado), o arqueiro para de recuar e briga de perto: recuando sempre, ele
## sai do alcance de todo corte e a luta nunca acabava.
const ARCHER_CORNERED: float = 2.5
const ARROW_HEIGHT: float = 1.0
## O quanto o goblin mira adiante de quem anda (1 = acerta quem segue reto). A flecha só fere quem
## ela toca: mirando onde ele está, bastava andar de lado para nenhuma pegar. Menos que 1, e só o
## passo do instante do tiro, deixa quem rola ou muda de rumo escapar.
const LEAD: float = 0.7


## O peito do jogador, adiantado pelo passo dele enquanto a flecha voa.
static func aim_at(creature: Creature) -> Vector3:
	var chest: Vector3 = creature.prey.global_position + Vector3.UP * ARROW_HEIGHT
	var walker: CharacterBody3D = creature.prey as CharacterBody3D
	var step: Vector3

	if walker == null or creature.tactics != null:
		return chest

	step = walker.velocity * Vector3(1.0, 0.0, 1.0)

	return chest + step * LEAD * creature.global_position.distance_to(chest) / CreatureArrow.SPEED


## Põe shot no ar em from (do mundo), ao lado de quem atira. O bando pode estar num nó longe da
## origem: o dos salões do castelo fica lá embaixo com eles (KeepDoor.DEPTH), e com from no lugar da
## posição dentro dele o tiro nascia fora da masmorra (o dono, 01/01: "o projétil não sai").
static func let_fly(shot: Node3D, shooter: Node3D, from: Vector3) -> void:
	var beside: Node3D = shooter.get_parent() as Node3D

	shot.position = from if beside == null else beside.to_local(from)
	shooter.get_parent().add_child(shot)


static func hunt(creature: Creature, delta: float) -> void:
	var to_prey: Vector3 = creature.prey.global_position - creature.global_position
	var distance: float = Vector2(to_prey.x, to_prey.z).length()
	var walk: float = CreatureStats.SPEED_BY_SPECIES[creature.species].x
	var run: float = CreatureStats.SPEED_BY_SPECIES[creature.species].y

	to_prey.y = 0.0

	if creature._cooldown <= 0.0 and creature._artist.opens(delta):
		return

	if distance < ARCHER_CORNERED:
		creature._hunt_close(delta)

		return

	if distance < ARCHER_KEEP:
		creature._move_along(-to_prey, walk * 2.0, delta, false)
		creature._face(to_prey, delta)

		return

	if distance > ARROW_RANGE:
		creature._move_along(to_prey, run, delta)

		return

	creature._face(to_prey, delta)
