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
## A luta acabou (vitória, tombo ou MAX_SECONDS); antes disso a linha diz "lutando".
var is_over: bool = false


## O placar como dicionário simples (uma luta em outro processo o devolve em JSON).
func to_data() -> Dictionary:
	return {
		"species": species,
		"tactic": tactic,
		"total": total,
		"kills": kills,
		"seconds": seconds,
		"last_kill_seconds": last_kill_seconds,
		"health_lost": health_lost,
		"health_lost_share": health_lost_share,
		"has_player_died": has_player_died,
		"is_over": is_over,
	}


static func from_data(data: Dictionary) -> FightSummary:
	var summary: FightSummary = FightSummary.new()

	summary.species = int(data["species"]) as Creature.Species
	summary.tactic = int(data["tactic"]) as CreatureFight.Tactic
	summary.total = int(data["total"])
	summary.kills = int(data["kills"])
	summary.seconds = data["seconds"]
	summary.last_kill_seconds = data["last_kill_seconds"]
	summary.health_lost = data["health_lost"]
	summary.health_lost_share = data["health_lost_share"]
	summary.has_player_died = data["has_player_died"]
	summary.is_over = data["is_over"]

	return summary


func has_player_won() -> bool:
	return kills == total and not has_player_died


func line() -> String:
	var outcome: String = "lutando"

	if has_player_won():
		outcome = "venceu"
	elif has_player_died:
		outcome = "caiu"
	elif is_over:
		outcome = "tempo esgotado"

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
