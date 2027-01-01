class_name ArmorRank
extends RefCounted
## O grau de uma armadura viva: quanto mais fundo no castelo ela guarda, mais vida tem, mais dói o
## golpe dela, menos ela espera entre uma cadeia e outra, mais o escudo aguenta, menos ela fica
## aberta, mais vale derrubá-la e mais cuidado é o aço dela (ArmorFinish). Pedido do dono (01/01):
## as armaduras vão ficando mais fortes conforme se chega ao fim da masmorra, e as de fora são as
## mais fracas. A vida é de quem encontra um herói de nível 1: a dela acompanha o nível dele, como a
## do Aldric, senão no nível 7 três golpes bastavam (o dono, 01/01). Sem grau (ArmorTactics.rank
## nulo) vale a espécie. Números do Claude, medidos com o duelo (armor_duel.gd) e com a luta do
## piloto dos filmes (keep_halls_film.gd).

## Da mais fraca, diante do portão, à última sala antes do trono.
enum Grade { RUSTED, SWORN, GRAVEBOUND, GILDED, STARBOUND }

## Vezes o da espécie: health, a vida; blow, a força de golpe e tiro; rest, a pausa entre cadeias;
## worth, a experiência; size, o corpo. Da guarda (ArmorGuard): guard, quantos golpes leves o escudo
## aguenta; open, por quantos segundos depois da cadeia ela o estuda, aberta; nerve, a chance de ela
## responder a quem martela o escudo e de entrar no golpe de quem a ataca.
const TABLE: Dictionary[Grade, Dictionary] = {
	Grade.RUSTED:
	{
		"title": "Rusted Armor",
		"health": 1.15,
		"blow": 0.5,
		"rest": 1.6,
		"guard": 1.0,
		"open": 2.6,
		"nerve": 0.0,
		"worth": 0.5,
		"size": 0.97,
	},
	Grade.SWORN:
	{
		"title": "Sworn Armor",
		"health": 1.9,
		"blow": 0.85,
		"rest": 1.1,
		"guard": 3.0,
		"open": 2.2,
		"nerve": 0.3,
		"worth": 1.0,
		"size": 1.0,
	},
	Grade.GRAVEBOUND:
	{
		"title": "Gravebound Armor",
		"health": 2.1,
		"blow": 1.05,
		"rest": 1.0,
		"guard": 3.0,
		"open": 2.1,
		"nerve": 0.4,
		"worth": 1.2,
		"size": 1.0,
	},
	Grade.GILDED:
	{
		"title": "Gilded Armor",
		"health": 2.4,
		"blow": 1.15,
		"rest": 0.95,
		"guard": 3.5,
		"open": 2.0,
		"nerve": 0.5,
		"worth": 1.4,
		"size": 1.02,
	},
	Grade.STARBOUND:
	{
		"title": "Starbound Armor",
		"health": 2.8,
		"blow": 1.35,
		"rest": 0.8,
		"guard": 4.0,
		"open": 1.8,
		"nerve": 0.6,
		"worth": 1.7,
		"size": 1.05,
	},
}
## Esta parte da vida do grau: quem luta de longe tem o corpo mais leve; a assassina, sem escudo e
## sempre ao alcance dele, aguenta mais, senão caía em quatro golpes.
const FRAME_BY_ROLE: Dictionary[String, float] = {
	ArmorTactics.ASSASSIN: 1.2,
	ArmorTactics.ARCHER: 0.65,
	ArmorTactics.MAGE: 0.65,
}

static var _ranks: Dictionary[Grade, ArmorRank] = {}

var grade: Grade
## O nome que aparece sobre ela na trava de mira.
var title: String
var health: float
var blow: float
var rest: float
var guard: float
var open: float
var nerve: float
var worth: float
var size: float


## O mesmo objeto para todas as armaduras do grau.
static func of(asked: Grade) -> ArmorRank:
	if not _ranks.has(asked):
		var rank: ArmorRank = ArmorRank.new()

		rank.grade = asked

		for field: String in TABLE[asked]:
			rank.set(field, TABLE[asked][field])

		_ranks[asked] = rank

	return _ranks[asked]


## O grau do bicho (null para quem não tem).
static func held_by(creature: Creature) -> ArmorRank:
	return creature.tactics.rank if creature.tactics != null else null


## Vida, tamanho e nome do grau, com o corpo já montado e antes de ele ser posto na escala. Nasce no
## nível do herói que a encontra: o que ele subir daqui em diante já é vantagem dele.
func settle_on(creature: Creature) -> void:
	var full: float = (
		CreatureStats.HEALTH_BY_SPECIES[creature.species]
		* health
		* FRAME_BY_ROLE.get(creature.tactics.role, 1.0)
	)

	if creature.prey != null:
		full *= HeroLevel.damage_scale(HeroLevel.met_by(creature.prey, 1))

	creature.vitals.max_by_pool = {Vitals.Pool.HEALTH: full}
	creature.vitals.refill()
	creature.size *= size
	creature._body._name_tag.text = title
