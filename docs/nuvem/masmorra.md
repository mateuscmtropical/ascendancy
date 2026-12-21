# Masmorra das armaduras vivas (chefe Aldric, boss_2): passagem para a nuvem

Ramo `masmorra/armaduras`. Escrito em 21/12, 20:40. A nuvem não vê as imagens; por isso o mapa e as referências estão descritos aqui.

## Pedido do dono

- Masmorra grande cujos inimigos são armaduras vazias que ganharam vida, com baús; Aldric é o chefe final, no trono de frente para a porta.
- A planta é o mapa que ele mandou, seguido cômodo a cômodo. Desvio só avisado antes. Nomes do jogo de origem ficam fora do código.
- Decidir com referência de outros jogos e citá-las a ele. O mapa tem de ser bonito.
- Classes: guerreiro (espadas, vai para o combate), assassino (furtivo, adagas), arqueiro (de longe), mago (magia de longe e cura as armaduras).
- Não é desta frente: `boss_prizes.gd`, `boss_catalog.gd`, `knight_model.gd`, o set do cavaleiro e a recompensa. Não refazer agora o modelo da armadura viva.

## Pronto

- Planta em dados: `world/dungeons/armor_keep.json` (133 cômodos com escadas, 60 armaduras, 20 baús), lida por `world/dungeons/keep_plan.gd`; paredes, pisos e telhados em `keep_rooms.gd`; montagem em `features/floor/dungeon_keep.gd`.
- Geradores do JSON em `tools_src/keep_plan/`: `planta.py` (cômodos), `povoa.py` (inimigos, baús), `veste.py` (casas e enfeites do pátio, estátuas). Nunca editar o JSON à mão.
- Peças: `tools_src/build_dungeon_kit_keep.py` gera `art/dungeons/keep_kit.glb` (já gerado com trono de espadas, estandarte, corvo, tapete inteiro e parede de sobrado).
- Enfeitados só dois trechos, que são a régua: a entrada com o pátio (A) e a sala do trono (H). O trecho B está montado, sem enfeite. O gerador monta C a G, mas ninguém andou neles nem os fotografou.
- Aprovado pelo coordenador nas fotos: entrada com estandartes e carroça, cor da pedra, capim, pátio do poço com a armadura no banco, corredor de armaduras, trono de espadas. Cone de luz reprovado e apagado: não refazer.
- Último teste, em 21/12: `test_armor_keep` 10 de 10, `test_living_armor` 14 de 14. Depois dele só mudou a junção de dois `if` iguais em `KeepRooms._style_of` (aviso do gdlint), ainda sem rodar teste.

## Falta, em ordem

1. Rodar os testes e o gdlint no último commit.
2. Tábuas largas ainda com o veio esticado e borrado, visto na última foto (parede da casa do pátio, perto da janela); as estreitas ficaram boas. Mapeamento em `tools_src/dungeon_masonry.py` (`_dress`, tupla de 4 valores em `UV_SIZES`). Suspeita não verificada: a tábua mais larga que a faixa de 0,27 m, ou o lado mais longo da face não ser o vertical.
3. Braseiros e tochas sem labareda visível nas fotos, só a brasa. O MultiMesh existe (117 chamas no trecho A, visível, com ruído carregado). Causa não achada; ver `DungeonFlames` e `art/shaders/flame.gdshader`, que usa `INSTANCE_CUSTOM`.
4. Aldric pequeno no trono: o trono cresceu 40% (`THRONE_SCALE`), o cavaleiro da foto continua em 1,35 (`KNIGHT_SIZE` em `tests/shots/keep_shots.gd`). Na última foto, da porta se leem o trono, as espadas e o encosto vermelho, mas o cavaleiro é só um ponto escuro, a 50 m; o tapete inteiro ficou bom. Falta o coordenador avaliar. O pedido é que trono e cavaleiro sejam a primeira coisa que o olho pega da porta, com luz fria fraca sobre eles.
5. Medir de novo peças, triângulos e luzes. Antes dos enfeites, a masmorra toda tinha 6.388 peças, 1,69 milhão de triângulos, 322 desenhos e 181 luzes; esse número de luzes preocupa para o fps.
6. O coordenador aprova a régua; aí aplicar o mesmo cuidado a B, C, D, E, F e G.
7. Comportamento das quatro classes de armadura.
8. Ligar ao catálogo e ao terreno (`GENERATOR_VERSION` só nessa hora). No jogo a luz segue o dia: a masmorra precisa de noite e névoa próprias. O cavaleiro sentado só existe na cena de foto.
9. Relevo em (-4000, 4200): terreno de 4,5 a 32,2 m, baixo ao norte e alto ao sul, o contrário da planta. Com o morro de 12,8 m seriam cerca de 620 mil m³ de aterro e 636 mil de corte. Sugestão ainda sem cálculo: girar a masmorra 180 graus ou mudar o lugar.
10. Sugestão, sem autorização ainda: remover a masmorra antiga de lava (`dungeon_rooms.gd`, `armor_vault_plan.gd`, `armor_vault_dwellers.gd`, `dungeon_extras.gd`, `dungeon_lava.*`, `test_armor_vault.gd`).

## Comandos

```
python tools_src/keep_plan/povoa.py && python tools_src/keep_plan/veste.py
blender --background --python tools_src/build_dungeon_kit_keep.py -- art/dungeons/keep_kit.glb
godot --headless --path . --import
godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/unit/test_armor_keep.gd,res://tests/unit/test_living_armor.gd -gexit
gdformat <arquivos> && gdlint <arquivos>
godot --path . res://tests/shots/keep_shots.tscn -- --shot-out=<png> --regions=AH "--views=porta:155,0,284.5,182,4;trono:156,0,313,180,8;perto:151,1.44,329,212,8;madeira:19,12.8,48.5,140,3"
```

Os comandos de Blender, Godot e foto acima são a forma direta; aqui eles rodaram sempre por scripts do Colab que não estão no repositório. A foto precisa de placa de vídeo ou de renderização por software. Outras vistas já usadas: `entrada:1.5,22.4,27,-105,-3`, `adarve:-2,16,57.5,178,-3`, `patio:16.5,12.8,37,165,2`, `norte:22,12.8,17,150,4`, `saida:14,12.8,83,15,3`.

## Armadilhas

- Sempre `povoa.py` e depois `veste.py`: o primeiro apaga o que o segundo pôs.
- Código e JSON andam juntos no mesmo commit. As fotos k2 saíram vazias porque o código novo leu um JSON velho; a cena de foto agora imprime `SHOT FALHOU`.
- Enfeite com corpo fecha passagem: o teste anda com o corpo real do herói. Deixar 1 m livre, sobretudo na faixa norte do pátio (z de 0 a 36).
- O mesmo teste reprova trecho reto vazio de mais de 18 m no pátio.
- Quadrado = 4 m (x leste, z sul), andar = 3,2 m. Pátio no nível 4 (y 12,8), muralha no 7 (22,4), adarve no 5 (16), arena no 0. Peça de borda: +Z do Godot aponta para fora.
- GDScript: método nativo de Dictionary ou String não serve de Callable; lambda de várias linhas dentro de outra chamada não compila.
- Teste de caminhada: esperar 2 quadros de física antes de mover o herói.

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

Diferenças nossas: casas, passarela e ruínas dentro do pátio (pedido do coordenador, para não ficar vazio); arena plana, com o poço só desenhado no piso; estrado do trono no fundo sul.

## Referências, em palavras

- **Dark Souls 3, Undead Settlement (pátio).** Céu cinza-chumbo sem sol, madeira cinza desbotada, árvores secas, carroças e jaulas; fogueiras grandes guiam o olho.
- **Dark Souls 3, portão do Lothric Castle à noite (entrada).** Portão escuro entre duas tochas, com o fogo quente como único ponto claro.
- **Dark Souls 3, inimigos caídos entre os objetos, e os Armos de Zelda (armaduras).** Parecem enfeite até o jogador chegar perto: sentadas, ajoelhadas, caídas.
- **Elden Ring, sala do trono de Stormveil (H).** Colunas com tochas, estátuas gigantes dos dois lados, candelabros.
- **Elden Ring, salas de Godfrey e de Morgott (H).** Pedidas pelo coordenador: figura clara no fundo do eixo, laterais escuras.

Cores em uso (valores escolhidos pelo Claude, lineares do Godot): pedra 0,24/0,27/0,32; parede de pedra miúda 0,42/0,42/0,44; rocha 0,27/0,27/0,29; mato 0,20/0,20/0,12; pano 0,20/0,035/0,035; ouro 0,42/0,31/0,15; luz fria do trono 0,70/0,78/0,92. Alcance do fogo: tocha 11 m, braseiro 18 m, fogueira 16 m. Névoa da foto de 24 a 260 m.
