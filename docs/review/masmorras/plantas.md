# Plantas das oito masmorras do andar 1

Desenho: `plantas.png` (gerado por `tools_src/draw_dungeon_plans.py`; norte para cima, escala em
cada quadro). Os pontos e a ordem de força são do dono; lugar, tamanho, caminhos e guardas são
escolha do Claude, o dono não escolheu. Referência de cada regra em `../chefes_e_masmorras.md`.

| id | Lugar e tamanho | Caminho A | Caminho B | Atalho (abre por dentro) | Baú fora do caminho | Guardas | Arena |
|---|---|---|---|---|---|---|---|
| boss_2 | Castelo em ruínas, 61 × 86 m, três alturas | capela sem teto e a escada do fundo | escadas do leste, muralha, ponte de tábuas | grade da escadaria no eixo, vista já do portão | torre no fim da muralha | 6 bandidos em 4 postos | salão sem teto, raio 13 |
| floor_boss | Cidadela goblin, 110 × 120 m, quatro patamares | pátio das choças e rampa oeste | vala por baixo do muro leste | elevador de carga da torre ao portão | varanda da torre-labirinto | goblins dos dois tipos | salão do trono no topo, raio 16 |
| boss_3 | Masmorra funda, 64 × 70 m, três níveis (interno) | celas | ralos alagados | corrente do poço central | cela que só seca depois de abrir a comporta | slimes e um forte | salão inundado, raio 14 |
| mini_north | Covil dos lobos, 100 × 50 m cavado no morro de arenito (fenda aberta de 50 m) | túnel do ossário, com fresta | saliência do riacho gelado (3 m acima) | toras em pé na saliência 1,8 m acima da forquilha: empurradas de dentro, viram rampa | nicho fora da saliência, embaixo de uma fresta | 6 lobos em 4 postos | a furna, poço aberto com queda d'água e lagoa, raio 11,5 |
| mini_south | Mina abandonada, 60 × 75 m cavada no morro de xisto, pátio de 34 × 26 m na boca | trilho do carrinho, que sobe em rampa | galeria velha escorada | elevador de gaiola: o freio só se solta no patamar de cima | beco do minério, no meio do trilho | 6 goblins em 4 postos | salão de extração com o lago ao fundo, raio 12 |
| mini_southwest | Ravina das ruínas, 40 × 92 m, duas alturas | leito do riacho | aqueduto quebrado na parede | ponte que desce do lado de cima | alto do aqueduto | javalis | círculo de pedras, raio 12 |
| mini_east | Torre de vigia, 54 × 54 m, torre de 4 andares | portão da paliçada e escada de dentro | andaime por fora da torre | escada de corda da torre ao pátio | porão da torre | bandidos e arqueiros | terraço no topo, raio 9 |
| mini_island | Templo afundado, 66 × 66 m, 4 m abaixo do lago | colunata seca | corredor alagado | comporta da frente | torre do sino | slimes | santuário, raio 12 |

## Medidas das alturas (todas)
Degrau de escada 0,20 m (o herói sobe andando até 0,20), lance de 3,2 m, caminho de muralha a
6,4 m, porta de passagem com 1,8 m ou mais, portão com 4 m. Módulo de parede e de piso: 4 m.

## O terreno em cada ponto (medido no gerador, versão 8)
Altura do chão em 81 pontos de um quadrado do tamanho do lugar, sem o achatamento. "Melhor" é o
menor relevo achado a até 150 m, de 50 em 50 m.

| id | Lado | Relevo | Inclinação média | Melhor perto | Decisão |
|---|---|---|---|---|---|
| floor_boss | 120 m | 85 m | 41° | 70 m, a 71 m dali | fica no ponto; os patamares sobem a encosta (uns 8 m cada) em vez de achatar tudo |
| boss_2 | 90 m | 11 m | 6° | 5 m, a 112 m dali | fica no ponto, campo achatado |
| boss_3 | 50 m | 35 m | 35° | 23 m, a 100 m dali | fica no ponto: é interno, boca virada para o oeste, que desce |
| mini_north | 40 m | 24 m | 35° | 20 m, a 150 m dali | fica no ponto: interno, boca para o oeste (o vale é a oeste; norte e leste sobem), chão da boca na altura natural dela |
| mini_south | 40 m | 58 m | 47° | 16 m, a 112 m dali | fica no ponto: interno, boca para o norte, que desce 15 m em 60 m; chão da boca na altura natural dela, o morro cobre o corte |
| mini_southwest | 90 m | 65 m | 46° | 32 m, a 112 m dali | fica no ponto: já é um fundo de vale (norte, leste e oeste sobem 38 a 55 m), entrada pelo sul |
| mini_east | 60 m | 62 m | 40° | 19 m, a 112 m dali | **precisa de 112 m de folga** (50 m a oeste, 100 m ao sul): é um cume 27 m mais alto, lugar de torre de vigia |
| mini_island | 70 m | 0 m | 0° | 0 m | fica no ponto, ilha já plana |
