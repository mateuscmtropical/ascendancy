class_name ArtBook
extends RefCounted
## O repertório de cada bicho comum que luta (CreatureArtist): os golpes, quantos ele liga numa
## cadeia e a chance de seguir. As tabelas ficam por família: BeastArts (lobo e javali),
## GoblinArts, SlimeArts, BladeArts (quem tem o corpo do herói), ArmorArts e ArmorShotArts (a
## armadura viva por classe), ShellArts (Linkmite, Shelltick), JawArts (Lockjaw), WingArts
## (Gloamwing), BellArts (Brinebell), WormArts (Delvemaw), HoarArts (Hoarskull) e CapArts (Murkcap).
## Números do Claude; a dificuldade do conjunto é medida em test_creature_balance.
##
## Do livro: chain, quantos golpes ele liga; go_on, a chance de seguir; rest, a espera até a próxima
## cadeia (senão, CreatureStats.COOLDOWN_BY_SPECIES); baked, a biblioteca de poses; gaits, os passos
## que vêm nela; power, a parte
## da energia da espécie que vale 1 nos acertos: quem bate mais vezes bate mais leve.
##
## Um golpe:
## - strikes: um Vector4 por acerto: segundo, parte da energia da espécie (CreatureStats), alcance
##   em metros no tamanho 1 e arco em graus; vazio, é só passo (recuo, ameaça);
## - recover: do último acerto até ele voltar à guarda; range: de que distância sai;
## - pace: quantas vezes mais rápido ele corre que os tempos escritos (os das poses do chefe);
## - from, link: em que segundo começa quando abre, e quando sai ligado de outro golpe;
## - steps, stop, hop: avanços, a quanto do herói param e o salto, como no BossCatalog; stops e
##   hops, um por avanço;
## - then: os golpes que saem dele; carry: do último acerto até o ligado;
## - clip, clips, heavy: como se mostra (ArtBody); squash, spin, rear: o corpo que amassa, o que
##   gira e o que empina; still, sem clipe nenhum;
## - aside: sai de lado, para um lado sorteado: de quando até quando (s) e quantos metros;
## - with: com o que ela dá cada acerto (ArmorIron: main, off, both, face do escudo, foot), e é isso
##   que acende e que risca o ar;
## - rounds, breaks, chases: responde a quem está nas costas, de escudo erguido ou rolando;
## - holds: às vezes a arma espera no alto; slams: poeira onde bate o último acerto (ou o de número
##   slams); shoots: quantos tiros;
## - chain: quantos golpes, no máximo, na cadeia que passa por ele (no lugar do chain do livro);
## - roams: sai andando: as pernas são do passo e o clipe é só dos braços (ArmorArms); prey_at, onde
##   ele espera o herói (rad, da frente para a esquerda); asked: só sai quando a tática pede;
## - binds: o tiro que pega prende os pés do herói por isto (s);
## - spits: joga uma bola de lodo (BogGlob) que fica isto no ar, em segundos, com o anel no chão;
##   tint, a cor dela;
## - spikes: puxa uma fila de espinhos de gelo até o herói (IceSpike.line);
## - clouds: o acerto deixa uma nuvem de esporos no chão (SporeCloud); shut: até quando o chapéu
##   ou a tampa está fechada e a espada resvala.

## Golpe que sai de mais longe que isto fecha distância (CreatureArtist.LEAP_PATIENCE).
const FAR: float = 2.8
const LIBRARIES: Dictionary[StringName, AnimationLibrary] = {
	&"ual1": preload("res://art/animations/ual1.glb"),
	&"ual2": preload("res://art/animations/ual2.glb"),
	&"melee": preload("res://art/animations/melee.glb"),
	&"combat": preload("res://art/animations/combat.glb"),
	&"links": preload("res://art/animations/sword_links.glb"),
	&"armor": preload("res://art/animations/armor_moves.glb"),
}
const BOOK_BY_SPECIES: Dictionary[Creature.Species, Dictionary] = {
	Creature.Species.WOLF: BeastArts.WOLF,
	Creature.Species.BOAR: BeastArts.BOAR,
	Creature.Species.GOBLIN: GoblinArts.GOBLIN,
	Creature.Species.GOBLIN_RAGGED: GoblinArts.RAGGED,
	Creature.Species.SLIME: SlimeArts.BLOB,
	Creature.Species.SLIME_BRUTE: SlimeArts.BRUTE,
	Creature.Species.BANDIT: BladeArts.BANDIT,
	Creature.Species.BANDIT_CHIEF: BladeArts.CHIEF,
	Creature.Species.LIVING_ARMOR: ArmorArts.WARRIOR,
	Creature.Species.THRESHER: BladeArts.THRESHER,
	Creature.Species.LINKMITE: ShellArts.LINKMITE,
	Creature.Species.SHELLTICK: ShellArts.SHELLTICK,
	Creature.Species.LOCKJAW: JawArts.LOCKJAW,
	Creature.Species.GLOAMWING: WingArts.GLOAMWING,
	Creature.Species.BRINEBELL: BellArts.BRINEBELL,
	Creature.Species.DELVEMAW: WormArts.DELVEMAW,
	Creature.Species.HOARSKULL: HoarArts.HOARSKULL,
	Creature.Species.MURKCAP: CapArts.MURKCAP,
}
const BOOK_BY_ROLE: Dictionary[String, Dictionary] = {
	ArmorTactics.ASSASSIN: ArmorArts.ASSASSIN,
	ArmorTactics.ARCHER: ArmorShotArts.CROSSBOW,
	ArmorTactics.MAGE: ArmorShotArts.MAGE,
}

static var _wolf_book: Dictionary = preload("res://features/mobs/arts/wolf_rhythm.tres").repertoire(
	BeastArts.WOLF
)


static func of(creature: Creature) -> Dictionary:
	if creature.species == Creature.Species.WOLF:
		return _wolf_book

	if creature.species == Creature.Species.LIVING_ARMOR and creature.tactics != null:
		return BOOK_BY_ROLE.get(creature.tactics.role, ArmorArts.WARRIOR)

	if creature.is_archer:
		return GoblinArts.ARCHER

	return BOOK_BY_SPECIES.get(creature.species, {})


## Todos os repertórios (testes e o assador de clipes).
static func all() -> Array:
	var books: Dictionary = BOOK_BY_SPECIES.duplicate()
	books[Creature.Species.WOLF] = _wolf_book

	return books.values() + BOOK_BY_ROLE.values() + [GoblinArts.ARCHER]
