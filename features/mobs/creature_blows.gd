class_name CreatureBlows
extends RefCounted
## Quanto de um golpe chega ao corpo do bicho (Creature). O corte chega em trechos (CleaveSpell),
## cada um com o golpe inteiro em Impact.whole: do mesmo golpe o bicho leva só o dano do trecho mais
## forte, não a soma dos trechos que o alcançam. O broquel (bandido) segura o golpe de mão que vem
## de frente enquanto ele não está atacando nem aberto depois do ataque; magia passa por cima.

## Parte do golpe que passa pelo broquel.
const GUARD_SHARE_BY_SPECIES: Dictionary[Creature.Species, float] = {
	Creature.Species.BANDIT: 0.25,
}
## O broquel cobre a frente até 60° para cada lado (cosseno do ângulo).
const GUARD_COVER_COS: float = 0.5
## Golpe de mão (a espada vai até 75); as magias começam em 300 e o broquel não as segura.
const GUARD_MAX_ENERGY: float = 100.0

## O último golpe que acertou (o corte inteiro, para os trechos dele) e o dano que ele já deu.
var _blow: Impact
var _blow_damage: float = 0.0


## O broquel de creature está de frente para o golpe e erguido (fora do aviso e da abertura).
static func is_guarded(creature: Creature, impact: Impact) -> bool:
	var is_busy: bool = creature.is_winding_up() or creature.is_recovering()
	var toward_front: float = -impact.direction.dot(creature.global_basis.z)

	if not GUARD_SHARE_BY_SPECIES.has(creature.species) or is_busy:
		return false

	if impact.energy > GUARD_MAX_ENERGY:
		return false

	return toward_front >= GUARD_COVER_COS


## Dano que passa: o que este golpe ainda não deu e, segurado, só a parte do broquel.
func damage_through(creature: Creature, impact: Impact, damage: float, is_blocked: bool) -> float:
	var blow: Impact = impact.whole if impact.whole != null else impact
	var taken: float = _blow_damage if blow == _blow else 0.0
	var share: float = GUARD_SHARE_BY_SPECIES.get(creature.species, 1.0) if is_blocked else 1.0

	_blow = blow
	_blow_damage = maxf(taken, damage)

	return (damage - taken) * share
