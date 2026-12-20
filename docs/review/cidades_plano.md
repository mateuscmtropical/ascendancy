# Cidades, vilas e postos do andar 1: plano novo

Pedido do dono (20/12): as cidades feitas em 09/12 "estão ridículas". Este plano vale para a cidade
grande, a média e as duas vilas (postos, acampamentos e forte saíram: outro ramo os refaz). A vila inicial (cena fixa) não muda: é a régua.
**Todo número de design abaixo é do Claude; o dono não escolheu nenhum.**

## O que as referências ensinam

| Referência | Medida | Fonte | O que copiamos |
|---|---|---|---|
| Hateno (Zelda BOTW) | 24 prédios; 200 m de portão a portão; vizinho mais perto a 20,7 m (mediana); 22 a 24 peças de cenário por prédio (199 cercas, 167 lampiões) | posições dos objetos do jogo, radar.zeldamods.org, medidas por nós | uma rua principal que se atravessa em menos de um minuto, quintal cercado em toda casa, moinho no alto como marco |
| Kakariko (Zelda BOTW) | 11 prédios em 124 x 99 m; 5 pórticos nas entradas; cerca de 101 lanternas | idem | pórtico na entrada; posto e vila pequena cheios com poucos prédios |
| Novigrad e vilas (The Witcher 3) | sem medida de rua publicada; 5 distritos, riqueza visível no material; toda vila tem um motivo econômico | entrevista dos autores, wccftech.com/the-witcher-3-dev-answers-questions-level-design | bairro rico e bairro pobre por material; lavoura e moinho explicam a vila |
| Whiterun (Skyrim) | sem medida achada; 3 distritos em degraus, um portão, o palácio no topo | UESP, pela busca (página fechada para leitura automática) | a cidade sobe em degraus e o marco fica no mais alto, visto do portão |
| Mondstadt (Genshin) | sem medida achada; catedral no alto como marco único | busca | um marco só por cidade |
| Vila murada medieval | lote de 6 a 14 m de frente, 8 m o comum | artigo de Cambridge sobre lotes medievais | casas coladas, frente de 6 a 12 m |
| Manuais de desenho urbano | rua: altura da casa para largura de 1:1 a 1:3; praça até 1:5 | Urban Design Compendium; Essex Design Guide | largura de rua tirada da altura das casas |
| Vila inicial do jogo | 204 x 184 m; quarteirões de 60 x 96 m; calçada de 3 m; avenida de 18 m | tools_src/build_hub_scene.py | meio-fio, calçada, fileiras sem vão, postes, largo com chafariz |

Leyndell, Oxenfurt e as vilas de Dragon Quest XI ficaram de fora: não achamos medida publicada.

## Plano por tipo de lugar

| | Cidade grande | Cidade média | Vila | Posto |
|---|---|---|---|---|
| Miolo (lado) | 700 para 300 m | 450 para 210 m | 160 para 130 m | 120 para 64 m |
| Casas | cerca de 200, em fileira | cerca de 100, em fileira | 25 a 35 | quartel, estábulo, ferreiro, 2 a 3 tendas |
| Traçado | 4 portões, cruz torta de avenidas, anel interno, quarteirões de 40 x 60 m | 2 portões, rua principal curva, um mercado | rua principal curva, duas ruelas em volta | pátio único em volta do mastro |
| Rua principal | 12 m, calçada de 3 m | 9 m, calçada de 2,5 m | 6 m, 9 m de fachada a fachada | pátio de 24 m |
| Rua menor | 6 m | 5 m | 3 m, de terra | nenhuma |
| Chão | pedra escura e calçada clara | a mesma pedra, ruelas de terra | laje assentada na terra, ruelas com sulco | terra batida com caminho de laje |
| Marco | ver "Cada lugar tem um modelo real" | idem | idem | torre de vigia |
| Do portão se vê | avenida subindo até o marco | avenida reta com o cone no fim | a rua dobrando, e a cúpula ou a torre por cima das casas | o pátio inteiro e o mastro |
| Vazios | horta murada, pátio com poço, pomar, mercado | idem, menos mercado | quintal cercado, horta, varal, lenha, pomar, lavoura fora | feno, barris, alvo de treino, cavalos |

1. O chão limpo em volta continua o que o dono desenhou (tamanhos do JSON); só o miolo encolhe. O que
   sobra vira lavoura, arvoredo e estrada de chegada.
2. A rua não é malha: é pintada pelo shader do chão, pela mesma grade que já pinta as estradas do
   campo. Não custa um desenho a mais e casa com cratera, relva e horizonte.
3. A planta (ruas, lotes, quintais) é calculada uma vez por lugar e guardada; cada pedaço do mundo só
   copia o que cai nele. Casa só entra se não pisa em rua, muro, casa nem quintal.
4. Casa sempre de frente para a rua. Empena cega só aparece entre vizinhas.
5. Vila é um patamar só. Cidade em degraus fica com escada e muro de arrimo, sem rampa de 48 m vazia.
6. Massa de longe: parede, telhado e janela do próprio modelo numa malha só, com a cor no vértice e um
   material para todas as casas. Troca a 70 m (era 150 m). Vale para todos os lugares.
7. Tudo em MultiMesh por pedaço, com alcance próprio; sombra só nos anéis perto.
8. Gente andando na rua fica para depois: precisa de rotina de aldeão, que não existe no mundo aberto.

## Cada lugar tem um modelo real

Direção nova do dono (20/12): cidade parte de cidade real ou de anime, e tem de ser bonita. Cada lugar
copia uma cidade que existe, por foto; o nome dela e as fotos ficam fora do repositório. Cada um tem o
próprio conjunto de casas e de marcos (world/wilds_village_theme.gd): trocar a cor não faz outra cidade.

| | Vila das cúpulas (oeste) | Vila do rio (leste) | Cidade da estufa (grande) | Cidade do cone (média) |
|---|---|---|---|---|
| Traçado | rua principal entre dois portais, largo com a igreja no fundo | rua na margem do rio, largo do coreto, igreja no alto de uma escadaria | centro histórico de pedra em ladeira, avenidas, parques com lago | cidade-jardim planejada: avenidas largas de canteiro no meio, praça redonda, esplanada do marco |
| Cores | tábua verde-água, rosa, amarelo, azul, branca com vermelho | reboco rosa, amarelo, azul e branco, moldura branca | branco com verde, ocre, pedra cinza; ferro branco na estufa | concreto claro, branco, areia; a cor vem das árvores em flor |
| Telhado | duas águas a 42 graus de telha de barro; tabuinha na igreja, zinco na cúpula | telha de barro baixa, beiral curto, parede-meia | telha de barro e mansarda de ardósia | baixo e escondido por platibanda; telha nas casas de jardim |
| Janela | branca de vidro miúdo, folha de tábua pintada, floreira | porta e janela altas em arco abatido, moldura branca | em arco, folha verde | larga, com varanda e toldo |
| Material | tábua e mata-junta, tora escura, pedra no pé | reboco, pedra redonda no calçamento, ferro na ponte | pedra, reboco, vidro e ferro | reboco liso, concreto, vitral |
| Planta | pinheiro de copa alta, flor vermelha em canteiro, trigo e feijão | palmeira-imperial, mata e serra atrás | pinheiro de copa alta, canteiro desenhado, gramado | copa fechada sobre a avenida, ipê, palmeira |
| Marcos | igreja de madeira de cúpula em pera; torre do sino à parte; portal com cúpula; ovo pintado | ponte de ferro; igreja amarela na escadaria; coreto de oito lados; casario colorido na margem | estufa de vidro de três cúpulas; largo de pedra com a casa branca de arcos verdes; fonte da cabeça de cavalo; paço com relógio; calçada preta e branca | catedral em cone com capelas em ponta no pé; esplanada; avenida de copa fechada; praça redonda |

O que a busca não confirmou saiu: a vila oeste não tem moinho. Avenida em leque e a espécie do canteiro
da cidade do cone não foram confirmadas e ficam marcadas até alguém achar a fonte.

Tamanho de casa, de marco e de largo: números do Claude, o dono não escolheu.

## Acabamento que vale para todos os lugares

- Rua calçada com calçada de laje e meio-fio de 12 cm (world/wilds_place_sidewalk.gd), aberta na boca
  de cada ruela; tem colisão e o jogador sobe o degrau. Referência: Novigrad (The Witcher 3).
- Feno, mercadoria das bancas, poço, varal, canteiro, tina de flor, cerca e as árvores da vila são
  esculpidos por código (tools_src/build_village_goods.py), com a cor no vértice: o pedaço junta todos
  num desenho só.
- Árvore da vila: inteira até 30 m do pedaço; depois, e na sombra, uma forma simples da mesma copa
  (220 triângulos a de copa redonda, 150 a de fruta, 356 o pinheiro), como a troca de LOD de Breath of the Wild.
- A travada do primeiro pedaço era leitura de modelo e de textura na thread principal; agora tudo o
  que o pedaço vai mostrar é lido na thread que monta o pedaço.

## Ordem

1. Vila das cúpulas completa, mais a massa de longe para todos (feito neste ramo).
2. Vila do rio: rio, ponte, escadaria e o casario dela.
3. Cidade do cone, depois cidade da estufa, com o mesmo traçador de ruas e lotes.
4. Refazer a imagem do mapa do jogador e o guia.
