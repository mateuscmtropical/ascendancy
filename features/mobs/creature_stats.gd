class_name CreatureStats
extends RefCounted
## Números de cada espécie de bicho de luta (Creature.Species): vida, energia do golpe, alcance,
## velocidade, distância de visão, XP, intervalo, aviso, abertura depois do golpe e cápsula do
## corpo. Porquês: docs/combate_andar1.md e docs/combate_bandidos.md. Os de rebanho (CreatureHerd:
## vaca, cavalo, porco, zebra) são bichos como os outros; só não atacam, então não têm as linhas do
## golpe. Os números deles são do Claude, o dono não escolheu. A armadura viva (masmorra do
## cavaleiro, boss_2) também é número do Claude: mais vida e golpe que o bandido, mas lenta e de
## aviso longo, parada como estátua (passeio 0) até o herói chegar a 8 m, e sem tremer com golpe
## leve (a postura quebra em CreatureBlows.HITS_TO_BREAK). O líder dos bandidos (CampBands) é o
## mini-chefe de cada acampamento que o dono pediu em 23/12: quase três bandidos de vida, golpe mais
## forte e a mesma postura do slime grande; os números são do Claude.

const HEALTH_BY_SPECIES: Dictionary[Creature.Species, float] = {
	Creature.Species.BOAR: 120.0,
	Creature.Species.SLIME: 60.0,
	Creature.Species.SLIME_BRUTE: 160.0,
	Creature.Species.WOLF: 130.0,
	Creature.Species.GOBLIN_RAGGED: 90.0,
	Creature.Species.GOBLIN: 200.0,
	Creature.Species.BANDIT: 150.0,
	Creature.Species.COW: 140.0,
	Creature.Species.HORSE: 160.0,
	Creature.Species.PIG: 70.0,
	Creature.Species.ZEBRA: 140.0,
	Creature.Species.LIVING_ARMOR: 200.0,
	Creature.Species.THRESHER: 170.0,
	Creature.Species.LINKMITE: 90.0,
	Creature.Species.SHELLTICK: 80.0,
	Creature.Species.LOCKJAW: 230.0,
	Creature.Species.GLOAMWING: 95.0,
	Creature.Species.BRINEBELL: 260.0,
	Creature.Species.DELVEMAW: 280.0,
	Creature.Species.HOARSKULL: 300.0,
	Creature.Species.MURKCAP: 290.0,
	Creature.Species.BANDIT_CHIEF: 420.0,
}
const ENERGY_BY_SPECIES: Dictionary[Creature.Species, float] = {
	Creature.Species.BOAR: 62.0,
	Creature.Species.SLIME: 32.0,
	Creature.Species.SLIME_BRUTE: 50.0,
	Creature.Species.WOLF: 46.0,
	Creature.Species.GOBLIN_RAGGED: 18.0,
	Creature.Species.GOBLIN: 36.0,
	Creature.Species.BANDIT: 34.0,
	Creature.Species.LIVING_ARMOR: 38.0,
	Creature.Species.THRESHER: 42.0,
	Creature.Species.LINKMITE: 30.0,
	Creature.Species.SHELLTICK: 12.0,
	Creature.Species.LOCKJAW: 44.0,
	Creature.Species.GLOAMWING: 36.0,
	Creature.Species.BRINEBELL: 50.0,
	Creature.Species.DELVEMAW: 52.0,
	Creature.Species.HOARSKULL: 56.0,
	Creature.Species.MURKCAP: 50.0,
	Creature.Species.BANDIT_CHIEF: 48.0,
}
## Até onde o golpe chega, medido do centro do bicho.
const REACH_BY_SPECIES: Dictionary[Creature.Species, float] = {
	Creature.Species.BOAR: 1.7,
	Creature.Species.SLIME: 1.3,
	Creature.Species.SLIME_BRUTE: 2.6,
	Creature.Species.WOLF: 1.9,
	Creature.Species.GOBLIN_RAGGED: 1.7,
	Creature.Species.GOBLIN: 1.9,
	Creature.Species.BANDIT: 2.0,
	Creature.Species.LIVING_ARMOR: 2.2,
	Creature.Species.THRESHER: 2.0,
	Creature.Species.LINKMITE: 1.5,
	Creature.Species.SHELLTICK: 1.1,
	Creature.Species.LOCKJAW: 2.0,
	Creature.Species.GLOAMWING: 1.7,
	Creature.Species.BRINEBELL: 1.4,
	Creature.Species.DELVEMAW: 1.3,
	Creature.Species.HOARSKULL: 1.3,
	Creature.Species.MURKCAP: 1.4,
	Creature.Species.BANDIT_CHIEF: 2.2,
}
## Passeio e caça, em m/s.
const SPEED_BY_SPECIES: Dictionary[Creature.Species, Vector2] = {
	Creature.Species.BOAR: Vector2(1.0, 6.5),
	Creature.Species.SLIME: Vector2(1.5, 3.0),
	Creature.Species.SLIME_BRUTE: Vector2(1.2, 3.6),
	Creature.Species.WOLF: Vector2(1.4, 7.5),
	Creature.Species.GOBLIN_RAGGED: Vector2(1.4, 5.2),
	Creature.Species.GOBLIN: Vector2(1.3, 5.0),
	Creature.Species.BANDIT: Vector2(1.3, 5.5),
	Creature.Species.COW: Vector2(0.55, 5.0),
	Creature.Species.HORSE: Vector2(0.7, 8.0),
	Creature.Species.PIG: Vector2(0.5, 4.5),
	Creature.Species.ZEBRA: Vector2(0.7, 7.5),
	Creature.Species.LIVING_ARMOR: Vector2(1.4, 3.8),
	Creature.Species.THRESHER: Vector2(1.2, 4.6),
	Creature.Species.LINKMITE: Vector2(0.9, 3.0),
	Creature.Species.SHELLTICK: Vector2(0.0, 3.6),
	Creature.Species.LOCKJAW: Vector2(0.0, 5.2),
	Creature.Species.GLOAMWING: Vector2(1.3, 6.2),
	Creature.Species.BRINEBELL: Vector2(1.1, 4.8),
	Creature.Species.DELVEMAW: Vector2(1.0, 5.4),
	Creature.Species.HOARSKULL: Vector2(1.0, 4.6),
	Creature.Species.MURKCAP: Vector2(0.9, 4.4),
	Creature.Species.BANDIT_CHIEF: Vector2(1.2, 5.2),
}
## Estátuas: não passeiam; esperam paradas no lugar e, quando desistem da caça, voltam ao ponto e ao
## giro exatos dele (CreatureRoam).
const STATUES: Array[Creature.Species] = [
	Creature.Species.LIVING_ARMOR,
	Creature.Species.THRESHER,
	Creature.Species.SHELLTICK,
	Creature.Species.LOCKJAW,
]
## Quem nasce sempre do mesmo tamanho: as estátuas e o líder dos bandidos.
const ONE_SIZE: Array[Creature.Species] = [
	Creature.Species.LIVING_ARMOR,
	Creature.Species.THRESHER,
	Creature.Species.BANDIT_CHIEF,
	Creature.Species.LOCKJAW,
]
## Quem rodeia a presa num passo próprio (m/s), e não numa parte da corrida: a armadura anda
## (os 2,09 m/s da conta caíam entre o passo e a corrida, e os pés patinavam). Número do Claude.
const CIRCLE_SPEED_BY_SPECIES: Dictionary[Creature.Species, float] = {
	Creature.Species.LIVING_ARMOR: 1.4,
}
## Ritmo do clipe Attack de quem veste clipe feito para outro aviso: o corte do bandido acerta aos
## 0,45 s, e o aviso da armadura dura 0,6 s.
const ATTACK_PACE_BY_SPECIES: Dictionary[Creature.Species, float] = {
	Creature.Species.LIVING_ARMOR: 0.45 / 0.6,
	Creature.Species.BANDIT_CHIEF: 0.45 / 0.55,
}
## Distância em que vê o jogador e vem; 0 = só quando apanha (o javali).
const AGGRO_BY_SPECIES: Dictionary[Creature.Species, float] = {
	Creature.Species.BOAR: 0.0,
	Creature.Species.SLIME: 10.0,
	Creature.Species.SLIME_BRUTE: 12.0,
	Creature.Species.WOLF: 22.0,
	Creature.Species.GOBLIN_RAGGED: 16.0,
	Creature.Species.GOBLIN: 18.0,
	Creature.Species.BANDIT: 16.0,
	Creature.Species.COW: 0.0,
	Creature.Species.HORSE: 0.0,
	Creature.Species.PIG: 0.0,
	Creature.Species.ZEBRA: 0.0,
	Creature.Species.LIVING_ARMOR: 8.0,
	Creature.Species.THRESHER: 34.0,
	Creature.Species.LINKMITE: 13.0,
	Creature.Species.SHELLTICK: 2.6,
	Creature.Species.LOCKJAW: 14.0,
	Creature.Species.GLOAMWING: 15.0,
	Creature.Species.BRINEBELL: 15.0,
	Creature.Species.DELVEMAW: 13.0,
	Creature.Species.HOARSKULL: 14.0,
	Creature.Species.MURKCAP: 13.0,
	Creature.Species.BANDIT_CHIEF: 20.0,
}
const XP_BY_SPECIES: Dictionary[Creature.Species, float] = {
	Creature.Species.BOAR: 10.0,
	Creature.Species.SLIME: 6.0,
	Creature.Species.SLIME_BRUTE: 20.0,
	Creature.Species.WOLF: 25.0,
	Creature.Species.GOBLIN_RAGGED: 18.0,
	Creature.Species.GOBLIN: 45.0,
	Creature.Species.BANDIT: 35.0,
	Creature.Species.COW: 6.0,
	Creature.Species.HORSE: 7.0,
	Creature.Species.PIG: 4.0,
	Creature.Species.ZEBRA: 7.0,
	Creature.Species.LIVING_ARMOR: 45.0,
	Creature.Species.THRESHER: 38.0,
	Creature.Species.LINKMITE: 24.0,
	Creature.Species.SHELLTICK: 16.0,
	Creature.Species.LOCKJAW: 60.0,
	Creature.Species.GLOAMWING: 20.0,
	Creature.Species.BRINEBELL: 26.0,
	Creature.Species.DELVEMAW: 30.0,
	Creature.Species.HOARSKULL: 30.0,
	Creature.Species.MURKCAP: 28.0,
	Creature.Species.BANDIT_CHIEF: 120.0,
}
## Do fim de uma cadeia de golpes (CreatureArtist) até a próxima.
const COOLDOWN_BY_SPECIES: Dictionary[Creature.Species, float] = {
	Creature.Species.BOAR: 1.1,
	Creature.Species.SLIME: 1.4,
	Creature.Species.SLIME_BRUTE: 1.1,
	Creature.Species.WOLF: 0.9,
	Creature.Species.GOBLIN_RAGGED: 0.9,
	Creature.Species.GOBLIN: 1.0,
	Creature.Species.BANDIT: 1.0,
	Creature.Species.LIVING_ARMOR: 1.2,
	Creature.Species.THRESHER: 0.9,
	Creature.Species.LINKMITE: 1.1,
	Creature.Species.SHELLTICK: 1.1,
	Creature.Species.LOCKJAW: 0.9,
	Creature.Species.GLOAMWING: 0.8,
	Creature.Species.BRINEBELL: 0.8,
	Creature.Species.DELVEMAW: 0.8,
	Creature.Species.HOARSKULL: 0.8,
	Creature.Species.MURKCAP: 0.8,
	Creature.Species.BANDIT_CHIEF: 0.8,
}
## Quando o clipe Attack da espécie acerta.
const WINDUP_BY_SPECIES: Dictionary[Creature.Species, float] = {
	Creature.Species.BOAR: 0.5,
	Creature.Species.SLIME: 0.45,
	Creature.Species.SLIME_BRUTE: 0.55,
	Creature.Species.WOLF: 0.4,
	Creature.Species.GOBLIN_RAGGED: 0.5,
	Creature.Species.GOBLIN: 0.55,
	Creature.Species.BANDIT: 0.45,
	Creature.Species.LIVING_ARMOR: 0.6,
	Creature.Species.THRESHER: 0.55,
	Creature.Species.LINKMITE: 0.5,
	Creature.Species.SHELLTICK: 0.5,
	Creature.Species.LOCKJAW: 0.46,
	Creature.Species.GLOAMWING: 0.5,
	Creature.Species.BRINEBELL: 0.5,
	Creature.Species.DELVEMAW: 0.5,
	Creature.Species.HOARSKULL: 0.5,
	Creature.Species.MURKCAP: 0.5,
	Creature.Species.BANDIT_CHIEF: 0.55,
}
## Atordoamento ao apanhar (segundos): o bicho pequeno e fraco leva o golpe, perde o ataque que
## armava e fica um instante se recuperando (pedido do dono); o grande (slime forte) aguenta firme.
## Golpe segurado no escudo do bandido não atordoa.
const STUN_BY_SPECIES: Dictionary[Creature.Species, float] = {
	Creature.Species.BOAR: 0.55,
	Creature.Species.SLIME: 0.5,
	Creature.Species.SLIME_BRUTE: 0.0,
	Creature.Species.WOLF: 0.3,
	Creature.Species.GOBLIN_RAGGED: 0.5,
	Creature.Species.GOBLIN: 0.35,
	Creature.Species.BANDIT: 0.3,
	Creature.Species.COW: 0.3,
	Creature.Species.HORSE: 0.3,
	Creature.Species.PIG: 0.5,
	Creature.Species.ZEBRA: 0.3,
	Creature.Species.LIVING_ARMOR: 0.0,
	Creature.Species.THRESHER: 0.3,
	Creature.Species.LINKMITE: 0.35,
	Creature.Species.SHELLTICK: 0.35,
	Creature.Species.LOCKJAW: 0.25,
	Creature.Species.GLOAMWING: 0.45,
	Creature.Species.BRINEBELL: 0.25,
	Creature.Species.DELVEMAW: 0.3,
	Creature.Species.HOARSKULL: 0.22,
	Creature.Species.MURKCAP: 0.25,
	Creature.Species.BANDIT_CHIEF: 0.0,
}
## Raio e comprimento da cápsula; os de quatro patas deitam a cápsula.
const BODY_BY_SPECIES: Dictionary[Creature.Species, Vector2] = {
	Creature.Species.BOAR: Vector2(0.42, 1.4),
	Creature.Species.SLIME: Vector2(0.45, 0.9),
	Creature.Species.SLIME_BRUTE: Vector2(0.8, 3.4),
	Creature.Species.WOLF: Vector2(0.35, 1.5),
	Creature.Species.GOBLIN_RAGGED: Vector2(0.28, 1.1),
	Creature.Species.GOBLIN: Vector2(0.3, 1.2),
	Creature.Species.BANDIT: Vector2(0.3, 1.8),
	Creature.Species.COW: Vector2(0.45, 2.2),
	Creature.Species.HORSE: Vector2(0.42, 2.2),
	Creature.Species.PIG: Vector2(0.3, 1.2),
	Creature.Species.ZEBRA: Vector2(0.4, 2.0),
	Creature.Species.LIVING_ARMOR: Vector2(0.32, 1.9),
	Creature.Species.THRESHER: Vector2(0.32, 1.9),
	Creature.Species.LINKMITE: Vector2(0.45, 1.5),
	Creature.Species.SHELLTICK: Vector2(0.4, 0.7),
	Creature.Species.LOCKJAW: Vector2(0.52, 1.1),
	Creature.Species.GLOAMWING: Vector2(0.45, 1.9),
	Creature.Species.BRINEBELL: Vector2(0.55, 2.0),
	Creature.Species.DELVEMAW: Vector2(0.45, 2.1),
	Creature.Species.HOARSKULL: Vector2(0.5, 2.0),
	Creature.Species.MURKCAP: Vector2(0.55, 1.6),
	Creature.Species.BANDIT_CHIEF: Vector2(0.36, 2.1),
}
## Altura do meio da cápsula de acerto nos de perna comprida; nos outros ela deita no chão (o raio).
const BELLY_BY_SPECIES: Dictionary[Creature.Species, float] = {
	Creature.Species.COW: 0.9,
	Creature.Species.HORSE: 1.1,
	Creature.Species.PIG: 0.4,
	Creature.Species.ZEBRA: 1.0,
}
## Altura do modelo (m) para quem não fica no tamanho em que veio: o slime humanoide tem o dobro
## do jogador (pedido do dono). O goblin 2 veio com 1,2 m, na cintura do jogador, e aguenta mais
## que o bandido: 30% maior, mostra que é o goblin forte e aparece por cima do ombro de quem luta
## (relatório de 2026-12-09, A13). A armadura viva tem 2 m, uma cabeça acima do herói, como os
## cavaleiros ocos de Lothric (número do Claude). Só o desenho cresce: cápsula de acerto e alcance
## não mudam.
const HEIGHT_BY_SPECIES: Dictionary[Creature.Species, float] = {
	Creature.Species.LIVING_ARMOR: 2.0,
	Creature.Species.THRESHER: 2.25,
	Creature.Species.SLIME_BRUTE: 3.6,
	Creature.Species.GOBLIN_RAGGED: 1.1,
	Creature.Species.GOBLIN: 1.55,
	Creature.Species.BANDIT_CHIEF: 2.1,
}


## A velocidade (m/s) com que a espécie rodeia a presa à espera da vez.
static func circle_speed(species: Creature.Species) -> float:
	return CIRCLE_SPEED_BY_SPECIES.get(
		species, SPEED_BY_SPECIES[species].y * Creature.CIRCLE_SPEED_SHARE
	)
