# Passagem para a nuvem: cavaleiro renegado (chefe, set do jogador e espada)

Ramo: `arte/cavaleiro-azul`. Escrito em 21/12, 20:40. O último commit de trabalho é um WIP: **nada da etapa de cor foi visto nem testado ainda.**

## O que foi pedido

- O dono rejeitou a primeira armadura ("está um lixo") e mandou seguir a figura dele como planta. Ela não está no repositório (arte de terceiros: não copiar, não traçar, não pôr aqui). A descrição está no fim deste arquivo.
- Etapa A, a forma: **aprovada** pela coordenação em 21/12, com quatro acertos (abaixo).
- Etapa B, a cor: aço quase preto azulado e azul vivo nas fendas. O dono, sobre a espada: "tem que ser poder azul, não é algo fixo como aço pintado de azul, sacou? Aí fica fazendo movimento de poder saindo". Vale para a armadura também.
- O penacho é **vermelho aceso** (último pedido da coordenação, igual à figura). Uma regra anterior dizia azul; foi substituída.
- O chefe deixa o set inteiro, e ele tem de ser jogável: elmo, peito, manoplas, grevas (com as botas) e capa, no homem e na mulher, sem furar em golpe, rolagem e corrida.
- Entrega da etapa B: foto do modelo colorido no jogo (frente, 3/4, costas) de dia e de noite, o herói vestido e um vídeo curto da espada.

## Estado

| Parte | Estado |
|---|---|
| Forma do chefe | aprovada em cinza |
| Quatro acertos (penacho fino com segunda mecha; capa larga, torta e mais rasgada; V nas coxas e canelas; bico e garras no pé) | escritos e gerados no `.glb`, **não vistos** |
| `art/bosses/forsworn_knight.glb` | gerado com a cor: 55.994 triângulos (limite combinado 64.780; o rejeitado tinha 25.912), 8 materiais |
| `art/weapons/espada_renegada.glb` | gerada com a energia: 2.746 triângulos |
| Energia (`features/combat/power_wisps.gd`, `blade_energy.*`, `knight_power_import.gd`, `art/shaders/blade_energy.gdshader`, `art/vfx/knight_*.tres`) | escrita, formatador e linter limpos, **nunca importada nem rodada na forma atual** |
| `art/apparel/*_cavaleiro_*.glb` (as peças do jogador) | **ainda são a armadura antiga, rejeitada**. O gerador novo está pronto e não foi rodado |
| Vídeo da espada | cena pronta (`tests/shots/blade_energy_reel.tscn`, 14,4 s), não gravado |

Última rodada de testes, com a versão ANTERIOR da energia: `test_mula_sem_cabeca` 14/14, `test_outfit_in_game` 12 passam e 1 falha, `test_scabbard_clearance` 3/3, `test_weapon_swap` 2/2, `test_boss_knight` 4 passam e 2 falham, `test_blade_energy` 1 passa e 5 falham. (O registro imprime o nome do arquivo depois do resultado; na dúvida, rode de novo.) A causa das falhas era a malha das línguas nula antes do `_ready`; foi corrigida com uma malha vazia na cena, sem nova rodada.

## O que falta, em ordem

1. Importar o projeto e ver se `knight_power_import.gd` roda sem erro (ele usa `power_wisps.gd`, que é `@tool`).
2. Cor: `tests/shots/knight_color_shots.tscn` tira frente, 3/4, lado, costas e perto, de dia e de noite. É um cenário de estúdio, não o mundo do jogo. Olhar e corrigir. O que pode estar errado: azul demais, porque o tubo do tronco inteiro é aceso por baixo das placas; fendas flutuando ou enterradas (`vein`); capa atravessando a perna esquerda (`blow`); garras do pé no chão.
3. Energia viva: conferir que o brilho corre na armadura e que saem fiapos da viseira, dos ombros e da lâmina. As raízes dos fiapos (`HEAD_WISPS`, `SHOULDER_WISPS`) foram postas por conta, sem ver.
4. Peças no herói: rodar `build_knight_set.py`, commitar os 10 `.glb`, tirar `tests/shots/knight_wear_shots.tscn` (14 poses, homem e mulher) e corrigir o que furar. `test_knight_set.gd` já exige o material novo e **vai falhar até isso ser feito**.
5. Conjunto misturado: peitoral sem manoplas deixa a manga do herói (`_Ranger_Arms`) sobre o braço fino. Decidir em `PlayerOutfit.COVERED_BY`.
6. Vídeo da espada: de perto, andando e em combo, e uma tira de 6 quadros seguidos.
7. Testes: boss_knight, knight_set, outfit_in_game, boss_catalog, boss_prize, boss_fight, cloak_clear_of_back, shield_on_back, shield_grips, shield_guard_clearance, sword_and_shield, weapon_hand_over, weapon_swap, scabbard_clearance, post_garrison, mula_sem_cabeca, blade_energy.

## Como gerar

Blender 5.2.3 e Godot 4.7.2, no Linux. Os scripts do Colab não estão no repositório.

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

Sem placa de vídeo, o Vulkan por software (`mesa-vulkan-drivers`, `VK_ICD_FILENAMES` no `lvp_icd`) é o caminho tentado; a foto não chegou a sair por ele, então não está confirmado.

## Onde está cada coisa

- `boss_knight_shapes.py`: as formas. `leaf` placa, `lame` lâmina larga, `groove` sulco aceso na borda dela, `vein` fenda acesa lançada sobre as placas, `charge` escreve o UV que o shader lê.
- `boss_knight_armor.py` tronco, gola, ombreiras, quadril e a tabela de cores; `boss_knight_limbs.py` braços e pernas; `boss_knight_helm.py` elmo e penacho; `boss_knight_sword.py` espada.
- No Blender o azul é o material `M_KnightPower`; na importação ele vira `art/vfx/knight_power.tres`, animado.
- Quem segura a espada diz a força: `BladeEnergy.of(espada).power`, de 0 a 1 (guardada 0,15, na mão 0,5, golpe 0,85, fúria 1,0). `PowerWisps.ignite(no, forca)` acende tudo que estiver sob o nó, espada e armadura.

## Armadilhas

- `features/floor/knight_model.gd` e `tests/unit/test_boss_knight.gd` são alterados no ramo `origin/chefe/cavaleiro-fases`; este ramo não mexe neles. Os materiais `M_KnightVeins`, `M_KnightPanels` e `M_KnightRunes` não existem mais: `_own_material` devolve um material vazio e o código segue sem erro, mas `kindle()` só aumenta o brilho dos olhos (`M_KnightEyes`). Para a fúria acender o resto, falta lá uma linha: `PowerWisps.ignite(self, PowerWisps.FURY)`.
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
