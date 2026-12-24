# Passagem para a nuvem: cavaleiro renegado (chefe, set do jogador e espada)

Ramo: `arte/cavaleiro-azul`. Reescrito em 21/12 à noite, no fim da rodada 1 de 2 da nuvem.

## O que foi pedido

- O dono rejeitou a primeira armadura ("está um lixo") e mandou seguir a figura dele como planta. Ela não está no repositório (arte de terceiros: não copiar, não traçar, não pôr aqui). A descrição está no fim deste arquivo.
- Etapa A, a forma: **aprovada** pela coordenação em 21/12, com quatro acertos (abaixo).
- Etapa B, a cor: aço quase preto azulado e azul vivo nas fendas. O dono, sobre a espada: "tem que ser poder azul, não é algo fixo como aço pintado de azul, sacou? Aí fica fazendo movimento de poder saindo". Vale para a armadura também.
- O penacho é **vermelho aceso** (último pedido da coordenação, igual à figura). Uma regra anterior dizia azul; foi substituída.
- O chefe deixa o set inteiro, e ele tem de ser jogável: elmo, peito, manoplas, grevas (com as botas) e capa, no homem e na mulher, sem furar em golpe, rolagem e corrida.
- Entrega da etapa B: foto do modelo colorido no jogo (frente, 3/4, costas) de dia e de noite, o herói vestido e um vídeo curto da espada.

## Estado (fim da rodada 1)

| Parte | Estado |
|---|---|
| Forma do chefe | aprovada; não refazer |
| Penacho | 110 fios finos de três lados com pontas soltas e a segunda mecha (26 fios) atrás do ombro esquerdo; **visto** |
| Capa | mais larga, barra em línguas curvas de vão redondo, seis pedaços soltos no ar, azul vivo no alto e escura na barra; **vista** |
| Pernas e pés | V acesos na coxa e na canela; bico comprido no pé, duas garras dos lados; **vistos** |
| Cor | aço quase preto azulado; escamas com moldura escura (sem ela viravam uma mancha azul só); **vista** de dia e de noite |
| Energia viva | o brilho corre em fios nas fendas, e saem fiapos da viseira, dos ombros e da lâmina; vista em fotos e em 20 quadros do vídeo da espada, gravado a 12 quadros por segundo |
| Peças no herói | as 10 malhas novas geradas e vistas em 14 poses, homem e mulher |
| Capa sem furo | medido em malha deformada, com teste (abaixo) |
| Conjunto misturado | visto sem manoplas, sem grevas e sem peitoral. Corrigido: a calça do herói furava as grevas; agora some só com elas, e as grevas ganharam um calção de malha no quadril |
| Set cai do chefe e veste | teste `test_the_set_he_leaves_goes_on_the_hero` |
| Triângulos | chefe 60.358 (limite 64.780) |

### Furo da capa: antes e depois
Parte dos pontos das placas das costas e das pernas que aparece do lado de fora do pano (`test_knight_set_clearance.gd`; 8 instantes por clipe; na rolagem o pior instante, de cabeça para baixo, sai da conta):

| Clipe | Antes, homem / mulher | Depois, homem / mulher |
|---|---|---|
| Corrida armada | 5,4% / 3,9% (até 25 cm) | 0,8 a 1,8% / 0,6% (até 15 cm) |
| Golpe de duas mãos | 1,05% / 0,66% | 0,5% / 0,4% |
| Rolagem | não comparável (a conta antiga incluía o pior instante) | 0,5% / 0,7% |

O que sobra é a beira das placas no pé da gola e a canela de raspão. Num instante da rolagem, de cabeça para baixo, o pano ainda passa das pernas.
Causas: três correntes de ossos para uma capa larga (a perna passava entre elas; agora são cinco) e o pano desenhado 32 cm para a esquerda com as cápsulas no lugar da perna (`ApparelSway.KNIGHT_LEG_SHIFT`).

### Erro achado no chefe
`knight_model.gd` procurava três materiais que não existem mais e parava na malha de sombra, que não tem material: dava erro de script a cada nascimento do chefe. Corrigido; a fúria (`kindle`) agora acende armadura e lâmina com `PowerWisps.ignite(self, PowerWisps.FURY)`.

### Decisões e de onde vêm
- Capa comprida que voa atrás de quem corre, acima da canela: as capas longas de **Elden Ring**.
- Peça de armadura que troca a parte inteira do corpo, sem a roupa de baixo aparecer: também **Elden Ring** (as grevas escondem a calça do herói).
- O set inteiro cai do chefe e é vestido na hora: os sets de chefe de **Elden Ring** e **Dark Souls**.
- Números do Claude, dono não escolheu: quantidade e largura dos fios; `CAPE_FLARE` 2,8, `CAPE_BLOWN` 0,32 m, `CAPE_HEM` 0,17 m; freio 0,7 e peso 0,4 da capa; cores dos dois degradês (`knight_cloth.tres`, `knight_crest.tres`); força, velocidade e aperto do brilho em `blade_energy.gdshader`; tamanho dos fiapos.
- Texto do elmo: dizia penacho azul; agora diz vermelho ("A red crest still burns above it, the one fire Aldric never let go out.").

## P61, o penacho (22/12, 20:40): feito, falta testar a versão final

O dono, com o set vestido: "o cabelo também é poder saindo em formato desse cabelo, não é fixo", e sobre a segunda mecha: "o da nuca remova". **Isto vale por cima do que este arquivo diz do penacho e da segunda mecha.**

- A mecha da nuca saiu do chefe e do elmo (homem e mulher), com a corrente de ossos dela (`plume_3_*`).
- O penacho são 72 fitas presas aos ossos da crina, com o shader `art/shaders/crest_flame.gdshader`: umas fazem o corpo, outras descolam do arco em labareda, outras são clarões que percorrem a curva e somem. O arrasto do movimento e o sumiço na morte vêm de `PowerWisps` (`drift`, `gone`), pelos fiapos do osso `Head`.
- Sem luz nova, sem sombra da crina. Chefe de 60.358 para 50.678 triângulos. A fita é transparente (antes a crina era opaca): fps **não medido**.
- Fotos da versão final em `revisao/cavaleiro/2026-12-22_penacho_*.jpg` (estúdio, render por software): `tests/shots/knight_crest_shots.tscn`, rodar com `--fixed-fps 30`.
- Testes na versão anterior do shader, antes de juntar a base nova: knight_set 9/9, boss_knight 14/14, outfit_in_game 13/13, boss_prize 11/11, mula_sem_cabeca 14/14. Falharam 1 em blade_energy e 3 casos em knight_set_clearance, por erro dos próprios testes, que a base `conserta/junta-22` corrigiu. **Depois de juntar a base nada foi rodado.**

Falta: (1) rodar esses 7 testes e o test_boss_facing; (2) ver no mundo do jogo, de noite, no ângulo do dono; (3) medir fps com a placa de vídeo; (4) ver a morte do chefe: a crina tem de sumir com ele.

## O que falta, em ordem

1. No PC, `tests/shots/blade_energy_reel.tscn` a 60 quadros por segundo. A 12 quadros, na nuvem, o pano da capa amassa em blocos ao parar e nos golpes; as molas dependem do tamanho do quadro, então só a 60 dá para saber se isso existe no jogo. Se existir, o suspeito é o peso baixo (`KNIGHT_GRAVITY` 0,4).
2. No PC: fotos no mundo do jogo (as de agora são de estúdio) e fps com a placa de vídeo (`fps-bench`). Não medido. O que pesa: chefe com 60 mil triângulos, 25 ossos soltos na capa contra 15 antes, sem luz nova.
3. De dia, contra céu claro, os fiapos quase somem, porque são luz somada. Contra pedra e mato aparecem. Se o dono quiser vê-los contra o céu, precisa de um contorno no `flame_ribbon.gdshader`, que também é da mula.
4. Parado, a língua da capa à direita dele abre um pouco para fora (dobra de 28 graus no homem; o teste trava em 35).
5. Antes do PR: juntar com `origin/chefe/cavaleiro-fases`, que também mexe em `knight_model.gd` e `test_boss_knight.gd`. Ficar com as fases de lá e com `_glow(_eyes, ...)`, `PowerWisps.ignite` e o `material != null` daqui.

## Como gerar

Na nuvem, `download.blender.org` é barrado. O que funciona: `uv venv --python 3.13 bv && uv pip install --python bv/bin/python bpy==5.2.0`, e rodar `bv/bin/python tools_src/build_knight_set.py` (26 s) no lugar de `blender -b --factory-startup -P`. No PC, com o Blender instalado:

```
blender -b --factory-startup -P tools_src/build_boss_knight.py              # espada, chave e corpo do chefe
blender -b --factory-startup -P tools_src/build_boss_knight.py -- corpo     # só o corpo
blender -b --factory-startup -P tools_src/build_knight_set.py               # as 10 peças do jogador
blender -b --factory-startup -P tools_src/render_knight_form.py             # forma em cinza, em build/knight_form/
godot --headless --path . --import
godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/unit/test_blade_energy.gd -gexit
xvfb-run -a godot --path . --rendering-driver vulkan --resolution 1280x900 tests/shots/knight_color_shots.tscn -- --shot-out=/tmp/chefe.png
xvfb-run -a godot --path . --rendering-driver vulkan --resolution 960x540 --fixed-fps 24 --write-movie /tmp/espada.avi tests/shots/blade_energy_reel.tscn
```

Foto sem placa de vídeo, confirmada nesta rodada: `VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1920x1080x24" godot --audio-driver Dummy --path . --rendering-driver vulkan --resolution 960x900 <cena> -- --shot-out=<saida.png>`. As cores saem em 1 minuto, as 28 poses em 2 a 3. `knight_wear_shots.tscn` aceita `--without=peitoral_cavaleiro,...` (conjunto misturado) e `--count=N`.

## Onde está cada coisa

- `boss_knight_shapes.py`: as formas. `leaf` placa, `lame` lâmina larga, `groove` sulco aceso na borda dela, `vein` fenda acesa lançada sobre as placas, `charge` escreve o UV que o shader lê.
- `boss_knight_armor.py` tronco, gola, ombreiras, quadril e a tabela de cores; `boss_knight_limbs.py` braços e pernas; `boss_knight_helm.py` elmo e penacho; `boss_knight_sword.py` espada.
- No Blender o azul é o material `M_KnightPower`; na importação ele vira `art/vfx/knight_power.tres`, animado.
- Quem segura a espada diz a força: `BladeEnergy.of(espada).power`, de 0 a 1 (guardada 0,15, na mão 0,5, golpe 0,85, fúria 1,0). `PowerWisps.ignite(no, forca)` acende tudo que estiver sob o nó, espada e armadura.

## Armadilhas

- `features/floor/knight_model.gd` e `tests/unit/test_boss_knight.gd` também são alterados no ramo `origin/chefe/cavaleiro-fases` (ver "O que falta", 5).
- Medir pano: os ossos do balanço só valem dentro do sinal `skeleton_updated`. Lidos depois, dão a pose sem balanço, e o número não muda com nada.
- Mudou `CAPE_BLOWN`: refazer `ApparelSway.KNIGHT_LEG_SHIFT`.
- `weapon_hands.gd` está sendo dividido no ramo `combate/duas-armas`; aqui são só 6 linhas a mais.
- `build_apparel.slim` apaga o UV; `build_knight_set.py` o desliga. O exportador glTF vira o V.
- `flame_ribbon.gdshader` também é da mula sem cabeça: com `release_rate` 0 ela não deve mudar.
- Os ombros são desenhados com o braço caído e levados à pose do esqueleto por `Rig.settle`.
- O corpo do chefe é 6% mais estreito e 6% mais alto que o do herói (`SLIM`), por escala do esqueleto.
- Na rolagem (`melee/Roll_Armed`) os pés afundam cerca de 0,4 m mesmo sem o set: é do clipe.
- gdformat e gdlint sem avisos, arquivos com menos de 500 linhas, comentários em português.

## A figura do dono, em palavras

Cores tiradas de pontos da imagem; servem de guia, há muita variação de luz. A luz azul vem da direita dele (esquerda de quem olha), e o outro lado cai quase no preto.

**Conjunto.** Cavaleiro em pé, magro e alto, visto de frente e um pouco de lado. Triângulo invertido: ombros muito largos, cintura fina, pernas compridas e juntas. Aço quase preto azulado (`#070A13`, `#05080E`, `#090C14`), azul-marinho nas áreas médias (`#10162F`, `#151A6D`) e azul forte onde a luz bate (`#3755F2`). Os contornos são serrilhados, e cada placa termina em ponta.

**Penacho.** Vermelho aceso (`#FF2925`), médio `#9F151D`, puxando ao roxo na queda (`#7D2266`). Sai do cume, sobe num arco alto e cai pela direita dele até o ombro. Muitos fios finos e brilhantes, com pontas soltas que se afastam. Uma segunda mecha, mais escura na raiz (`#640F27`), sai de trás do ombro esquerdo, curva para fora e desce em pontas finas.

**Elmo.** Estreito, quase preto. Três pontas altas como coroa, a do meio na frente e as outras dos lados, com vãos em U. Uma quilha desce pela testa. Os olhos são um V azul-claro (`#437AD1` a quase branco) cujas pontas sobem para as têmporas; do meio desce um fio aceso até o queixo. Da ponta de cada olho saem raios finos, azul-ciano, para fora e para trás. A máscara afina em V até o peito.

**Gola.** Alta e irregular, de lâminas escuras, abraçando o queixo. No meio, do queixo ao alto do peito, escamas claras em V, quase brancas e ciano (`#6FDDFC`), acesas.

**Ombreiras.** Três camadas de placas largas, de borda curva, com pontas para fora. Um fio azul-claro acompanha cada borda. Na direita dele a de cima tem um desenho aceso em curvas, como um S. Lanças finas e escuras (`#101444`) saem para cima e para fora: uma na direita, duas na esquerda.

**Peito.** Placas escuras em V, uma sobre a outra, da clavícula à cintura. Fendas acesas descem dos dois lados para o centro, abaixo da gola. Uma estrela de quatro pontas, de contorno claro, em cada lado, junto ao ombro; a da direita é maior.

**Barriga.** Uma espinha de peixe quase branca (`#FAFDFE`): folhas curvas que sobem do meio para os lados, fechando em ponta embaixo, partidas por uma linha escura.

**Braços.** Entre a ombreira e o cotovelo, escamas quase brancas (`#FCFCFD`) com linhas escuras. Cotoveleira escura com um V aceso e uma estrela de espinhos compridos para fora. Antebraço liso e escuro. O punho abre em pontas; mão em garra, com fendas ciano no dorso e entre os dedos.

**Quadril.** Cinto escuro em camadas de borda ondulada (`#010106`), com fio azul fino. Na frente, um pouco para a esquerda dele, faixas claras em arco, uma sob a outra, ciano e branco com sombra `#2E3EAD`. Dos lados, escudos pontudos em camadas descem até o meio da coxa e abrem para fora.

**Pernas.** Placas escuras e lisas, compridas (`#151A6D` na luz, `#02020A` na sombra). Vincos em V e diagonais acesos, bem finos, na coxa e na canela. Joelho em losango de ponta para baixo, contornado de azul. Ganchos finos saem para fora e para cima na lateral da canela e no tornozelo.

**Pés.** Bota escura em bico longo, com lâminas sobre os dedos, garras e ganchos curvos para cima no peito do pé e no calcanhar.

**Capa.** Enorme, presa atrás dos ombros. Abre larga e voa para a esquerda dele, quase na horizontal no alto. Azul vivo perto do corpo (`#2A62C9`), `#162895` no meio, `#151C39` longe, `#262538` na barra. A barra é rasgada em línguas curvas como chamas, com recortes redondos e pedaços soltos no ar. Pequenas fagulhas azuis flutuam na frente dela.

**Espada.** De duas mãos, na mão esquerda, apontada para baixo e para fora, quase do tamanho dele. Cabo escuro enfaixado. Junto ao cabo a lâmina abre em duas asas em V, de contorno recortado em degraus, e afina até a ponta. O miolo é aço escuro (`#272D43`) com arabescos azuis finos. Um dos fios é quase branco e ciano (`#A2EDFF`), o outro mais apagado (`#477ED0`). Das asas saem línguas e fios de energia (`#335EF6` a branco) que se enrolam e se soltam.


## Fotos desta rodada (estúdio, render por software)

Em `revisao/cavaleiro/`: `2026-12-21_chefe_dia_e_noite.jpg`, `2026-12-21_set_no_heroi_homem_mulher.jpg` (14 poses de cada) e `2026-12-21_energia_da_espada_quadros.jpg`.

## Registro das rodadas

### Rodada 1 de 2: 22/12/2026, 00:12 a 01:15 UTC (noite de 21/12 no Brasil)
- Suíte GUT inteira, um processo por arquivo, quatro por vez: 293 arquivos, 2.164 testes, 2.162 passaram, 2 falharam, nenhum erro de script.
  - `test_player_fidgets`: `Parameter "texture" is null`. Sozinho, depois, passou 2/2.
  - `test_post_garrison` (`test_far_capes_hang_still`): `Parameter "mem" is null` / `"m" is null`, erro do renderizador vazio do `--headless`. Intermitente: em 7 rodadas, 4 passaram 9/9 e 3 falharam 1. Parece corrida entre threads, e os soldados dele não usam o set, mas **não foi comparado com a `main`**.
- Depois da suíte mudaram as malhas (calção das grevas) e um teste. Repetidos: `test_knight_set` 8/8, `test_knight_set_clearance` 2/2 (8 casos), `test_outfit_in_game` 13/13, `test_boss_prize` 9/9, `test_boss_knight` 7/7. O resto da suíte não foi repetido.
- `gdformat` e `gdlint` sem aviso nos arquivos tocados.
- Rodada 2: itens 3 e 4 de "O que falta" são os que dá para fazer na nuvem; 1, 2 e 5 são do PC.
- O último commit da rodada só traz `.import` e `.uid` que o Godot gerou para arquivos da `main` que ainda não os tinham (acampamento, chefes, texturas, scripts). Não é trabalho desta frente: se no PC ou em outro ramo já nasceram com outro uid, no conflito fique com os de lá.
