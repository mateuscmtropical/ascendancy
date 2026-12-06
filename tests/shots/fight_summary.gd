class_name FightSummary
extends RefCounted
## Placar de uma luta de balanceamento (CreatureFight): contra quem, com que tática, quantos
## morreram e quando, quanta vida o jogador perdeu e se ele caiu.

var species: Creature.Species = Creature.Species.SLIME
var tactic: CreatureFight.Tactic = CreatureFight.Tactic.GUARD
var total: int = 0
var kills: int = 0
var seconds: float = 0.0
## Quando o último bicho caiu (o tempo para matar o bando todo, se kills == total).
var last_kill_seconds: float = 0.0
var health_lost: float = 0.0
## Parte da vida máxima perdida (apanhar de novo depois de curar conta outra vez).
var health_lost_share: float = 0.0
var has_player_died: bool = false


func has_player_won() -> bool:
	return kills == total and not has_player_died


func line() -> String:
	var outcome: String = (
		"venceu" if has_player_won() else ("caiu" if has_player_died else "tempo esgotado")
	)

	return (
		"%s %s  %d/%d  %s em %.1f s  vida perdida %.0f (%.0f%%)"
		% [
			CreatureFight.SPECIES_BY_NAME.find_key(species),
			CreatureFight.TACTIC_BY_NAME.find_key(tactic),
			kills,
			total,
			outcome,
			last_kill_seconds if has_player_won() else seconds,
			health_lost,
			health_lost_share * 100.0,
		]
	)
