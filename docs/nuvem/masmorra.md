# Masmorra das armaduras vivas (chefe Aldric, boss_2): bastão

Ramo `masmorra/armaduras`. Rodada 1 da nuvem em 22/12 (UTC). O mapa e as referências do dono continuam descritos no fim.

## Estado

A masmorra está inteira, enfeitada, com as quatro classes, e entrou no catálogo no lugar do castelo. O que ninguém fez ainda: jogar nela de verdade e medir fps no PC.

| Pedido | Estado |
|---|---|
| Tábuas com veio esticado | Consertado e visto na foto. O veio era dobrado entre dois vértices; agora cada tábua usa a faixa uma vez |
| Fogo sem labareda | Consertado. O fogo do chão some a menos de 6 m da câmera e as tochas usavam o mesmo material; agora têm o próprio. Na nuvem as chamas longe já apareciam: conferir no PC |
| Cavaleiro e trono da porta | Trono é o ponto claro e frio no fim do tapete. A 50 m o cavaleiro continua pequeno (2,4 m de altura): o que se lê da porta é o trono aceso |
| Luzes | De 181 para 118. Fogo a menos de 13 m de outro maior aceso queima sem luz própria |
| Trechos B a G | Enfeitados em `tools_src/keep_plan/veste_bg.py`, fotografados por amostra (18 vistas) |
| Classes e baús | `features/mobs/armor_tactics.gd`; 60 armaduras, 20 baús |
| Catálogo e terreno | `ArmorKeepPlan`, `KeepDungeon`, `GENERATOR_VERSION` 11 |

Defeito achado no caminho: as poses "sentada", "agachada" e "em sentido" nunca tocaram, porque o Godot tira o `_Loop` do nome do clipe ao importar. O cavaleiro da foto também não estava sentado.

Peso da masmorra inteira: 7.615 peças, 1,13 milhão de triângulos, 516 desenhos, 118 luzes (somem a 60 m da câmera) e 60 armaduras de enfeite (somem a 70 m). Antes dos enfeites: 6.388 peças, 1,69 milhão de triângulos, 322 desenhos e 181 luzes (contagem de outra ferramenta, então os triângulos não se comparam ao certo).

## Desvios da planta, para o dono aprovar

1. **Escada de fora** (`Siege stair`): sobe do campo à torre oeste, onde a planta começa. O mapa não mostra como se entra.
2. **Girada 180 graus** no mundo: o terreno é alto ao sul e a planta, ao norte. O chão tem dois patamares, com 12,8 m entre eles.
3. **Elevador com cinco paradas**, a última no topo da torre. A planta tinha uma escada em anel, que não cabe no canto cortado.
4. **Parapeito do elevador** cresceu um quadrado até o poço: no mapa se salta para ele, aqui se anda.

5. **Um laguinho com riacho** que havia no terreno, a sudeste do ponto, sumiu: o gerador tira a água do chão limpo de um lugar. O mapa do jogador (`art/map/floor1.webp`) já foi redesenhado.

## Decisões de design e a referência de cada uma

Todas são do Claude. Todo número abaixo é "número do Claude, dono não escolheu".

| Decisão | Referência |
|---|---|
| Trono frio e claro no fim, laterais escuras, fogo só até o meio do salão | Elden Ring, salas de Godfrey e de Morgott |
| Praça das armas com fileiras de armaduras vazias em revista; duas classes acordam entre elas | Os Armos de Zelda; pátios de Lothric (Dark Souls 3) |
| Estrada longa como avenida de túmulos, com fogo a cada 30 m puxando o olho | Dark Souls 3, Cemitério das Cinzas |
| Fosso da sucata: armaduras caídas, e uma delas espera | Dark Souls 3, caídos entre objetos |
| Elevador central ligando os andares, com alavanca para chamar | Stormveil (Elden Ring) |
| Guerreiro: espada e broquel, vai para cima com o bando | Cavaleiros de Lothric |
| Assassino: adaga, agachado, dá a volta até as costas; cansa depois de 5 s e ataca de frente; recua depois do golpe | Ladrões de Dark Souls, Lâmina Negra de Elden Ring |
| Arqueiro: besta em vez de arco, porque já temos o clipe de mira com as duas mãos | Cavaleiros de Lothric com besta |
| Mago: orbe lento (13 m/s) que se vê chegar; cura 25% da vida da mais ferida, parado 1,6 s, a cada 9 s, e qualquer golpe corta | Diáconos de Dark Souls 3 |
| Noite nublada fixa lá dentro, a qualquer hora | Áreas de hora presa de Dark Souls 3 e Elden Ring |

## Perguntas ao dono

- **Dificuldade:** vida, dano, aviso e intervalo das classes são os da armadura viva; o tiro usa a energia da flecha do goblin (20). Novos: arqueiro e mago percebem o herói a 18 m (as outras, a 8 m) e a cura do mago. Fica assim?
- **Barris no meio da praça:** quebram as retas vazias, mas são o enfeite mais fraco. Troco por outra coisa?
- **Castelo antigo e masmorra de lava:** estão fora do catálogo, com código e testes. Posso apagar?

## Falta, em ordem

1. No PC: jogar do portão ao trono, medir fps (skill `fps-bench`) e conferir labaredas e penumbra. Aqui só há Vulkan por software.
2. Ver em movimento: o assassino dando a volta, a cura do mago, o chefe levantando do trono (hoje sai do sentado para o clipe de quem estava ajoelhado, com 0,15 s de mistura).
3. Trechos mais vazios nas fotos: canal, telhado grande e corredor do fundo.
4. O modelo da armadura viva e o do cavaleiro não foram tocados (outras frentes).

## Registro das rodadas

### Rodada 1 da nuvem, 22/12/2026, 00:09 a ~01:45 UTC
- Commits: `d2bc381c` (tábuas, fogo, trono, luzes), `8b3fd7fa` (trechos B a G, elevador), `3927e09a` (classes, catálogo, terreno) e o último desta rodada (pé da escada, mapa, bastão).
- Suíte GUT inteira, um processo por arquivo, 4 por vez: 296 arquivos, 2.199 testes, 2.197 passaram na primeira volta. As duas falhas:
  - `test_creature_map`: sem bando solto em volta da masmorra. Ajustado (a área é das armaduras) e agora 8 de 8.
  - `test_village_folk`: erro do motor com a máquina carregada; sozinho passa, 6 de 6. Não é desta frente.
- `test_fireball_over_old_ground` passou, mas deixou 8 erros de script na volta carregada e nenhum sozinho (`WildsScarFlora._track_group`, objeto já solto). Não é desta frente.
- Depois do último ajuste: `test_armor_keep` 9 de 9, `test_keep_plan` 4 de 4, `test_keep_dungeon` 6 de 6, `test_armor_tactics` 8 de 8, `test_living_armor` 15 de 15, `test_dungeon` 13 de 13, `test_wilds_places` 16 de 16, `test_creature_balance` 17 de 17.
- `gdlint` sem aviso nos arquivos tocados. Já existiam: `creature_body.gd` e `wilds_clearing.gd` (métodos públicos demais) e `wilds_impostors.gd` (variável sem uso).
- Parou em: nada pela metade. O próximo passo é o item 1 de "Falta".

### Rodada de 22/12, noite (Colab; parada no meio, o dono saiu às 20:50)
- **Pronto e testado** (`e02c063e`): os achados 2 a 10 da revisão cega e o elevador que desce em cima do herói (agora volta). `test_armor_keep` 13, `test_keep_dungeon` 9, `test_armor_tactics` 11, `test_keep_plan` 4, `test_living_armor` 15, todos passando. `GENERATOR_VERSION` 13: a masmorra andou meio metro ao norte.
- **Pela metade** (commit WIP): regra AAA (P63) nas peças. `surface_grain.gd` (normal, aspereza e cor por ruído nas lisas), aspereza no `ruin_stone`, `keep_probes.gd` (16 `ReflectionProbe`). **Sem teste concluído, sem foto e sem fps.** Se atrapalhar, basta reverter esse commit.
- **fps, T4 com 2 núcleos, não é o PC do dono, ANTES das correções** (mediana; o limite é o processador):

| Lugar | andando | parado | rodadas |
|---|---|---|---|
| Entrada | 26,5 | 55,5 | 2 |
| Praça das armas | 32,5 | 34 | 2 |
| Viaduto | 29 | 52,5 | 2 |
| Sala do trono | 27 | 23,5 | 2 |
| Luta do trono | 33 | | 2 |
| Glasshaven, rua (main: 61 / 71) | 45 | 48 | 3 |
| Glasshaven, largo (main: 77 / 76) | 55 | 53 | 3 |
| Glasshaven, canal (main: 60 / 64) | 45 | 54 | 3 |
| Vila / mata, régua (main: 31 / 27) | | 32 / 27 | 3 |

- A sala do trono é a mais lenta: uns 2.450 desenhos por quadro, contra 350 a 860 no resto. Falta saber de quem são (`place_bench.tscn -- --costs`).
- **Queda do motor:** uma rodada em quatro caiu com `double free or corruption` ao ir de Glasshaven para a entrada da masmorra. Causa não achada.
- `test_bandit` (sorteio de golpe) e `test_wilds_big_scar` (tempo) falharam na máquina carregada, também sozinhos; não comparados com a main.
- **Vídeo gravado antes do acabamento, só em folha de quadros, e não serve para o dono:** na tomada do cavaleiro ele já aparece de pé (não se vê levantar) e repete ir e voltar no tapete sem acertar o herói; na da maga a cura não aparece no quadro. Defeitos vistos: o nome do chefe aparece através das paredes, da Estrada longa; e pelas janelas do salão se vê mata verde e clara. As tomadas do assassino e do arqueiro não foram olhadas.
- **Falta, em ordem:** 1. `test_keep_finish` e `test_armor_keep` no estado WIP; 2. fotos do antes e depois do acabamento; 3. fps depois das correções e depois do acabamento, e `--costs`; 4. repetir `--routes=canal,entrada` para achar a queda; 5. olhar o vídeo (`keep_fight_reel.tscn`) quadro a quadro e regravar o cavaleiro com a fita azul nova; 6. listar o que ainda é chapado (o teste imprime `CHAPADO`): estátuas, objetos e chefe.

## Comandos

```
python tools_src/keep_plan/povoa.py && python tools_src/keep_plan/veste.py   # nesta ordem; recusa enfeite no caminho
python tools_src/build_dungeon_kit_keep.py      # com a roda bpy 5.2 num venv; ou blender -b -P
python tools_src/build_armor_arms.py            # besta e cajado
godot --headless --path . --import
godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/unit/test_armor_keep.gd -gexit
```

Testes desta frente: `test_armor_keep` (anda do portão ao trono e por todo cômodo, elevador), `test_keep_plan`, `test_keep_dungeon` (no mundo), `test_armor_tactics`, `test_living_armor`.

Foto na nuvem (cerca de 30 s para 2 a 6 vistas):

```
VK_ICD_FILENAMES=/usr/share/vulkan/icd.d/lvp_icd.json xvfb-run -a -s "-screen 0 1280x720x24" godot --audio-driver Dummy --path . \
  --resolution 1280x720 res://tests/shots/keep_shots.tscn -- --shot-out=<png> --regions=H "--views=porta:156,0,284.5,180,4;perto:151,1.44,327,212,10"
```

- Às vezes o Godot não fecha depois da última foto: espere as linhas `SHOT` e encerre pelo PID.
- `--world=-10,40` põe o terreno de verdade em volta daquele ponto (o capim no céu é defeito só dessa cena).
- Sem `--views`, com `--headless`, a cena só imprime o peso (`MEASURE`).
- As classes lado a lado: `tests/shots/armor_shots.tscn`, `--poses=Idle:0;Shoot:0.1;Attack:0.4;Mend:0.8;Guard_Walk:0.4`.

## Armadilhas

- `download.blender.org` é bloqueado na nuvem; `pip download bpy==5.2.0` funciona.
- Depois do `--import`, não reverta os `.import` de `art/` antes de testar: sem o caminho gravado, `load` devolve nulo. Os que faltavam (caminho e `uid`) foram commitados no fim da rodada 1.
- Os nomes de clipe não levam `_Loop` dentro do Godot.
- Coisa mais alta que 3,2 m debaixo de outro cômodo fura o piso de cima e barra o caminho lá; `veste_bg.py` recusa.
- A armadura anda por altura, não por física: o cercado dela (`KeepPlan.widest_floor`) é um retângulo só de piso.

## O mapa do dono, em palavras

Vista de cima em tons de cinza (pedra), marrom (madeira), azul (telhados em que se anda) e verde (canal de esgoto). Quanto mais fundo, mais escuro o cinza. A imagem usa 35 px por quadrado de 4 m. As medidas exatas de cada cômodo já estão em `planta.py`; este é o desenho geral:

- **A, noroeste.** Pátio comprido e escuro, cerca de 28 x 84 m, cortado por uma muralha clara mais alta com duas torres de cantos chanfrados; o jogador começa na torre oeste. Escada longa desce pelo lado oeste até o pátio. Ao sul, rampa em curva com um vão no meio e uma fogueira, que leva a uma casa de madeira de três andares.
- **B, norte.** Casa de madeira a oeste abre numa praça grande, uns 76 x 36 m, cheia de inimigos, com muretas soltas. Galpão de madeira a leste com dois buracos no chão que caem no porão.
- **C, centro.** Passarela ao sul da praça, casa, telhados azuis, duas vielas curvas a oeste, rua na beira do penhasco e uma escadaria larga para o sul. A leste dela, pátio interno com fogueira cercado de telhados azuis. A escada continua como viaduto por cima do canal.
- **D, leste.** Porão e cisterna, ladeira com cabanas, casa com telhado azul, escada longa e uma estrada reta de cerca de 96 m para o sul, com pátio de covas a leste e um poço redondo a oeste. Ponte quebrada com fogueira a oeste da estrada.
- **E, centro-sul.** Canal verde reto de 60 m, celas ao lado, volta em U com caídos, depósito quadrado, corredor de grades, fosso com ratos.
- **F, centro-oeste.** Elevador central: para baixo, salão com um cavaleiro forte e a saída; para cima, uma torre octogonal com escada em anel.
- **G, sudoeste.** Do meio do elevador salta-se para um parapeito; pátio amplo com um buraco retangular e um gigante, casas de madeira compridas, telhado azul grande, torrezinha octogonal de onde se cai até a torre do saque.
- **H, sul.** Escadaria com cães, encontro dos caminhos, corredor curto e a arena: 32 x 56 m, com um poço de cantos arredondados no centro. O chefe fica ao fundo, no sul.

Diferenças nossas: casas, passarela e ruínas dentro do pátio (pedido do coordenador, para não ficar vazio); arena plana, com o poço só desenhado no piso; estrado do trono no fundo sul. As demais estão em "Desvios da planta".

## Referências, em palavras

- **Dark Souls 3, Undead Settlement (pátio).** Céu cinza-chumbo sem sol, madeira cinza desbotada, árvores secas, carroças e jaulas; fogueiras grandes guiam o olho.
- **Dark Souls 3, portão do Lothric Castle à noite (entrada).** Portão escuro entre duas tochas, com o fogo quente como único ponto claro.
- **Dark Souls 3, inimigos caídos entre os objetos, e os Armos de Zelda (armaduras).** Parecem enfeite até o jogador chegar perto: sentadas, ajoelhadas, caídas.
- **Elden Ring, sala do trono de Stormveil (H).** Colunas com tochas, estátuas gigantes dos dois lados, candelabros.
- **Elden Ring, salas de Godfrey e de Morgott (H).** Pedidas pelo coordenador: figura clara no fundo do eixo, laterais escuras.

Cores em uso (valores escolhidos pelo Claude, lineares do Godot): pedra 0,24/0,27/0,32; parede de pedra miúda 0,42/0,42/0,44; rocha 0,27/0,27/0,29; mato 0,20/0,20/0,12; pano 0,20/0,035/0,035; ouro 0,42/0,31/0,15; luz fria do trono 0,70/0,78/0,92. Alcance do fogo: tocha 11 m, braseiro 18 m, fogueira 16 m. Névoa da foto de 24 a 260 m.
