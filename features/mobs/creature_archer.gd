class_name CreatureArcher
extends RefCounted
## Caça do arqueiro do bando de goblins (Creature.is_archer): se afasta de quem chega perto, chega
## até o alcance e atira. Separado do Creature para o arquivo dele caber no limite de linhas.

## Atira de até ARROW_RANGE e se afasta se o jogador chega mais perto que ARCHER_KEEP.
const ARROW_ENERGY: float = 20.0
const ARROW_RANGE: float = 25.0
const ARCHER_KEEP: float = 12.0
## Encurralado (o jogador colado), o arqueiro para de recuar e briga de perto: recuando sempre, ele
## sai do alcance de todo corte e a luta nunca acabava.
const ARCHER_CORNERED: float = 2.5
const ARROW_COOLDOWN: float = 2.6
const ARROW_HEIGHT: float = 1.0


static func hunt(creature: Creature, delta: float) -> void:
	var to_prey: Vector3 = creature.prey.global_position - creature.global_position
	var distance: float = Vector2(to_prey.x, to_prey.z).length()
	var walk: float = CreatureStats.SPEED_BY_SPECIES[creature.species].x
	var run: float = CreatureStats.SPEED_BY_SPECIES[creature.species].y

	to_prey.y = 0.0

	if distance < ARCHER_CORNERED:
		creature._hunt_close(delta)

		return

	if distance < ARCHER_KEEP:
		creature._move_along(-to_prey, walk * 2.0, delta)
		creature._face(to_prey, delta)

		return

	if distance > ARROW_RANGE:
		creature._move_along(to_prey, run, delta)

		return

	creature._face(to_prey, delta)

	# Na masmorra há parede: sem ver o herói, não atira nela.
	if creature.tactics != null and not ArmorTactics.sees(creature):
		return

	if creature._cooldown <= 0.0:
		_shoot(creature)


static func _shoot(creature: Creature) -> void:
	var from: Vector3 = (
		creature.global_position + Vector3.UP * ARROW_HEIGHT + creature.global_basis.z * 0.5
	)
	var target: Vector3 = creature.prey.global_position + Vector3.UP * ARROW_HEIGHT

	creature._cooldown = ARROW_COOLDOWN
	creature._body.shoot()
	creature._voice.sound(CreatureVoice.Phase.BOWSTRING)
	CreatureArrow.loose(creature, from, target, ARROW_ENERGY)
