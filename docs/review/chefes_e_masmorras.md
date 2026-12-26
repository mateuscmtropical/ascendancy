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

### Como são montados os lugares pequenos (lido em 20/12)

| Lugar | Planta e número de ambientes | Atalho e volta | Baú fora do caminho | Porta do chefe | Como se lê de longe |
|---|---|---|---|---|---|
| Castle Morne (Elden Ring) | ~6: entrada por elevador, pátio cheio (dá para ir por fora, à esquerda), escada até a muralha que se anda, torre, arsenal, telhados e ponte de madeira que descem até a arena | Cerca quebrada da muralha pula para trás do castelo; 3 pontos de descanso | No topo de uma torre, por escada de mão, e outro no arsenal | Névoa na arena, atrás e abaixo do castelo | Castelo inteiro na ponta da península |
| Fort Haight (Elden Ring) | ~4: rampa, portão vigiado do alto, pátio com emboscada numa sala vazia, muralha, torre | Nenhum: volta pelo mesmo caminho | Topo da torre, o objetivo do lugar | Não tem chefe com arena; um cavaleiro guarda a muralha | Muro e torre no alto do penhasco |
| Murkwater Cave (Elden Ring) | ~4: sala com armadilha de alarme, corredor, sala lateral, arena | Nenhum, de tão curta | Sala lateral com 3 guardas | Saída direta da 1ª sala: quem conhece chega logo | Boca na parede do rio |
| Limgrave Tunnels (Elden Ring) | ~5: elevador, túneis com mineiros, barraco, becos com minério, arena; 3 elevadores em fila | Vencer abre um portal de volta à entrada | Becos com minério | Portão fechado no fundo | Boca escorada na rocha |
| Bleak Falls Barrow (Skyrim) | ~10 a 12: torre na subida, ruína no cume, salão, enigma de 3 pilares, escada em espiral, minichefe, cripta, cachoeira, caverna do chefe | Escada, túnel e alavanca que abre a parede por dentro e devolve à superfície | Atrás do chefe e nas salas laterais | Porta de 3 anéis | Arcos de pedra no cume, vistos da vila |
| Labirinto do andar 1 (SAO) | Torre de muitos níveis, chefe na sala do último | Não se aplica | Não achei | Porta dupla no último nível | Torre enorme ao norte da cidade |

**Não achado:** nenhuma fonte dá medida em metros nem tempo de travessia de cada lugar do Elden Ring
e do Skyrim; as contagens de ambientes acima são minhas, tiradas dos passo a passo. Da obra, o
grupo leva cerca de 1h30 do começo do labirinto à sala do chefe (wiki de fãs).

**O que vira regra aqui:** um marco alto no caminho de quem chega; pátio apertado com mais de uma
saída; o caminho de cima passa pela muralha e dá no baú; a porta trancada se vê logo na entrada e
só abre por dentro; a arena fica no fundo, com a entrada marcada.

Fontes: [Castle Morne](https://eldenring.wiki.fextralife.com/Castle+Morne),
[Fort Haight](https://eldenring.wiki.fextralife.com/Fort+Haight) e
[passo a passo](https://thenerdstash.com/elden-ring-fort-haight-walkthrough/),
[Murkwater Cave](https://eldenring.wiki.fextralife.com/Murkwater+Cave),
[Limgrave Tunnels](https://eldenring.wiki.fextralife.com/Limgrave+Tunnels),
[Bleak Falls Barrow](https://www.gamepressure.com/theelderscrollsvskyrim/heading-to-bleak-falls-barrow/ze3317) e
[guia](https://www.thegamer.com/skyrim-bleak-falls-barrow-dungeon-guide-enemies-loot-secrets-more/),
[SAO Progressive 1](https://swordartonline.fandom.com/wiki/Sword_Art_Online_Progressive_Volume_01).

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

## Números dos chefes de referência

Pesquisa de 20/12. Onde a fonte não dá o número, está escrito: nenhuma das fontes abertas publica a
duração do aviso em segundos nem quantos golpes do jogador matam o chefe.

| Chefe | Vida e postura | Golpes | Abertura | Segunda fase e guardas | Prêmio |
|---|---|---|---|---|---|
| [Margit](https://eldenring.wiki.gg/wiki/Margit,_the_Fell_Omen) (Elden Ring) | 4.174; postura 80 | cerca de 10, mais 6 na fase 2; sequências de até 5 ou 6; [golpes que esperam no alto](https://automaton-media.com/en/news/20220316-10577/) para pegar quem rola cedo; [mata em 1 ou 2 golpes](https://www.tomsguide.com/opinion/elden-ring-margit-fell-omen) quem chega fraco | 2 ou 3 golpes bons depois da sequência de três e do golpe de cima | perto de 60 a 65% da vida ([60%](https://eldenring.wiki.gg/wiki/Margit,_the_Fell_Omen), [menos de 65%](https://eldenring.wiki.fextralife.com/Margit+the+Fell+Omen)); martelo novo; sem guardas | bolsa de talismã, 12.000 runas |
| [Cavaleiro do Crisol](https://eldenring.wiki.fextralife.com/Crucible+Knight) (Elden Ring, espada de duas mãos) | 2.782; postura 80; segura 40% da magia | 7 na fase 1; a fase 2 soma o mergulho e o giro | depois do pisão e do mergulho | entra com um pisão sempre seguido do mergulho; giro maior abaixo de 40%; sem guardas | um encantamento próprio, 2.100 runas |
| [Leonino disforme](https://eldenring.wiki.gg/wiki/Misbegotten_Warrior) (Elden Ring) | 2.199 | botes e sequências rápidas | cambaleia fácil | não tem | espada grande própria, 3.800 runas |
| [Homem-fera de caverna](https://game8.co/games/Elden-Ring/archives/353818) (Elden Ring) | 1.417 | poucos, de espada curta | depois de cada sequência | não tem | talismã, 1.000 runas |
| [Patches](https://eldenring.wiki.fextralife.com/Patches) (Elden Ring) | 2.404 | 4 | depois do salto | rende-se perto de 50% | lança, roupa, 800 runas |
| [Chefes semi-humanos](https://game8.co/games/Elden-Ring/archives/353678) (Elden Ring) | 1.218 cada um | saltos e mordidas | depois do salto | são dois, com o bando comum em volta | 1.200 runas e itens de costura |
| [Illfang](https://2upskill.com/echoes-of-aincrad-illfang-boss-guide-how-to-beat-the-kobold-lord/) (Sword Art Online, andar 1) | não publicada | machado e escudo; no fim troca de arma e de golpes | quando a arma nova erra | guardas que voltam a aparecer; três etapas no jogo | abre o andar seguinte |
| [Lynel](https://www.zeldadungeon.net/wiki/Lynel) e Talus (Zelda BOTW) | Lynel vermelho 2.000; Talus 300 a 900 | investida, golpe de cima, fogo | depois da investida que erra | muda de golpe com pouca vida | arma própria dele |

**O que entra nos nossos:** poucos golpes e bem diferentes entre si (3 nos mini chefes, 4 a 6 nos
grandes); um golpe que espera no alto; a abertura mais longa depois do golpe mais forte; a fase 2 na
metade da vida, anunciada por um gesto, com golpes novos e não só mais depressa; guardas só onde a
história pede (Rei Goblin); arma com nome próprio em cada um. Os avisos em segundos são números do
Claude: os bichos comuns avisam de 0,4 a 0,8 s, então chefe avisa de 0,7 a 1,3 s, porque acerta mais
forte e de mais longe.

## Os oito em números

Tudo em `features/floor/boss_catalog.gd` (um lugar só). Números do Claude, o dono não escolheu. A
força segue a ordem do dono: sudeste, sudoeste, oeste e depois os mini chefes.

### O cavaleiro mais difícil (21/12)

O dono venceu Aldric no castelo e achou fácil, e disse que ele não deu prêmio. O prêmio tinha ido
para a bolsa, mas o único aviso era a faixa de coleta do canto, a mesma de um dente de javali; agora
a barra mostra a lista ("Obtained: …") por 6 s, como a caixa do item depois do "ENEMY FELLED" do
Elden Ring. Ele deixa também o set dele (elmo, peitoral, manoplas, grevas e capa, raros, 20% mais
defesa que o ferro da loja). Números do Claude:

- vida 2150 → 2600 e golpe mais forte 95 → 99, ainda abaixo do Rei Goblin (ordem do dono);
- postura 20% → 35% da vida (Cavaleiro do Crisol: postura alta), pausa entre golpes 0,35-0,9 s →
  0,1-0,4 s (Artorias), segunda fase em 60% (Margit, perto de 60%), corre 4,4 → 5,2 m/s;
- aberturas no mínimo que os clipes deixam (0,9 a 1,2 s);
- emendas sem abertura: os dois cortes viram o golpe que espera no alto (fase 1); o giro vira o
  mergulho e o juramento quebrado vira o salto (fase 2), como o pisão sempre seguido do mergulho do
  Crisol;
- cura punida: comer ou beber algo que cura no meio da luta zera a espera e ele escolhe o golpe
  que fecha distância (as adagas da Margit e o salto do Artorias em quem bebe), uma vez por gole e
  no máximo uma a cada 4 s; só chefe com golpe que pune faz isso (hoje, só ele).

"Restaurar mundo" põe o chefe vencido de pé de novo e, vencido outra vez, ele paga outra vez (a
chave do andar continua uma só). O que ele já deu fica anotado à parte (`earned` no
`user://progress.cfg`) e volta para a bolsa ao abrir o jogo mesmo se o jogo fechar antes da nova
vitória.

### O cavaleiro em três fases (21/12)

Pedido do dono: começa com duas adagas, em 70% da vida troca pela espada grande, em 40% entra em
berserk, com a vida em três linhas em cima dele. Referências conferidas: Rellana, do Elden Ring
(lâminas duplas, o mesmo começo de combo com fins diferentes,
[wiki](https://eldenring.wiki.fextralife.com/Rellana+Twin+Moon+Knight)); Slave Knight Gael, do Dark
Souls 3 (três fases por faixa de vida); chefes de Kingdom Hearts (vida em camadas). Números do Claude:

- a vida para em 70% e em 40% até ele trocar de fase, e durante a troca nada entra (só a faísca):
  golpe nenhum pula fase;
- 70%: guarda as adagas na cintura e puxa a espada das costas em 2,2 s, sem dano; 40%: o juramento
  com o estouro no chão e as runas acesas;
- adagas: 7 golpes, 22 a 62 de dano por corte, que emendam 0,12 a 0,2 s depois do acerto; o golpe
  emendado pula o começo do clipe, mas avisa sempre meio segundo ou mais;
- as emendas são sorteadas entre as que alcançam o herói e não repetem a última; até 2 golpes por
  corrente na fase 1, 3 na 2 e 5 na 3;
- cada emenda toca um clipe de ligação (`<golpe>_from_<anterior>`), da pose em que um parou à pose
  armada do outro (`tools_src/knight_chains.py`);
- espada: 8 golpes lentos, 58 a 99 de dano por corte;
- berserk (`rage` no `BossCatalog`): dano x1,25 com teto de 99, a corrente vai até o fim, e dois
  golpes trocam a arma nela (`drawn_fangs` até 3,4 m, `drawn_judgement` de 3 a 9,5 m); no fim, 1,9 s
  sem fôlego;
- sons próprios em `art/audio/knight` (`KnightVoice`), compostos por `tools_src/compose_knight_sounds.py`;
- postura 35% → 25% da vida: com fases de 30% ela nunca quebraria antes da troca.

## Os lugares em caverna (24/12)

Sete pontos ganharam lugar próprio, cavado na rocha do mundo, sem tela de carga. A rocha é gerada por
`tools_src/boss_caves.py`; as peças de cada um por `tools_src/build_dungeon_kit_*.py`; a planta está em
`world/dungeons/*_plan.gd` e os golpes em `features/floor/moves/`. Em todos: terreiro que se vê de
longe, dois caminhos, baú fora da rota, grade que só abre por dentro, porta de névoa, carga suspensa
que quebra a postura do chefe se cair nele, e segunda fase com golpes novos. Números do Claude.

| id | Lugar | O que ele tem de só dele | Chefe | O que a luta ensina |
|---|---|---|---|---|
| mini_south | Mina abandonada | barris de pólvora que voltam no chefe | Grubnik | devolver o que ele joga |
| mini_north | Toca gelada | névoa, gelo que sobe do chão | Frostmane | ouvir de onde ele vem |
| boss_3 | Cisterna funda | poço de 25 m, três poças | Mire | sair da água: a onda só anda nela |
| floor_boss | Cidadela goblin | portão de caveira, vila dentro do morro, trono | Grashnak | tudo: espera, corrida, cutelo que vai e volta, onda |
| mini_southwest | Aqueduto quebrado | pomar bravo sob o teto furado; chega-se por um corte no morro | Ironhide | fazê-lo correr contra um pilar |
| mini_east | Torre dos contrabandistas | subida de 16 m em volta do elevador | Varric | some na fumaça e reaparece antes do golpe |
| mini_island | Templo afundado | desce por baixo do lago | o guardião | distância da lança e das ondas |

O chão do mundo tem de cobrir as cavernas inteiras (`tests/unit/test_buried_caves.gd`): o aqueduto
estava em cima da garganta, e a encosta aparecia dentro das salas. A superfície do Grande Lago tem um
buraco (`dry` na planta do templo) onde o corredor desce por dentro da ilha.

**Simulador** (um jogador de mentira, no nível do chefe; não diz se a luta é gostosa):

| Chefe | rolando | com escudo | aparando na hora | só batendo | tempo |
|---|---|---|---|---|---|
| Grashnak | 4 de 4, perde 67 a 80% da vida | 0 de 2, sobra 12 a 40% da vida dele | 1 de 1, perde 26% | perde | 46 a 65 s |
| Aldric | 0 de 4 | 0 de 2 | 1 de 1, perde 24% | perde | 41 s |
| Mire | 4 de 4, perde 40 a 89% | 2 de 2, perde 64 a 78% | 1 de 1, perde 45% | perde | 33 a 50 s |
| O guardião | 3 de 4 (a outra com 1% de vida nele), perde 43 a 85% | 2 de 2, perde 83 a 92% | 1 de 1, perde 44% | perde | 34 a 43 s |
| Varric | 4 de 4, perde 58 a 78% | 2 de 2, perde 51 a 58% | 1 de 1, perde 86% | perde | 30 a 49 s |
| Frostmane | 4 de 4, perde 42 a 94% | 1 de 2 | 1 de 1, perde 30% | perde | 24 a 40 s |
| Ironhide | 4 de 4, perde 27 a 82% | 2 de 2, perde 22 a 27% | 1 de 1, perde 14% | perde | 23 a 41 s |
| Grubnik | 3 de 4, perde 42 a 66% | 2 de 2, perde 35 a 56% | 1 de 1, perde 35% | perde | 18 a 31 s |

São os números de 24/12, já com a vida dos menores maior (Grubnik 1200 → 1500, Ironhide 1240 → 1650,
Frostmane 1450 → 1700, Varric 1400 → 1900, guardião 1480 → 2150): antes a luta acabava em 15 a 20 s, com
dois ou três golpes vistos. O jogador de mentira não erra o alvo nem descansa; uma pessoa leva mais tempo.

### O que espera o herói em cada caverna (25/12)

O caminho até o chefe era só bichos parados. Agora cada lugar tem uma coisa sua, que se vê e se ouve
antes de ferir, e quase todas servem também contra os bichos. Nenhuma tem botão ou texto: usa-se o
golpe, o pulo e o desvio de sempre. Números do Claude, o dono não escolheu.

| Lugar | O que é | Como se responde | Arquivo |
|---|---|---|---|
| Cidadela | Com a luta começada, um goblin corre ao tambor; três batidas e saem mais goblins das tocas | Bater nele antes da terceira | `war_drum.gd` |
| Torre | Um bandido no alto da rampa chuta barris, cada um por uma faixa, os dois últimos quase juntos | Mudar de faixa, pular, rolar por dentro ou quebrar com um golpe; chegar nele ou acertá-lo de longe acaba | `barrel_chute.gd`, `rolling_barrel.gd` |
| Mina | Barris de pólvora em fila | Acender de longe com os goblins perto | `powder_keg.gd` |
| Templo | O sino da câmara atordoa por 3,4 s tudo o que o ouve de perto, até a armadura viva | Um golpe nele; toca de novo quando para de balançar | `great_bell.gd` |
| Toca | O gelo do teto range e cai em quem passa embaixo, lobo ou herói | Sair do anel; atrair os lobos; derrubar com magia de longe | `hanging_ice.gd` |
| Mire | Ralos que borbulham e jorram limo, cada um no seu tempo | Contar o tempo, ou passar por fora do anel | `goo_vent.gd` |
| Aqueduto | Um golpe na macieira derruba maçãs, e os javalis vão comer de costas para o herói | Sacudir a árvore no meio da luta | `apple_tree.gd`, `apple_bait.gd` |

`ErrandPost` é a base de quem tira um bicho do bando para um serviço (tambor, barris, maçã): o bicho
sai da caça, faz o serviço e larga ao apanhar. Os postos da cidadela também misturam espada e arco:
antes, todo goblin armado de lá era arqueiro. As referências estão no topo de cada arquivo.

### O lugar jogado inteiro, da porta à queda do chefe (25/12)

`tests/shots/cave_run.tscn --cave=<chefe> --tactic=guard --boss-tactic=roll --seed=N` joga um lugar com o
piloto, no nível do chefe, com todos os guardas e surpresas: vai da porta ao salão e luta até o chefe cair
(`BossPilot`, o mesmo do `BossArena`). Conta os goles (vida cheia de novo abaixo de 30%), quem feriu e onde
ficou preso. `CaveTrail` e `KeepTrail` acham a volta quando a luta o tira do caminho.

Cinco corridas de cada (espada longa e escudo, sem magia nem poção; 1,0 é uma vida inteira perdida). As 40
venceram o chefe:

| Lugar | Nível | Vida perdida no caminho | Segundos | Vida perdida contra o chefe (média) | Segundos |
|---|---|---|---|---|---|
| Mina, Grubnik | 3 | 0,95 a 2,12 | 56-77 | 0,22 | 21-31 |
| Aqueduto, Ironhide | 4 | 0,11 a 0,52 | 31-43 | 0,36 | 23-33 |
| Toca, Frostmane | 5 | 0,21 a 1,26 | 52-94 | 0,45 | 22-36 |
| Torre, Varric | 6 | 0,18 a 0,42 | 63-100 | 0,72 | 28-37 |
| Templo, o guardião | 7 | 0,26 a 0,74 | 52-61 | 0,81 | 31-52 |
| Lodaçal, Mire | 8 | 0,27 a 0,98 | 50-100 | 1,23 | 50-56 |
| Castelo, Aldric | 10 | 0,97 a 1,27 | 231-273 | 2,61 | 84-95 |
| Cidadela, Rei Goblin | 12 | 0,44 a 3,36 | 63-164 | 3,0 (11 lutas) | 72-103 |

O que ele achou, e foi consertado:

- **O herói ficava preso para sempre na torre**: entre a rampa e a parede havia uma fenda, e quem caía nela
  não saía. Cinco de seis corridas pararam ali. `cave_mesh.py` agora acha esses buracos e os enche de rocha
  até a altura da rampa (`without_pits`); a cidadela tinha um igual. `tests/shots/cave_pits.tscn` procura
  fendas nas sete cavernas com o corpo do jogador (a pé, pulando e caindo): hoje dá zero nas sete.
- **A ordem de força só valia no papel.** O golpe mais forte era o do Rei Goblin, mas a luta inteira com o
  Aldric custava três vezes mais que a dele, e o Mire custava menos que um mini chefe. Rei Goblin: vida 3750 →
  5200, golpes comuns 18-42 → 44-90, pausa 0,4-0,9 s → 0,2-0,55 s; o golpe segurado continua em 100. Mire: vida
  2700 → 3400, golpes 13-60 → 27-80. Aldric e os mini chefes não mudaram.
- **Os guardas da porta nunca nasciam** na toca, no aqueduto, na torre, na cidadela e no Lodaçal: o
  `CreatureRings` pergunta a altura do meio do posto, e no terreiro o chão da caverna não existe.
- O verme e a medusa quase nunca usavam o golpe de longe: o recuo acabava antes do passo dele.
- **As cavernas pareciam pretas só no filme.** A cena do piloto não tinha o ciclo do dia, a rocha ficava com a
  cor de quem olha de fora (dez vezes mais escura), e por isso a sombra tinha sido clareada em 1,7 vez. Com o
  dia ligado (`CaveRun._light_day`), como no jogo, a luz de antes já mostra o bicho: o clareio saiu.

A primeira medida deste quadro (35 corridas "até o salão") valia menos do que dizia: dois pulos do piloto
viravam o voo de teste do dono, e ele passava por cima da fenda da torre.

### Golpes que se ligam (24/12, ordem do dono)

"Ataques de mobs e chefes dinâmicos e rápidos, no estilo de Genshin Impact, Devil May Cry e Elden Ring, com
bastante variação de ataque e um ligando no outro." Desenho do Claude; a tabela acima já é com ele.

| Chefe | Golpes antes → agora | Os novos | Cadeia por fase antes → agora |
|---|---|---|---|
| Grashnak | 9 → 11 | rasga de baixo para cima; estocada por baixo do escudo | 2, 3 → 3, 4 |
| Aldric | 16 | (já tinha dois jogos de golpes) | 2, 3, 5 → 3, 4, 5 |
| Mire | 7 → 9 | estocada de braço; palmas | nenhuma, 2 → 3, 4 |
| O guardião | 5 → 8 | estocada de pedra; volta com o cabo; ceifada rolando | nenhuma → 3, 4 |
| Varric | 7 → 10 | rajada de estocadas; giro de calcanhar; passo para trás | nenhuma → 3, 4 |
| Frostmane | 6 → 8 | mordida em salto; pulo para trás | nenhuma, 2 → 3, 4 |
| Ironhide | 5 → 8 | gancho duplo; coice; corrida que dá a volta | nenhuma → 3, 4 |
| Grubnik | 5 → 7 | cutucada com o cabo; rasgo da picareta | nenhuma → 3, 4 |

- `BossChain` pesa as emendas pelo que o herói faz (`rounds`, `breaks`, `chases`, como nos bichos comuns).
- `BossTempo`: cada fase tem o seu ritmo (1,08 a 1,28), cada golpe sai até 8% mais rápido ou lento, e às vezes
  a arma fica um instante presa no alto. O que voa ou corre pela arena guarda o tempo escrito (`steady`).
- O golpe que abre a cadeia avisa pelo menos 0,4 s de verdade; o que emenda, 0,3 s (`test_boss_catalog`).
- Os guardas ligam no máximo dois golpes e batem com 40% da força: quem decide a luta é o chefe.
- O jogador de mentira que só segura o escudo já não derruba o Grashnak: contra ele é preciso rolar ou aparar.

### Os pés entre os golpes (24/12)

`BossFooting`: entre um golpe e outro o chefe rodeia, recua ou avança devagar, sempre de frente para o herói, em
vez de esperar parado. No último terço da abertura ele já se reposiciona. E quem se empolga leva troco: depois de
dois golpes na mesma abertura, cada um a mais tem 45% de chance de tirá-lo dela com um golpe que alcança, com o
aviso inteiro. Não vale com a postura quebrada nem na fúria do Aldric.

| Tempo parado, sem golpe a caminho (fase 1 / 2 / 3) | Antes | Agora |
|---|---|---|
| Grashnak | 47% / 41% | 39% / 38% |
| Aldric | 41% / 29% / 28% | 37% / 22% / 29% |
| Mire | 45% / 40% | 40% / 34% |
| O guardião | 50% / 45% | 43% / 37% |
| Varric | 49% / 42% | 39% / 39% |
| Frostmane | 34% / 36% | 27% / 31% |
| Ironhide | 42% / 38% | 38% / 31% |
| Grubnik | 60% / 48% | 53% / 49% |

O que sobra é quase todo de postura quebrada, levantar e o começo das aberturas, que são a hora do herói. Medido
com `tests/shots/boss_arena.tscn` (`rhythm` no relatório), 6 lutas por chefe.

### O Rei Goblin e a âncora (24/12)

O trono fica entre as unhas de uma âncora de 10 m, a ponta da Corrente (`features/floor/king_anchor.gd`),
como pede `andar1_completo.md` §8. Na segunda fase ele a puxa e ela range. Quando ele cai, 2,6 s depois, ela
se solta em três trancos, com poeira, tremor e um dobre fundo, e fica pendurada; quem volta depois a
encontra solta, e "Restaurar mundo" a finca. O que acorda a ilha do Grande Lago é o registro da vitória
(`BossLedger`, `floor_boss`), não a cena.

- **Puxão da corrente** (fase 2, de longe): três faixas acesas no chão, da âncora até além do herói; os elos
  saltam 0,85 s depois. Sai-se de lado, rola-se por dentro ou pula-se.
- **Volta inteira**: responde a quem roda para as costas dele. Vermelha: só se rola.
- **Correntes de golpes**: três na primeira fase, até quatro na segunda, sorteadas; antes elas estavam escritas
  e nunca saíam (faltava `chain`).
- O golpe segurado continua o mais forte do andar (100, ordem de força do dono) e é o que mais avisa. Os
  outros caíram: combo 28/34 → 18/24, salto 54 → 42, corrida 46 → 40, rugido 26 → 22.

### O Mire que muda de forma (24/12)

Vida 1600 → 2700 e quase todo golpe mais fraco (chicote 18/20 → 15/17, baque 34 → 28): a luta era curta e cada erro custava demais.

- **Mergulho** (`features/floor/bog_dive.gd`): vira poça, corre para baixo do herói com as espadas de fora,
  para, e o anel mostra onde vai dar o bote, 0,8 s depois. Fica esparramado 2,5 s.
- **Bocada** (fase 2): suga e morde na frente. Dourada, se apara; engasgado, 3 s de abertura.

Nas duas lutas os guardas esperam: não começam golpe com o do chefe a caminho, nem dois ao mesmo tempo.
E o golpe do chefe pega neles também (`clumsy` no `BossCatalog`): 40% da vida, tontos por 1,2 s e o golpe
deles perdido. Trazer o guarda para a frente do cutelo é o jeito esperto de se livrar dele.

**Ferro da Corrente** (§8 do plano do andar): o Mire deixa 8, Varric 4 e Ironhide 3, além da arma de cada um.

**O mapa do Capataz** (`features/floor/foreman_dig.gd`): vencido, a tela conta do mapa e um X vermelho aparece no
mapa do mundo, no pé da serra da mina, a leste. Lá, uma lasca da Corrente de pé, um carrinho quebrado, um lampião e
duas tábuas cruzadas na terra mexida. Três enxadadas na tecla de interagir trazem o baú: 4 de Ferro da Corrente,
2 poções, 160 moedas. Dá para achar e cavar sem o mapa.

Falta do mesmo quadro: o uivo que chama montaria (Lobo Alfa: o jogo ainda não tem montaria comum) e a comporta do
forte (Varric: as três comportas são da missão de Eastwater).

### Tower Roc e as elo-torres

Três torres de vigia da corrente nos morros do leste (`world/link_towers.gd`), com escada por fora e um
ninho no alto. A ave (`features/roc/`) dorme de noite, dá voltas de dia e avisa com um grito quem sobe.
Só briga com quem bate nela ou mexe debaixo do ovo: bicada, dois golpes de vento e mergulho com o anel
no chão; com 30% da vida desiste e voa para a outra torre. Três carnes cruas e ela deixa o herói se
segurar na pata e o leva à torre seguinte; depois disso vem buscá-lo em qualquer uma das três. Usa só a
tecla de interagir. De duas em duas voltas traz um porco nas garras e come no ninho (não há ovelha no
jogo). A missão da menina da pipa (Nest Egg) é do [MUNDO] e
conta cada carne dada.

### Shelltick

O carrapato de casco (`features/mobs/shelltick_tactics.gd`) espera no teto do aqueduto, da toca e do
templo. Estala, mostra o anel e cai 0,6 s depois. Nas costas do herói bebe 1,8% da vida por gole, nunca
mata, e a rolada o arranca e o deixa tonto. Cheio, fica lento e o golpe dói três vezes mais; morto
assim, estoura, e o cheiro chama os lobos a até 60 m.

Também se agarra a quem anda (`features/mobs/tick_riders.gd`): três na barriga da Old Barrow a cada trecho
entre paradas (`features/barrow/barrow_ticks.gd`), que caem em quem corta caminho por baixo dela, e ela
agradece com um gemido a quem limpa os três; e um em cada cinco bois e porcos soltos no mato, já cheio.

### Lockjaw, o baú que morde (25/12)

Bicho novo (espécie própria, `lockjaw_model.gd`, `lockjaw_tactics.gd`, `arts/jaw_arts.gd`; peças de
`tools_src/build_lockjaw.py`). A caixa é a mesma do `DungeonChest`; dentro mora um caranguejo de seis
pernas, com dentes, língua e olhos de haste. Um na sala do tesouro da torre, em frente ao baú de
verdade, e um no alto da rampa da cidadela, atrás dos dois goblins.

- **O sinal**: a cada seis segundos e meio a tampa respira e dois olhos aparecem na fresta.
- **Quem abre** leva o bote (0,6 s para sair de perto). **Quem bate primeiro** o pega dormindo: o
  golpe dói 2,5 vezes mais e ele cambaleia 1,7 s.
- **Três armas que se ligam**, até quatro golpes: a mordida (uma, ou três seguidas), a língua (reta
  até 4,4 m, dupla, ou em volta) e a caixa, que fecha e despenca. De tampa fechada o golpe do herói
  entra a um quarto.
- Largado, volta ao lugar e se fecha de novo, inteiro. Morto, deixa as poções que havia no baú.

### Gloamwing, a mariposa da mina (25/12)

O primeiro bicho que voa no andar (`gloamwing_model.gd`, `arts/wing_arts.gd`, peças de
`tools_src/build_gloamwing.py`, voz sintetizada em `tools_src/compose_moth_voices.py`). Duas delas no
escuro da galeria funda da mina, longe dos goblins (eram três: na primeira caverna do andar, tiravam mais
vida que a cidadela inteira).

- Paira a 1,3 m do chão, ao alcance da espada, e um golpe a atordoa: é leve (95 de vida).
- **Os olhos das asas acendem** antes de cada acerto e apagam nele: no escuro, é o aviso.
- Seis golpes, até quatro ligados: mergulho de longe, três arranhões, bater de asas, giro, subida e
  queda (abre escudo) e o recuo voando. Em bando, uma de cada vez (`PackHunt`).

### Brinebell, a medusa do templo (25/12)

O templo afundado só tinha slimes, uma armadura e carrapatos. Agora duas medusas boiam nele: uma entre
as poças do salão, outra sozinha no fim da descida de trás (`brinebell_model.gd`, `arts/bell_arts.gd`,
corpo de `tools_src/build_brinebell.py`, voz sintetizada em `tools_src/compose_jelly_voices.py`).

- Sem animação gravada: os oito tentáculos e os quatro braços são correntes de ossos que perseguem uma
  direção e atrasam mais quanto mais longe do sino; o golpe só diz para onde elas querem ir.
- **A lanterna de dentro acende** antes de cada acerto.
- Sete golpes, até quatro ligados: três bolhas de salmoura com o anel onde caem, jato de cabeça, duas
  chicotadas, giro de tentáculos abertos, subida e queda, recuo num jato, e o **choque**: encolhe por
  um segundo com o anel de 3,1 m no chão e solta raios em volta. Sai-se do anel ou bate-se antes: um
  golpe a atordoa por 0,25 s e desfaz o choque.
- Medido com o piloto (6 lutas de cada): uma sozinha custa de 0 a 77% da vida só com a espada e de 11 a
  43% com escudo; duas juntas, só com a espada, de 36 a 95%.

### Delvemaw, o verme do pomar (25/12)

A ravina só tinha javalis e carrapatos. Agora um verme cava entre as macieiras e outro na sala do lado
(`delvemaw_model.gd`, `arts/worm_arts.gd`, `delve_tactics.gd`, corpo de `tools_src/build_delvemaw.py`,
voz sintetizada em `tools_src/compose_worm_voices.py`).

- Espera e anda **debaixo da terra**: só se vê o monte. Bater no monte dói 0,3 do normal, mas a
  desenterra.
- Sete golpes, até quatro ligados: corre por baixo e estoura no anel onde o herói estava, três mordidas,
  varrida rente ao chão, giro de broca, três torrões cuspidos, sumir e sair longe, e o corpo inteiro que
  **despenca em linha**: alcança 3,6 m, e depois a cabeça fica presa por um segundo e o golpe dói 1,6.
- Medido com o piloto (6 lutas de cada, sem o pedaço da terra): de 15 a 90% da vida só com a espada, de 8
  a 43% com escudo.

### Hoarskull, o frio que veste uma caveira (25/12)

A toca da Frostmane só tinha lobos e carrapatos. Agora a caveira de um lobo, carregada por vinte e dois
cacos de gelo, guarda o baú da sala do lado e outra o poço de luar do salão (`hoarskull_model.gd`,
`arts/hoar_arts.gd`, `hoar_tactics.gd`, peças de `tools_src/build_hoarskull.py`, voz sintetizada em
`tools_src/compose_rime_voices.py`).

- Não tem osso nem animação: cada caco tem um lugar em cada formação e voa até ele. Os mesmos cacos são
  coroa e braços em guarda, e no golpe viram **espada** (três cortes), **anel** que gira, **lança** na
  investida, **leque** que atira três e somem um a um, e a fila de **espinhos** que sai do chão.
- O estilhaço avisa com o anel de 2,8 m e espalha tudo: por um segundo ela fica nua e o golpe dói 1,8.
- Olhos e gelo acendem antes de cada acerto. Sete golpes, até quatro ligados.
- Medido com o piloto (6 lutas de cada): de 0 a 72% da vida só com a espada, de 5 a 61% com escudo.

### Murkcap, o cogumelo que anda (25/12)

O Lodaçal só tinha slimes. Agora um cogumelo entre os das celas arrancou as próprias raízes, e outro mora
no fundo do poço (`murkcap_model.gd`, `arts/cap_arts.gd`, `cap_tactics.gd`, `spore_cloud.gd`, corpo de
`tools_src/build_murkcap.py`, voz sintetizada em `tools_src/compose_cap_voices.py`).

- Anda nas seis raízes, três de cada vez; duas viram braços na chicotada.
- Sete golpes, até quatro ligados: duas cabeçadas de chapéu, chicote de raiz, pião que persegue, pulo que
  esmaga, três bolas de esporo, pulo para trás, e a **nuvem**: fecha o chapéu até o chão (a espada vale um
  quarto) e solta esporos que ficam 4 s no lugar e tiram 2,2% da vida a cada meio segundo. Nunca matam.
- **Fogo estoura a nuvem**, e ela fere quem estiver em volta, a dona também.
- Medido com o piloto (6 lutas de cada): de 0 a 77% da vida só com a espada, de 8 a 61% com escudo.

### Goblin Carter

A carroça roubada (`features/road/road_getaway.gd`) é um encontro das estradas: no leste, longe do
caminho da Old Barrow, uma emboscada em cada duas vira ela. O carroceiro puxa pelo varal a 1,2 m/s,
com três goblins em volta. Visto o herói (22 m), o bando vem e a carroça dispara a 3,6 m/s; quando só
sobra metade do bando, a 5,9, mais que a corrida e menos que o disparo do herói.

- **A escolha:** quebrar uma roda (60 de vida, bambeia mais a cada golpe) para a carroça e deixa o
  carroceiro tonto por 1,6 s, mas com o bando inteiro de pé. Cuidar do bando primeiro é correr atrás.
- **Perder:** depois de 150 m de fuga, com o herói a mais de 55 m, ela some e a carga vai junto.
- **Ganhar:** vencidos todos, a carga dá 70 moedas e duas poções. Fica guardado como o pedágio.
- Na frente dela o carroceiro atropela; o escudo segura e a rolada escapa.
