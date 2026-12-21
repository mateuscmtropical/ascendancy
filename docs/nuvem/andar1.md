# Andar 1: passagem para a sessão na nuvem

Ramo `andar1/completo`. Escrito em 21/12, 20:40. Quem lê isto só tem o GitHub: sem o PC do dono, sem Colab, sem
as imagens de referência. O desenho completo está em `docs/review/andar1_completo.md` (leia inteiro antes de
começar); aqui está a ordem, o estado e o que não cabe lá.

## 1. O que o dono pediu, nas palavras dele

- "Eu quero que mande um agente fazer o resto do andar. Tipo, ser criativo dentro da premissa e sabendo que esse é o
  andar 1, quero que ele bole tudo que está faltando, mobs, estradas, cidades, tipo um Riders of Icarus 2, Sword
  Art Online (anime), Overlord (anime) como inspirações, Dragon's Dogma 2. Quero que ele me surpreenda e seja
  criativo." "O objetivo dele é finalizar o andar, não jogando e sim criando o que falta."
- "Não precisa depender de mim, vai fazendo. Só tem que ser bonito o mapa, e tem que ser legal. Não deve ser aqueles
  3D vagabundos que tu já fez na versão das cidades."
- "Lembra que se for decidir, usar outros jogos como referência."
- As cidades geradas de hoje ele já chamou de "ridículas", por serem genéricas e vazias.

Regras que valem sempre:

- `world/floors/floor1_layout.json` é a planta dele: posição de cidade, vila, posto, bandido e chefe não muda.
- A régua de beleza é a vila inicial. A maquete vale como posição e escala, nunca como qualidade. Casa das cidades
  atuais não se reaproveita sem refazer.
- Inspiração é clima e ideia de sistema: nada de nome, personagem, mapa ou arte de outro jogo. Nome de cidade real,
  foto de referência e material de terceiro nunca entram no repositório nem em commit.
- Modelo só por código/Blender ou pacote CC0 que já está no projeto. Baixar modelo, gastar dinheiro e publicar
  precisam do sim do dono.
- Número escolhido por nós é marcado "número do Claude". Texto dentro do jogo em inglês.
- fps não pode piorar: peça repetida em lote, distância de visão, malha simples de longe. Medir antes e depois.
- Commit e push só neste ramo, nunca na main, nunca force. Quem junta na main é o coordenador.
- Não mexer no que é de outra frente: masmorra das armaduras (`masmorra/armaduras`), cavaleiro
  (`arte/cavaleiro-azul`, `chefe/cavaleiro-fases`), golpes, duas armas, inventário.

## 2. As duas imagens de exemplo dele, em palavras

São exemplo de nível, não planta para copiar.

1. **Cidade e aqueduto.** Vista alta, em voo, das costas de uma criatura alada. Cidade murada que sobe uma encosta,
   telhado vermelho aparecendo por cima do muro, castelo no topo. Aqueduto de dois andares de arcos cruza a água
   até a cidade; em primeiro plano, outro trecho dele quebrado. Torre de pedra sozinha num penhasco. Rio verde
   entre falésias até o mar. Campo de trigo dourado. Montanha azulada ao fundo.
2. **Vila sob a muralha.** Caminho de terra que sobe até uma vila de casas de pedra embaixo e enxaimel em cima, em
   níveis na rocha. Atrás dela, uma muralha antiga gigantesca talhada na montanha, com estandartes compridos; as
   casas ficam minúsculas ao pé. Torre redonda e arcos em ruína na subida. Fumaça de chaminé e neblina.

O que as duas têm em comum e nós devemos ter: vários marcos altos com silhueta própria por vista; coisa enorme ao
lado de casa pequena; cidade que segue o relevo em níveis; ruína antiga ligando lugares; água, falésia, plantação e
estrada no mesmo quadro.

## 3. Estado em 21/12

**Feito neste ramo:**

- Oito estradas e a Old Barrow, a colina que anda pelo laço do sul com uma feira nas costas (`features/barrow/`,
  `world/wilds_trails.gd`, `art/old_barrow/`, `tools_src/build_old_barrow.py`, `barrow_kit.py`). O coordenador viu a
  foto no mundo e aprovou o nível. Dois retoques pedidos depois:
  - copa que parecia pilar: trocada pela árvore de campo de copa aberta (`barrow_fair.gd`). **Ainda não vi a foto.**
  - balão de "!" sem dono: era de um slime que o `SightClearer` deixa quase transparente entre o herói e a câmera
    dele. Não é defeito do jogo; só o roteiro de foto desliga esse efeito.
- Plano do andar, com mapa: `docs/review/andar1_completo.md` e `andar1_completo_mapa.jpg`.
- main de 21/12 já juntada (níveis P54). Conflito só na auditoria, resolvido com os dois lados.

**Falta fechar no turno 1:**

1. **Suíte: 1.059 testes passam, 5 falham.** Todas vêm das estradas novas mexendo no relevo:
   - `test_wilds_places.gd`: anel da West village com 0,5027 de inclinação extra (limite 0,5); três alturas de
     referência (-2,69 contra -3,86; -5,71 contra -5,66; 3,91 contra 2,11); 1.723 contra 2.436 em "(4, 3)".
   - `test_wilds_roads.gd`, `test_road_map_agrees_with_the_road_everywhere_along_it`: 1,0 contra menos de 0,05.
     Provável: `road_share_at` agora inclui as estradas do andar, e `WildsRoadMap` só a da vila.
   - `test_wilds_world.gd`, `test_river_water_stays_below_both_banks`: 17 margens abaixo da água. **Este é defeito
     de verdade a conferir**: estrada que cruza rio rebaixou a margem.
   Primeiro decidir, um por um, se é defeito (corrigir em `wilds_trails.gd`) ou valor antigo (atualizar com motivo).
2. Rodar `test_old_barrow.gd` de novo: a árvore e o intervalo dos goblins mudaram depois da última passada (13/13).
3. fps com e sem a Old Barrow, contra a main (`tests/shots/barrow_day.gd --measure`). Precisa de placa de vídeo.
4. Fotos finais e vídeo dela. Idem.
5. Passeio sem tela com o herói de verdade (`--ride=ramp,board,raid`, 21/12, 20:35): a rampa da cauda e o ataque
   funcionam (3 goblins, o herói acaba com 200 de vida, mas o roteiro só derruba 1 em 45 s e cai dela). **O embarque
   pelo cesto falhou nesta passada**: o herói do roteiro ficou preso num banco da vila inicial (`ParkBench`) em vez de
   estar na parada. Numa passada anterior ele embarcou pelo cesto. Falta achar se é só o roteiro (`barrow_day.gd`,
   posição de saída) ou o ponto de parada.

**Nada da rua da cidade foi modelado ainda.** Só o desenho abaixo.

## 4. O próximo passo: a rua de verdade de Glasshaven

Ordem do coordenador: "vá direto para a rua de verdade da cidade (4 a 5 casas, pracinha, muro e arco do aqueduto),
com as referências de jogo ao lado. PARE quando tiver as fotos dela na altura do olho, de longe e à noite." Só depois
do sim dele se espalha para o resto da cidade.

### Qualidade mínima de cada construção

- silhueta própria, reconhecível de longe; nenhuma repetida lado a lado; 8 casas diferentes por lugar no fim;
- beiral e telha com espessura; madeira e pedra com quina chanfrada;
- base encardida e com musgo;
- janela com profundidade e luz; porta que se usa;
- pelo menos dois sinais de uso (varal, lenha, vasos, placa);
- rua que sobe e faz curva, terreno moldado embaixo; nenhuma casa flutua nem corta o morro.

### Diversão mínima

- caminho principal que revela a vista aos poucos;
- rota alternativa pelos telhados ou pelo aqueduto;
- um segredo com prêmio;
- algo vivo acontecendo (gente, feira, bicho, clima).

### Referência de jogo por decisão

A tabela completa está em `docs/review/andar1_completo.md`, §9.1. Resumo: subida em níveis com marco no topo
(Skyrim, Whiterun); apertar antes de abrir a vista (Elden Ring, Stormveil para Liurnia); cor quente contra pedra fria
(Genshin Impact, Mondstadt: dois andares, parede clara, telha vermelha, rua de pedra em degraus); riqueza lida no
material e sobrado de balanço (The Witcher 3, Novigrad); telhado como rota (Elden Ring, Stormveil); quarto isolado
com história (Zelda Breath of the Wild); pombas que levantam (Assassin's Creed II); lanterna que acende em
sequência e sarjeta que corre depois da chuva.

Fotos oficiais que eu usava ao lado (ficaram fora do repositório; achar de novo na página da loja Steam de cada
jogo): The Witcher 3, rua com sobrado de enxaimel de balanço à direita, massa de madeira à esquerda, torres e um arco
fechando a vista; The Witcher 3, entrada por ponte com casas em níveis e torre; Dragon's Dogma 2, cidade com
aqueduto na paisagem.

### Traçado decidido (números do Claude)

Origem no meio do portão sul, mundo (3650, -3304). x para leste, y para o norte (y = -(z do mundo) - 3304), altura a
partir do chão do portão. Chão ali: **13,12 m, plano de x -100 a +100 m** (medido); os patamares altos da cidade
(27,9 a oeste e 29,1 a leste) começam em rampa além disso. A Watch Road chega de fora por (3650, -3296).

| Ponto da rua | x | y | altura |
|---|---|---|---|
| fora do portão | 0 | -8 | 0 |
| pátio de entrada | 0 | 5 | 0 |
| | 1,5 | 13 | 0,8 |
| primeira curva, à direita | 8 | 21 | 2,2 |
| | 17 | 26 | 3,8 |
| sob o arco de dois andares | 27 | 31 | 5,6 |
| segunda curva, mirante a leste | 35 | 38 | 7,4 |
| | 35 | 48 | 9,2 |
| | 27 | 54 | 10,8 |
| sob o segundo arco | 17 | 57 | 12,2 |
| casa-arco, degraus | 8 | 61 | 13,4 |
| entrada do largo | 1 | 67 | 14 |
| centro do largo, raio 11 | -5 | 75 | 14 |

São uns 113 m. O lance de cima passa por trás e por cima do de baixo: do portão se vê a cidade empilhada. Pista de
5,5 m com pedra maior no meio e sarjeta.

- **Aqueduto:** reta de (8, 82), na caixa d'água do largo, a (46, -13), passando por cima do muro e terminando
  quebrado do lado de fora. Canal a 19,5 m, seco, 2,2 m de largura por dentro. Dois andares de arcos onde o chão
  fica mais de 12 m abaixo. Cruza a rua duas vezes; a de baixo, em ângulo reto, emoldura a rua.
- **Padaria**, em (-3, 29), chão a uns 2 m, frente para o portão: fecha a vista de quem entra. Empena para a rua,
  chaminé larga que afina, toldo, balcão, placa.
- **Sobrado de balanço**, em (14, 16,5), à direita da subida: térreo de pedra, dois andares de enxaimel que avançam.
- **Casa-torre**, em (17, 35), chão a uns 5 m, 6 x 6 m: escada de madeira por fora, em volta das quatro faces
  (3,5 m por face), até uma prancha para o canal. É a rota de cima, e se lê da rua.
- **Casa-arco**, sobre a rua em (8, 61): arco de 4 m, 3,6 m de altura, dois andares em cima; esconde o largo.
- **Oficina de vidro**, baixa, encostada por dentro do muro, x de 8 a 18: telheiro com forno aceso, frascos e boias de
  vidro colorido. É a primeira coisa que diz o nome da cidade.
- **Largo:** chafariz com um globo de vidro preso por elos de corrente, uma árvore, duas bancas, bancos.
- **Segredo:** na caixa d'água, só pelo canal, o quarto do guarda-comporta: cama feita, baú, a alavanca da missão
  "Water for Eastwater". A saída é um vão sobre uma carroça de feno no largo: só dá para descer, sem script.
- **Escada da padaria** (terceiro caminho, se couber): de (-12, 35) a (-12, 62), direto ao largo.
- **Vivo:** vidreiro soprando de dia; menina com pipa na ponta quebrada do aqueduto; pombas no largo; lanternas que
  acendem de baixo para cima no pôr do sol; água na sarjeta depois da chuva; fumaça na padaria.

### Como construir

- **Cena inteira feita à mão**, posta por `OpenWorld` como a masmorra (`Dungeon.make`) e a Old Barrow; não pelo
  gerador de quarteirão. Uma peça por prédio, mais chão, muro, aqueduto e miudeza.
- **Kit de modelagem:** herdar de `Model` em `tools_src/outlaw_camp_kit.py` (cor por vértice, sombra de contato por
  raios, materiais prontos `camp_wood`, `camp_daub`, `camp_rock`), como `barrow_kit.py` faz. Janela que acende à
  noite: material com nome `M_TownGlass` (`features/sky/window_glass.gd`).
- **Geometria de verdade** onde o dono reclamou: telha por telha (escama ou canudo, uns 12 triângulos cada), fiada
  de telha no beiral, pedra por pedra no térreo, no muro e na rua (laje com quina, uns 10 triângulos). Parede em
  grade de 0,5 m com vão recortado, para a janela ter fundo e a mancha ter vértice.
- **Dois níveis:** o mesmo construtor com `detalhe=False` faz a versão de longe (telhado em plano, parede lisa, sem
  miudeza), trocada por distância de visão. Pedra e telha soltas não se simplificam bem no LOD automático.
- **Térreo oco** com um cômodo mobiliado, para a porta abrir para algum lugar.
- **Chão:** cada prédio e terraço é um bloco maciço que entra 3 a 6 m na terra. O Blender grava a grade de alturas
  (2 m por casa) num arquivo, com o terreno sempre 0,3 m abaixo do que é construído e folga de 2,9 m em volta; um
  `WildsPlaceLayout` novo lê essa grade em `relief()`. O terreno tem malha de 2 m: sem a folga, a ladeira fura o
  muro de arrimo.
- **Cidade grande passa a ter `place.layout`:** criar depois de `_measure` em `WildsPads.settle`, senão ela perde os
  patamares. `earth_share`, `is_house_ground` e `lawn` precisam devolver o comportamento antigo fora do trecho.
- **Tirar** os quarteirões gerados e o trecho de muro e portão antigos em volta (`WildsPlaceTown.fill_city`).
- Mudou a geração: `WildsSeed.GENERATOR_VERSION` já é 12 neste ramo, ainda não lançado; manter.
- Teste GUT: a rua sobe sem degrau que trave o herói; nenhum prédio fica acima do terreno; a rota de cima liga da
  escada ao largo; o baú existe e dá prêmio uma vez.

## 5. Depois da rua, em ordem

A tabela com o critério de pronto de cada item é a §12 do plano.

1. Glasshaven inteira, com estufa no topo.
2. The Long Arches e o rio da garganta.
3. Anchor Wall e Anchorfoot (§9.2), a imagem 2 do dono.
4. Vida na estrada: carroça, pedágio, viajantes.
5. Bichos novos, um por vez: Thresher, Linkmite, Shelltick, Goblin Carter, Lantern Heron.
6. Tower Roc e as elo-torres.
7. Lugares de chefe que faltam.
8. Spirewick, postos, lago.
9. Missões, segredos e o mapa do jogador (`art/map/floor1.webp` ainda não mostra as estradas novas).

No fim o ramo recebe as outras frentes; o coordenador diz quando cada uma está pronta.

## 6. Comandos

Godot 4.7.2 estável, Linux, e Blender 5.2.3; rodar da raiz do repositório.

```bash
# importar (sempre antes de qualquer teste; sem isso o modelo novo sai branco)
godot --headless --audio-driver Dummy --path . --import
# um teste
godot --headless --audio-driver Dummy --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/unit/test_old_barrow.gd -gexit
# formato e lint (gdtoolkit 4), linha até 100
gdformat --check <arquivos> ; gdlint <arquivos>
# modelo
blender -b --factory-startup -P tools_src/build_old_barrow.py -- --preview <pasta>
# passeio da Old Barrow com o herói de verdade, sem tela
godot --headless --audio-driver Dummy --path . --fixed-fps 60 res://tests/shots/barrow_day.tscn -- --ride=ramp,board,raid
# fotos de pontos do andar (precisa de Vulkan; o de software serve, uns 5 min por mundo)
xvfb-run godot --path . res://tests/shots/floor_tour.tscn -- --shot-out=/tmp/tour.png --stops=nome:x,z,altura,alvo_x,alvo_z,alvo_altura --time=0.25 --wait=60
```

Dia: 0 nascer do sol, 0,25 meio-dia, 0,5 pôr do sol, 0,75 meia-noite.

## 7. Armadilhas já pagas

- O `.import` é que liga o material do jogo ao glTF. Modelo novo precisa dele no commit; `.import` alterado sem
  querer, não.
- Script novo ganha `.uid` no import: commitar junto.
- O projeto usa GUT. Laço aninhado e arquivo acima de 500 linhas não passam na revisão.
- Mudar o relógio não move a Old Barrow na hora: chamar `settle()` depois, senão câmera e herói ficam relativos à
  posição antiga dela.
- Foto: esconder os `CanvasLayer` e desligar o `SightClearer`, senão bicho some e sobra o balão.
- Vulkan de software não mede fps.
- `shell.bin` da Old Barrow tem 5,3 MB: não regerar sem motivo, incha o repositório.
- A guardiã e o mascate ainda não têm voz própria.
