# Chefes e masmorras do andar 1: plano

Pedido do dono, 08/12 (com o mapa desenhado) e cobrado em 20/12: "Os mini boss e bosses deveriam
estar em dungeons especficas, como castelos, cidadelas, masmorras, etc, nada disso foi feito.
Parece que tu nem pegou referencia externa". Posições: `world/floors/floor1_layout.json`.

**Do dono:** os 8 pontos, a ordem de força (1º sudeste, 2º sudoeste, 3º oeste), a chave para subir
de andar com o 1º, arma rara em todos e épica na ilha, e que cada um fica numa masmorra própria.
**Do Claude, o dono não escolheu:** qual lugar e qual criatura em cada ponto, tamanhos e números.

## Referências

| Jogo | O que se aproveita |
|---|---|
| Elden Ring, Castelo Stormveil | O castelo é uma masmorra inteira colada no mundo aberto: se vê de longe, tem mais de um caminho, muralha e telhado para andar, atalho que volta ao começo. Vencer o chefe abre o lugar seguinte. |
| Elden Ring, Limgrave | Chefe menor em lugar pequeno e de tema próprio: catacumba, caverna, mina, forte. Prêmio próprio em cada um. Crítica a evitar: masmorras opcionais que repetem inimigo, chefe e planta. |
| Elden Ring, Margit | Poucos golpes cabem em cada abertura (dois ou três); os golpes mudam de ritmo; há segunda fase. |
| Sword Art Online, andar 1 | O chefe do andar fica no fim do labirinto, com guardas que voltam a aparecer, e vencer abre o andar seguinte. |
| Skyrim | Peças modulares montadas de formas diferentes, sem copiar e colar masmorra; a saída do fundo volta à entrada por um atalho. |

Fontes: [Stormveil (GameSpot)](https://gamespot.com/articles/how-stormveil-castle-embodies-the-brilliance-of-elden-ring/1100-6510147/),
[Stormveil (Wikipedia)](https://en.wikipedia.org/wiki/Stormveil_Castle),
[chefes de Limgrave](https://www.ginx.tv/en/elden-ring-limgrave-bosses-locations-rewards),
[Margit (PC Gamer)](https://www.pcgamer.com/elden-ring-margit-the-fell-omen-guide),
[Illfang (guia)](https://2upskill.com/echoes-of-aincrad-illfang-boss-guide-how-to-beat-the-kobold-lord/),
[peças modulares de Skyrim](https://gamedeveloper.com/design/skyrim-s-modular-approach-to-level-design).

## Os oito

| id | Ponto no mapa | Lugar | Guardas no caminho | Chefe | Prêmio |
|---|---|---|---|---|---|
| floor_boss | SE (4150, 4430), serra | Cidadela goblin no alto da serra: muralha dupla, pátio, torre-labirinto, salão do trono | goblins dos dois tipos | Rei Goblin, 2 fases, com guarda real | arma rara + chave do andar |
| boss_2 | SO (-4000, 4200), campo | Castelo em ruínas: portão, pátio, muralha que se anda, salão sem teto | bandidos | Cavaleiro renegado de espada de duas mãos, 2 fases | arma rara |
| boss_3 | O (-4070, -1220), serra | Masmorra funda: entrada na pedra, três níveis, salão inundado | slimes, um slime forte | Slime colossal que se divide | arma rara |
| mini_north | N (-1700, -4080), serra | Covil em caverna | lobos | Lobo alfa gigante | arma rara |
| mini_south | (110, 1300), serra perto da vila | Mina abandonada (a primeira e mais fácil) | goblins maltrapilhos | Capataz goblin | arma rara |
| mini_southwest | (-1130, 2730), serra | Ravina fechada com ruínas | javalis | Javali ancestral | arma rara |
| mini_east | (4260, -380), serra ao lado do forte | Torre de vigia fortificada | bandidos, arqueiros | Capitão dos bandidos | arma rara |
| mini_island | Ilha do lago (170, 4090) | Templo afundado na ilha | slimes | Guardião do templo | arma épica |

## Regras comuns
- Castelo, cidadela, torre, ravina e templo ficam no mundo aberto, sem tela de carga. Caverna, mina e
  masmorra são espaço interno, com porta e escurecida curta (como no Skyrim).
- Cada lugar: marco visível de longe, portão, pelo menos dois caminhos, um baú fora do caminho, um
  atalho que abre por dentro, porta do chefe, e plantas diferentes entre si.
- Chefe: barra de vida com nome embaixo, névoa na porta durante a luta, música própria, golpes com
  aviso legível e abertura, segunda fase nos três grandes. Morto, não volta; o herói morto recomeça
  a luta inteira. Aparência: só modelos do repositório ou feitos no Blender; nada baixado nem pago
  sem o dono escolher.
- Encaixe entre os dois trabalhos: `Dungeon` (cena do lugar) expõe `boss_id: StringName`,
  `arena_center() -> Vector3`, `arena_radius: float` e o sinal `arena_entered`; `BossFight` recebe
  `setup(boss_id, center, radius, prey)`, com os sinais `started`, `won` e `reset`.
