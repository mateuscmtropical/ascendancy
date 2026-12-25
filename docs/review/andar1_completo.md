# Andar 1 completo: "The Mooring"

Pedido do dono (P52, 21/12): terminar o andar 1 com criatividade, criando o que falta. Mapa por cima do
desenho dele: `docs/review/andar1_completo_mapa.jpg`. A posição de cidade, vila, posto, bandido, lago e
chefe é **do dono** (`world/floors/floor1_layout.json`) e não muda.
**Tudo o mais aqui é do Claude: ideias, nomes e todo número. O dono não escolheu nenhum.** Nome de
jogo aparece só como referência: nada de arte, nome ou texto deles entra no jogo.

## 1. A ideia que amarra tudo: a Corrente

Uma corrente do tamanho de uma montanha desce do andar 2 e está amarrada no sudeste. É ela que segura os
dois andares juntos. Quem a amarrou, há séculos, deixou obras enormes por todo o andar: o aqueduto que dava
água à obra, as torres que vigiavam os elos, a muralha que segura a âncora. Depois a corrente arrebentou uma
vez. Um elo caiu e abriu o Grande Lago; outros viraram marcos no campo.

Hoje o Rei Goblin tomou a âncora e tem a chave. O ferro da corrente (**chain-iron**) é o que os bandidos
roubam, os ferreiros querem e o que faz armadura vazia andar. O Cavaleiro Renegado jurou guardar a chave e
quebrou o juramento. O herói sobe pela corrente quando ganha a chave.

Por que isto serve ao jogo: o objetivo final **se vê do primeiro minuto**, de qualquer ponto do andar, sem
marcador na tela. Todo lugar do dono ganha um motivo para existir, e as ruínas contam a mesma história.

| De onde vem | O que pego |
|---|---|
| Sword Art Online, Aincrad: andares empilhados, o de cima à vista no céu, o chefe guarda a passagem | subir é o objetivo do mundo, e ele está sempre à vista |
| Elden Ring, a Térvore vista de todo lugar | um marco gigante só, que orienta sem mapa |
| Zelda Breath of the Wild, castelo no centro do horizonte | o fim do jogo aparece no começo e puxa |

## 2. O que o andar é hoje (22 fotos tiradas dentro do jogo em 21/12)

| Lugar | Estado honesto |
|---|---|
| Vila inicial | rica e viva; é a régua |
| Vila oeste e vila leste | boas: casas coloridas, largo, árvores. A rua de terra morria no gramado depois de uns 120 m |
| Cidade grande e cidade média | muro em volta de um campo marrom com poucas casas, no meio do capim. Sem rua, sem gente |
| Posto norte, posto leste | pátio grande e vazio com uma torre |
| Posto do meio (tomado) | muro quebrado e poucas barracas |
| Acampamentos e forte | têm forma; o caminho deles acabava no nada |
| Lago | disco azul liso com uma moita no meio |
| Castelo do sudoeste | bom, mas sozinho |
| Chefe do andar, oeste, norte, sul, leste, ilha | montanha vazia, sem lugar nenhum |
| Campo aberto | bonito e sem nada para achar |

Faltava, em ordem de peso: **estrada ligando dois lugares** (não havia nenhuma), vida nas cidades, 7 dos 8
lugares de chefe, bicho próprio de cada região, coisa acontecendo na estrada, missão fora da vila e segredo.

## 3. As duas imagens do dono: onde cada ideia entra

São exemplo de nível, não planta. Leitura do que elas têm em comum: vários marcos altos por vista, cidade
que sobe a encosta com telhado acima do muro, obra antiga gigante ao lado de casa pequena, e água, falésia,
plantação e estrada no mesmo quadro. Tudo isso vira "obra de quem amarrou a corrente".

| Ideia da imagem | Onde entra no nosso mapa | Como fica nosso |
|---|---|---|
| Cidade murada subindo a encosta, telhado vermelho acima do muro | **Glasshaven**, a cidade grande (3650, -3650) | terraços na serra, estufa de vidro no topo, torre do relógio |
| Aqueduto de dois andares de arcos sobre a água | **The Long Arches**, de Glasshaven até a vila leste, com a garganta do rio em (3890, -2900) | dá água à vila; dá para andar em cima; uma missão o faz correr de novo |
| Aqueduto partido em primeiro plano | um ramo dos arcos, aos pedaços, até o posto do meio (1860, -1785) | bandidos usam o vão como portão; o salto entre arcos é a rota de cima |
| Torre de pedra sozinha no penhasco | três **elo-torres** nas falésias do leste, da garganta ao forte | ninho da ave gigante; do alto se vê a próxima |
| Trigo dourado | em volta da vila oeste (-2510, 1640) e ao pé de Glasshaven | os espantalhos que andam moram ali |
| Rio verde entre falésias até o mar | da serra do nordeste, sob os arcos, até o lago do sul | rio de verdade, com margem, ponte e vau |
| Visto das costas de uma criatura alada | carona na ave gigante (§7) e, já pronto, nas costas da Old Barrow | a vista em movimento vira jogo |
| Vila de pedra e enxaimel em níveis na rocha | **Anchorfoot**, na ravina da Key Road (3760, 4080), última parada antes do chefe | umas 20 casas em quatro patamares |
| Muralha antiga gigantesca talhada na montanha | **The Anchor Wall**, atrás de Anchorfoot, fecha a ravina antes do chefe do andar | a argola da corrente presa nela; chaminés minúsculas ao pé |
| Estandartes compridos | na Anchor Wall | cor e emblema nossos (vinho e ocre, um elo); nada de azul nem do brasão da imagem |
| Torre redonda e arcos em ruína na subida | na Key Road, um arco a cada curva | moldura: cada arco mostra a muralha maior que o anterior |
| Fumaça e neblina | Anchorfoot de manhã | neblina baixa até o sol passar da muralha |

## 4. Regra das vistas

De qualquer ponto de estrada o jogador vê três coisas: a corrente (longe), um marco da região (médio) e algo
a menos de 300 m que não estava no mapa. Morro e curva escondem e devolvem a vista.
Referência: a "regra dos triângulos" de Breath of the Wild, em que o relevo tapa e revela, e coisa pequena é
posta para chamar de longe ([Nintendo Life][botw-tri], [GMTK][botw-gmtk]). Critério de pronto: foto a cada 500 m
de estrada, e nenhuma sem marco nem coisa a ir ver.

A volta de 24/12 (73 fotos, uma a cada 500 m) mostrou que quase todas falhavam: estrada, flores e serra, e nada a ir
ver. A resposta são os **lugares da beira da estrada** (`world/wayside_plan.gd`, `features/road/waysides.gd`): 154, de
17 tipos, um a cada 300 m mais ou menos, escolhidos sobre o relevo por `tools_src/plan_waysides.gd`, de preferência na
curva, onde quem vem os vê bem à frente.

| Lugar | O que se vê e se faz | Referência e o que pego |
|---|---|---|
| Elo caído, com velas e fitas | alguém reza; as fitas se leem | santuário de beira de estrada: a corrente é a religião daqui |
| Costelas de um bicho que andava | passa-se por baixo; um estudioso conta as costelas; baú atrás | a colina que anda já teve irmãs (§6.4) |
| Torre de vigia partida | a escada de dentro sobe até o soalho, com baú e vista | Elden Ring e Zelda Breath of the Wild: subir paga |
| Pedras em pé | os sinais acendem de noite; uma laje para ler | menires de Zelda Breath of the Wild |
| Marco de pedras com bandeirolas | fica no pé da serra e se vê de longe | cada um que passou deixou uma |
| Gigante inacabado | canteiros trabalhando, quem paga sumiu | o colosso inacabado de Naxos |
| Carvalho oco com porta | alguém mora ali e não quer visita: bata | conto de fadas |
| Carvoeiro, serradores, colmeias, pomar, porqueiro ou vaqueiro com o cercado | gente trabalhando | The Witcher 3: a região explicada pelo ofício |
| Pintora, cemitério, acampamento, banca, abrigo com a placa das distâncias | parar, ler, comprar, saber para onde ir | Ghost of Tsushima: cena pequena, sem marca no mapa |

A segunda volta mostrou que só isso não bastava: entre um lugar e outro a estrada continuava nua. Por isso ela agora é
**acompanhada** (`world/roadside_plan.gd`, `features/road/roadsides.gd`, traço de `tools_src/plan_roadside.gd`), e o
que a acompanha diz em que região se está:

| Onde | O que acompanha a estrada |
|---|---|
| Key Road, Watch Road, Crown Road, Oathbreaker's Road (vão à Âncora ou à coroa) | postes de pedra com corrente pendurada; lampiões e estandartes na Key Road |
| Norte e pé da serra | muro de pedra solta, com pedaços caídos |
| Campo do centro, do sul e do oeste | cerca de varas, porteira aberta, medas de feno atrás |
| Barrow Road | postes tortos com a corcova dela talhada, um sino e uma fita |
| Chegada das vilas e cidades | lampiões que se acendem ao anoitecer |
| Todas | marco a cada 500 m; 12 arcos em ruína por onde a pista passa |

Falas, números e nomes: do Claude.

## 5. Estradas (feitas neste ramo)

25 estradas, 55,6 km, traçadas sobre o relevo: ligam todos os lugares do dono, com aterro e corte no terreno,
pintadas no chão e no capim, sem casa nem pedra em cima. A Barrow Road é um laço de 13,2 km no sul, com
quatro paradas.

O que acontece na estrada (P = pronto, F = fila da §12):

| Evento | O que o jogador vê e faz | Referência e o que pego | |
|---|---|---|---|
| **Old Barrow, a colina que anda** | bicho do tamanho de um morro com uma feira nas costas dá a volta em dois dias do jogo. Deita na parada, a cauda vira rampa; quem perdeu corre e pula no cesto | Elden Ring, mausoléu andante: construção que anda, sino que se ouve antes de ver ([Dual Shockers][er-maus]). Dragon's Dogma 2, carro de boi: viagem lenta com perigo ([PC Gamer][dd2-travel]). Riders of Icarus: a montaria é o lugar | P |
| **Ataque noturno a bordo** | de noite, em movimento, três goblins sobem pela cauda; a guardiã toca o sino depressa | Dragon's Dogma 2: goblins atacam o carro de boi à noite ([Destructoid][dd2-cart]) | P |
| **Carroça emboscada** | goblins em volta de uma carroça virada. Salvou: o carroceiro abre loja na próxima parada. Ignorou: a carroça fica queimada ali | Dragon's Dogma 2: comportamento e probabilidade em vez de cena roteirizada ([Kotaku][dd2-kotaku]) | P |
| **Pedágio** | bandidos cobram na ponte sob os arcos partidos. Pagar, lutar ou passar por cima, pelo aqueduto | Skyrim, torres de Valtheim: a bandida cobra passagem | P |
| **Lasca da corrente** | a corrente range, uma lasca cai com rastro de luz. Quem chega primeiro leva chain-iron; os linkmites também vêm | Breath of the Wild, fragmento de estrela: luz ao longe, prazo curto | P |
| **Chegada na parada** | quando ela chega a uma vila, o povo vai à parada e acende lanternas | Zelda Majora's Mask: gente com hora; The Witcher 3: pontos de interesse em vez de rota fixa ([Kotaku][w3-day]) | P |
| **Viajantes** | gente a pé e mula de carga entre vilas, param à noite em volta do fogo | The Witcher 3; Dragon's Dogma 2, acampamento | P |

## 6. Região por região

### 6.1 Home Fields (centro) — a chegada
- **Tema:** campo aberto e seguro. Da praça se vê a corrente; aos 29 s de jogo novo a Old Barrow aparece na
  Home Halt, a 280 m do centro. É o convite para sair. *(Breath of the Wild, planalto inicial: o mundo todo à vista antes da
  primeira escolha.)*
- **Bichos:** javali, slime, cavalo, vaca (existem). **Chefe:** mina abandonada ao sul (110, 1300), a primeira.
- **Segredo:** as quatro placas das paradas, lidas em ordem, dizem quando a Old Barrow dorme de verdade.

### 6.2 Westfold e os trigais (oeste) — montada em 22/12, espera o olho do dono
- **Por que esta região primeiro:** é onde a Old Barrow para na primeira volta e onde passa a estrada da vila
  inicial para o oeste; era campo vazio; recebe os dois bichos novos; não depende do sim sobre Glasshaven.
- **Tema:** uma crista de trigo alto (1,2 m) em talhões de cores diferentes, com o vento passando em ondas, e no
  alto um **elo partido da Corrente, de 64 m, com um moinho girando dentro dele** (*Linkmill*). Silhueta: um anel de
  ferro mordido com quatro pás no meio; não há outra no andar.
- **O que se faz:** o moleiro pede a missão *The Late Harvest* (quatro Threshers, de noite).
- **Segredo:** o elo se escala por dentro do moinho. Escada até a galeria (14 m), um cesto na ponta das pás (volta
  de 60 s), a fenda da barra (26 m), a escada pregada no ferro, o tabuado do topo (64 m) com o baú, e uma prancha
  de onde se pula na meda de palha.
- **Alternativa:** cruzar o trigo em vez da estrada: é mais curto e é onde os espantalhos estão.
- **Vida:** ceifadores, gente no terreiro e carregadores de dia; à noite recolhem e fica só o moleiro. O pedaço que
  falta no elo caiu no trigo atrás dele, e os Linkmites o comem.
- **Referências:** os moinhos e as Torres Divinas de Elden Ring (marco que se vê de longe e em que se sobe);
  o moinho que vira caminho em Zelda: Ocarina of Time; o elevador que se pega andando em Dark Souls; a lavoura que
  explica a vila em The Witcher 3, White Orchard ([wccftech][w3-level]). Distâncias, alturas e tempos: números do
  Claude.
- **O trigo pega fogo** (24/12): uma bola de fogo queima o talhão inteiro e as passagens de terra o seguram; o
  espantalho apanhado corre em chamas. A fileira com um espantalho a mais (um viajante enfeitiçado) está montada.

### 6.3 Oathbreaker's March (sudoeste)
- Castelo do Cavaleiro Renegado (outra frente faz a masmorra). O caminho até lá tem estátuas de cavaleiros
  viradas de costas para o castelo. Mata fechada com a ravina do Javali Ancestral (-1130, 2730).
- **Referência:** Elden Ring, chegada ao Castelo Morne: o castelo inteiro na ponta do caminho.

### 6.4 The Drowned Link (sul, o Grande Lago)
- O elo caído aparece fora da água como um arco de 60 m; a ilha é coberta de mato. Neblina ao amanhecer.
- **Caminho:** barca da Lakeside Halt. **Alternativa:** andar sobre o elo. **Vivo:** pescadores, garças de lanterna.
- **O segredo do andar:** a ilha é a companheira da Old Barrow, dormindo há séculos debaixo do elo. Quando a
  âncora é solta, ela **se levanta**, e as duas passam a andar juntas.
- **Referências:** Zelda Majora's Mask, a tartaruga gigante que era uma ilha; Riders of Icarus, criatura lendária
  como prêmio do lugar.

### 6.5 Spirewick (noroeste, a cidade média)
- Cidade do cone, com avenidas de árvore fechada. À noite as janelas do cone acendem uma por uma; a última
  é a do sineiro. Serra ao norte com o Lobo Alfa (-1700, -4080); de noite os uivos respondem ao sino.
- **Referência:** Genshin Impact, Mondstadt: um marco só, visto de toda rua.

### 6.6 Glasshaven e a serra (nordeste): a cidade em níveis
Lista completa na §9.1.

### 6.7 The Long Arches (do nordeste ao leste)
- 5 km de arcos: inteiros sobre a garganta, tomados pelo mato perto da vila leste. Um ramo partido vai até o
  posto do meio.
- **O que muda no mundo:** a missão *Water for Eastwater* abre as comportas uma a uma. A água volta a correr em
  cima dos arcos, cai em cascata onde eles quebram, e a fonte seca da vila leste enche.
- **Referências:** imagem 1 do dono; Zelda Breath of the Wild (mexer na água muda o lugar); Dark Souls e Elden Ring
  (a obra que se vê de baixo é caminho por cima).

### 6.8 Eastwater, o forte e as falésias (leste)
- Vila do rio. O forte dos bandidos (4250, 700) cobra dela o que sobra de água. Torre do Capitão (4260, -380).
- **Alternativa ao portão do forte:** de noite, pelo leito seco do aqueduto que entra por trás do muro.
- **Referência:** Elden Ring, Stormveil: portão da frente ou lateral ([AOTF][er-side]); prêmio nos telhados
  ([Gamer Guides][er-roof]).

### 6.9 The Anchor (sudeste): a chave
Anchorfoot e a Anchor Wall: lista completa na §9.2. Atrás dela, a cidadela do Rei Goblin.

### 6.10 Almostead: as aldeias dos slimes grandes (mata, longe de tudo) — montadas em 24/12

Pedido do dono: o slime grande não mora perto das cidades, tem comunidades, e slime caça lobo e
javali. São cinco (`world/almostead_ground.gd`), todas a mais de 1,4 km de qualquer cidade ou vila:

| Onde | Perto de |
|---|---|
| (-3390, -1050) | o poço de Mire, na serra oeste |
| (-150, 2910) | a margem norte do Grande Lago |
| (3930, 150) | entre o East Post e o forte |
| (990, -2850) | a mata ao norte do Middle Post |
| (1290, 1650) | a sudeste da vila inicial, a mais perto dela (2 km) |

- **A ideia:** engoliram gente um dia e guardaram a forma. Fazem o que viram pela janela: casas que
  são só a cara de uma casa, com porta de verdade colada na frente; mesa posta com pedra no prato;
  varal de couro de lobo e javali; placa com quase letras. No meio, a manilha da Corrente que
  enferruja na água: é dali que slime nasce, e é ferro que eles procuram no sangue da caça.
- **Como se acha:** uma trilha sai da estrada, com um aviso de gente na entrada. Na beira da mata há
  o esconderijo de quem vigia, com um caderno; cada um conta um pedaço.
- **Quem mora:** quatro grandes e cinco pequenos, que não saem da clareira. Num raio de 420 m há lobo,
  javali e bando de slime com um grande à frente. À volta da vila inicial nenhum bando leva o grande.
- **O achado:** o baú de quem não voltou, atrás da casa alta.

### 6.11 Holdfast (norte, a sul da estrada de Spirewick) — montada em 24/12

Nasceu da terceira imagem que o dono mandou (só o nível e o clima: uma árvore enorme com vida em volta). Antes havia
ali 2 km de campo vazio entre a vila inicial e a serra.

- **Tema:** uma árvore de 70 m que cresceu por dentro de um elo caído e não o larga. Ela bebe o ferro: as folhas são
  azul-esverdeadas, como cobre velho. O povo acredita que, enquanto ela segurar o elo dela, a Corrente segura.
- **O lugar** (`world/holdfast_ground.gd`, `features/town/holdfast.gd`): um monte com a vila em volta do pé, quinze casas
  (cinco delas tocas debaixo das raízes), praça com banca de pano e de comida, pátio da tinta. A tinta "Holdfast blue"
  só se faz com folha caída.
- **O que se faz:** encostar o ouvido no ferro, no oco da árvore; subir a escada em volta do tronco até o mirante no alto
  do elo, com baú; atravessar a garganta por uma raiz; descer ao píer da lagoa, onde andam barcos a vela.
- **De noite:** cordões de lampião da praça ao tronco.
- **Vista:** aparece da estrada do norte e de longe, por cima da mata.

### 6.12 A roça em volta das cidades e dos postos — montada em 25/12

Toda muralha dava num gramado vazio; só a vila inicial e um lado de Westfold tinham lavoura.

- **O que é** (`world/farm_belts.gd`, traçado por `tools_src/plan_farms.gd` sobre o relevo): uns 600 talhões em oito
  lugares, numa grade girada e um pouco torta, com sebe, renque de árvores ou passagem entre um e outro. *(The Witcher
  3, Velen e White Orchard: a colcha de talhões é o que diz que ali mora gente.)*
- **Cada lugar planta o que combina com ele:** Glasshaven e Westfold, trigo; Eastwater, cevada, pomar e horta;
  Spirewick, a cidade da chama, lavanda para as abelhas que dão a cera; North Post, cevada e gado; East Post, gado.
- **Dois contam o que houve:** o Middle Post, tomado, tem papoula no meio do trigo e casas vazias com um recado na
  porta; em volta do forte dos bandidos o campo está queimado.
- **Gente e bicho:** casas de fazenda com quem trabalha nelas, ceifeiros no restolho, vacas nos pastos cercados. Bando
  de bicho de luta não mora na roça.
- **No mapa do jogador** os talhões aparecem pintados.
- **O que se acha no meio dela** (16 pontos, `tools_src/plan_farm_finds.gd`; nenhum tem marca no mapa): quatro casas de
  colmeias na lavanda de Spirewick, com mel; dois arados parados num elo enterrado; quatro medas ocas onde alguém
  dormiu; o espantalho de casaco de sargento; a pipa presa no linho; a pedra que conta a chuva de cada ano; o túmulo da
  vaca que abria porteiras; a espada de quem guardou o Middle Post; a única macieira que não queimou, com um pote no
  pé. *(The Witcher 3: tesouro sem marca, a cena diz quem o deixou.)*
- **As abelhas** deixam em paz quem anda e vão atrás de quem corre no meio delas, por 7 s ou 26 m; a ferroada leva 1,5%
  da vida e para nos 30%. *(Breath of the Wild, abelhas; Red Dead Redemption 2.)*

## 7. Bichos novos

Cada um com ficha completa: onde, como se lê, o que faz, como se vence, o que deixa. Andar 1: poucos golpes, avisados.

| Bicho | Onde | O que faz | Como se vence | Referência e o que pego |
|---|---|---|---|---|
| **Shelltick** (carrapato de casco), montado em 24/12 nas cavernas | debaixo da Old Barrow e no gado | cai de cima, gruda e suga; enche e fica lento | rolar solta; bater cheio estoura e atrai lobo | Dragon's Dogma 2: agarrar e ser agarrado |
| **Thresher** (espantalho), montado em 22/12 | trigais de Westfold, só de noite | parado numa cruz entre espantalhos; anda em saltos secos só quando a câmera não olha; a menos de 3,4 m larga o disfarce e luta 7 s | andar olhando para ele, ou bater primeiro; de dia é só palha, nem a trava de mira o acha | Elden Ring, espantalhos do campo; Super Mario, Boo; Doctor Who, os anjos: só anda sem ninguém olhando |
| **Linkmite** (cupim de ferro), montado em 22/12 | em volta do caco do elo, em Westfold | de frente a casca segura golpe de mão; fecha-se (0,8 s de aviso) e rola em linha reta | sair da frente com ferro ou pedra atrás: ele bate e fica 4 s de barriga para cima, sem casca | Monster Hunter Rise, Konchu: o casco manda usar o terreno |
| **Lantern Heron** (garça de lanterna) | rio e lago, à noite | não luta; foge andando com uma luz no bico | seguir sem correr leva a um segredo | Genshin Impact, Seelie; Breath of the Wild, coelho brilhante |
| **Goblin Carter** (goblin carroceiro), montado em 24/12 | estradas do leste | puxa carroça roubada; foge com ela se perder | parar a roda antes do bando | Dragon's Dogma 2, goblins na estrada; Overlord: goblins com tarefa e chefe, não só monstro ([ANN][ov-carne]) |
| **Tower Roc** (ave gigante), montada em 24/12 | três elo-torres | leva ovelha para o ninho; não ataca quem não mexe no ovo | não é para matar: carne crua três vezes e ela deixa segurar na pata | Dragon's Dogma 2, grifo: segurar e voar junto; Riders of Icarus: aproximar e domar, voar é o prêmio ([wiki][roi-fly]) |

Vida, dano, distâncias e tempos dos montados são números do Claude. O fogo queima o espantalho e se espalha no trigo
(`features/westfold/wheat_fire.gd`).

**Tower Roc é a surpresa grande depois da Old Barrow:** a primeira vez que o jogador voa, sem ter montaria,
de torre em torre ao longo dos arcos. É a imagem 1 do dono virando jogo.

## 8. Chefes: o que cada um tem com a corrente

Lugares, criaturas e números continuam os de `docs/review/chefes_e_masmorras.md`. O que se soma:

| Ponto | Ligação | Prêmio extra |
|---|---|---|
| Rei Goblin (sudeste, chave) | sentado na âncora; a segunda fase puxa a corrente e o chão treme | a chave; o andar muda (§6.4) |
| Cavaleiro Renegado (sudoeste) | jurou guardar a chave e entregou | o set dele (outra frente) |
| Slime colossal (oeste) | cresceu no poço onde o ferro enferruja | chain-iron grande |
| Lobo Alfa (norte) | responde ao sino de Spirewick | uivo que chama montaria |
| Capataz goblin (sul) | cava atrás de lasca | mapa da mina com um X |
| Javali Ancestral (mata) | tem um elo pequeno preso na presa | cabo de arma |
| Capitão dos bandidos (leste) | vende o ferro ao Rei | abre a comporta do forte (P: a chave dele solta a água presa atrás do forte) |
| Guardião do templo (ilha) | guarda o sono da companheira | arma épica (dono) |

## 9. Lista antes de modelar

### 9.1 Glasshaven, primeiro trecho (rua, largo, muro e um arco)

Traçado: uma rua de 90 m que sobe 14 m em duas curvas, da porta do muro ao largo do chafariz; o aqueduto cruza
por cima na segunda curva. Imagens de verdade destas referências são juntadas fora do repositório antes do
primeiro modelo, e a foto da entrega vai ao lado delas.

| Decisão | O que é | Jogo e cena | O que pego |
|---|---|---|---|
| Traçado | rua em curva; do portão só se vê a primeira esquina e, por cima, a torre | Skyrim, Whiterun: degraus e palácio no topo | três níveis, um marco no mais alto |
| Vista que se revela | na segunda curva, sob o arco, a serra e a corrente abrem de uma vez | Elden Ring, porta de Stormveil para Liurnia | apertar antes de abrir |
| Cidade em níveis colorida | reboco creme, ocre e rosado, telha de barro, folha verde | Genshin Impact, Mondstadt | cor quente contra pedra fria |
| Casas (5 neste trecho, 8 ou mais na cidade) | padaria de esquina com chaminé larga; sobrado de balanço sobre a rua; casa-torre estreita; casa com arco por onde a rua passa; casa baixa encostada no muro; depois oficina de vidro, pensão de três andares, casa do relojoeiro | The Witcher 3, Novigrad: riqueza se lê no material ([wccftech][w3-level]) | cada silhueta diz quem mora |
| Chão | terreno moldado: cada lote é um patamar, muro de arrimo e degrau na porta; pedra maior no meio da rua, sarjeta | Dragon's Dogma 2, capital: rua de pedra que sobe | nenhuma casa flutua nem corta o morro |
| Rota alternativa | escada da casa-torre → telhado → canal do aqueduto → desce no largo | Elden Ring, telhados de Stormveil ([Gamer Guides][er-roof]) | subir é escolha e paga |
| Segredo | no canal seco, um quarto de guarda-comporta com cama feita e um baú; a alavanca é a primeira da missão da água | Zelda Breath of the Wild, casa isolada com diário | história sem texto longo |
| Vivo | vidreiro que sopra de dia; menina que solta pipa do telhado; gato na sarjeta (três, montados em 25/12: deixam coçar a orelha e somem quando chove); ao pôr do sol as lanternas sobem a rua uma a uma | The Witcher 3: pontos de interesse em vez de rota ([Kotaku][w3-day]) | poucos, sempre fazendo algo |
| Bicho | pombas que levantam quando se corre | Assassin's Creed II, praças | o jogador mexe na cidade |
| Clima | depois da chuva a sarjeta corre morro abaixo | Zelda Breath of the Wild | a ladeira se sente |
| Defesa | uma vez por semana de jogo, goblins no portão; o povo fecha a rua | Overlord, vila que se arma ([ANN][ov-carne]); Sword Art Online, cidade como lugar seguro | a rua tem função na luta |

Acabamento mínimo por casa: beiral e telha com espessura, madeira e pedra com quina chanfrada, base encardida
e com musgo, janela com fundo e luz, porta que abre, e pelo menos dois sinais de uso (varal, lenha, vaso, placa).
Nenhuma casa da versão de 09/12 entra sem ser refeita. A maquete do Blender vale só como posição e escala.

### 9.2 Anchorfoot e a Anchor Wall

| Decisão | O que é | Jogo e cena | O que pego |
|---|---|---|---|
| Escala | muralha de 90 m de altura, casa de 6 m ao pé | Dragon's Dogma 2 e imagem 2 do dono | a casa dá a medida da muralha |
| Traçado | trilha em zigue-zague, quatro patamares, um arco em ruína por curva | Elden Ring, subida a Leyndell | cada arco mostra a muralha maior |
| Casas (8 ou mais) | pedra embaixo e enxaimel em cima; três encaixadas na rocha; uma dentro do pé da muralha; forja sob o último elo | The Witcher 3, Kaer Trolde: vila entalhada no penhasco | a rocha é parede |
| Vista que se revela | a argola da corrente só aparece inteira do terceiro patamar | Sword Art Online, Aincrad: o andar de cima no céu | o caminho para cima vira real |
| Rota alternativa | pelo passadiço da muralha, entrando pela casa do pé | Elden Ring, lateral de Stormveil ([AOTF][er-side]) | chega à cidadela por cima |
| Segredo | tocar os três sinos da muralha na ordem dos estandartes abre a sala dos amarradores, com o desenho da ilha | Zelda Breath of the Wild, santuário por pista do lugar | anuncia a companheira |
| Vivo | ferreiros batendo no elo; a corrente range e todos param um instante | Overlord, povo que vive ao pé de uma coisa enorme | a corrente é vizinha deles |
| Clima | neblina até o sol passar a muralha, por volta de 0,12 do dia | Elden Ring, manhã em Limgrave | a muralha surge |

## 10. Segredos do andar

1. A ilha que se levanta (§6.4). 2. O quarto do guarda-comporta (§9.1). 3. A sala dos amarradores (§9.2).
4. O espantalho a mais (§6.2). 5. O caminho da garça de lanterna: três por andar. 6. Um goblin a bordo que não
ataca: se poupado três vezes, vira ajudante do mascate da Old Barrow. *(Overlord: goblin também é povo.)*
7. O elo no rio, que toca como sino quando se bate; de noite a Old Barrow responde.

## 11. Missões e ritmo

| Missão | Quem pede | O que muda no mundo | |
|---|---|---|---|
| Stowaways | Maren, guardiã do sino da Old Barrow | três goblins derrubados a bordo, de noite | P |
| The Late Harvest | Odo, o moleiro de Westfold | quatro Threshers derrubados de noite; as cruzes ficam vazias | P |
| Water for Eastwater | fonte seca da vila leste | água nos arcos e na fonte | P |
| The Toll | carroceiro salvo | ponte livre | P |
| Nest Egg | menina da pipa em Glasshaven | a Roc aceita o jogador | P |
| Iron from the Sky | ferreiro da vila inicial | reforço de arma com chain-iron | P |
| The Key | Isaura, que manda em Anchorfoot | a chave do andar é mostrada e fica com o jogador; o andar 2 ainda não existe | P |

| Parte | Tempo (número do Claude) | O que acontece |
|---|---|---|
| Chegada | 0 a 20 min | praça, primeira arma, corrente no céu, Old Barrow chega |
| Primeira volta | 20 a 60 min | embarca, passa por três vilas sem lutar, vê quase tudo de longe, ataque noturno |
| Aberto | 1 a 5 h | escolhe: trigais, mina, arcos, lago |
| Aperto | 5 a 8 h | castelo, forte, comportas |
| Chave | 8 a 10 h | Anchorfoot, muralha, Rei Goblin; a ilha se levanta |

A volta inteira a bordo mostra o andar antes de cobrar dele. *(Red Dead Redemption 2 e o carro de boi de Dragon's
Dogma 2: a viagem lenta é onde o mundo aparece.)*

## 12. Ordem de construção

| # | O quê | Pronto quando |
|---|---|---|
| 1 | **Estradas e Old Barrow** (feito neste ramo) | teste passa; o herói embarca pelo cesto e pela cauda no jogo de verdade; fotos no mundo; fps medido |
| 2 | **Glasshaven, um trecho** (§9.1; montado em 22/12, espera a revisão do dono) | fotos no jogo à altura dos olhos, de longe e à noite, ao lado da imagem 1 e da vila inicial; aprovado antes de espalhar |
| 3 | Glasshaven inteira, com o muro e a estufa | 8 casas ou mais, nenhuma repetida lado a lado; rota de cima completa |
| 4 | The Long Arches e o rio da garganta (primeiro trecho montado em 22/12: da cidade à nascente na serra, sem rio na garganta) | anda-se do portão até a primeira quebra; vista do posto do meio |
| 5 | Anchor Wall e Anchorfoot (§9.2) | a corrente vista da vila inicial; fotos ao lado da imagem 2 |
| 6 | Vida na estrada: carroça, pedágio, viajantes, chegada na parada, lasca | cada um acontece sozinho em 20 min de estrada, no teste sem tela |
| 6b | **Volta a pé pelas 26 estradas** (feita em 25/12): cinco pontes onde o rio prendia o herói, doze lugares nos trechos vazios, a estrada do castelo até o portão, a trilha do morro pela serra | `tests/shots/road_walk.tscn` percorre cada estrada sem ficar preso no chão; `test_road_bridges.gd` e `test_stretches.gd` passam |
| 7 | Bichos novos, um por vez: **Thresher e Linkmite** (montados em 22/12), Shelltick, Carter, Heron | ficha completa, vídeo da luta ao lado da referência |
| 8 | Tower Roc e as elo-torres | voar de uma torre a outra segurando a pata |
| 9 | Lugares de chefe que faltam: cidadela, mina, covil, ravina, torre, templo | regras de `chefes_e_masmorras.md` |
| 10 | Spirewick, postos, lago e a companheira | mesmas exigências da cidade; a ilha se levanta |
| 11 | Missões, segredos, mapa do jogador redesenhado | todas jogáveis do começo ao fim |

## 13. Peso

Nada disto vale se o jogo engasgar. Peça repetida em lote; distância de visão por tipo; marco de longe em malha
simples própria; gente e bicho só perto; tudo o que anda sozinho sai de conta do relógio, não de simulação longe
do jogador. Cada item da §12 entra com fps medido antes e depois na mesma máquina.

## 14. Fontes

Lidas em 21/12. Onde não há ligação, é o que lembro do jogo, sem fonte conferida; as imagens de cada cena são
conferidas antes de modelar (§9).

- Achei só relato, sem confirmação: trajeto do grifo atacando a estrada de Dragon's Dogma 2; desenho em
  patamares de Mondstadt e de Liyue; mapa de muros da cidade-fortaleza de Overlord. Não uso como prova.

[botw-tri]: https://www.nintendolife.com/news/2017/10/zelda_breath_of_the_wilds_ingenious_design_is_all_about_triangles_apparently
[botw-gmtk]: https://gmtk.substack.com/p/how-nintendo-solved-zeldas-open-world
[er-maus]: https://www.dualshockers.com/elden-ring-walking-mausoleum-locations/
[dd2-travel]: https://www.pcgamer.com/dragons-dogma-2s-director-didnt-want-his-game-to-rely-on-fast-travel-travel-is-boring-thats-not-true-its-only-an-issue-because-your-game-is-boring
[dd2-cart]: https://www.destructoid.com/dragons-dogma-2-the-phantom-oxcart-quest-guide/
[dd2-kotaku]: https://kotaku.com/dragons-dogma-2-hideaki-itsuno-fast-travel-boring-1851188719
[w3-day]: https://kotaku.com/a-day-in-the-life-of-a-witcher-3-village-1724508601
[w3-level]: https://wccftech.com/the-witcher-3-dev-answers-questions-level-design/amp/
[er-side]: https://attackofthefanboy.com/guides/elden-ring-should-you-take-the-side-path-or-main-gate-in-stormveil-castle/
[er-roof]: https://gamerguides.com/elden-ring/guide/stormveil-castle/talismans
[ov-carne]: https://www.animenewsnetwork.com/review/overlord-iii/episode-3/.134655
[roi-fly]: https://ridersoficarus.fandom.com/wiki/Flying_Tutorial
