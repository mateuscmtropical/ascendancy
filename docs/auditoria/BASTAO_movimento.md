# Passagem de bastão: Movimento e mãos livres

Ramo: `anim/movimento-e-maos`. Este arquivo é a memória entre rotinas na nuvem (até 3 rodadas). Cada rodada LÊ este arquivo
primeiro, continua do ponto marcado e, ANTES de terminar, reescreve as seções "Estado" e "Próximo passo" e dá push.

## Itens desta frente
- A17 rolamento; A18 ataque do pulo; A19 mão livre; A20 socos (pés parados, sem gravação de lado); A21 pulo parado e bloqueio andando; A05 correr armado (clipe escolhido pelo dono: propor, não trocar sem perguntar); P4 capa; P6 passo por golpe 0,3 m
Texto completo de cada item (evidência, alvo, o que falta): `docs/auditoria/2026-12-09_comparacao.md`.

## Estado (15/12/2026 ~02h45 UTC, fim da rodada 2 na nuvem)
Último commit de código: a85dd6a9. Todo item da frente tem código; nada visto em vídeo depois de dae6e459 (14/12),
nem da rodada 1, nem desta.
- A21 bloqueio andando (ca7ae431 + a85dd6a9): causa medida em teste. Nos clipes carregados (`CARRIED_CLIPS`) o braço do
  broquel lia as chaves no peito de cada quadro da caminhada/corrida da biblioteca; esse peito olha para a frente e gira
  com a passada, e a pose `BLOCK` foi chaveada num peito virado com o ombro esquerdo à frente. Resultado: mão do broquel
  a 0,28 m (andando) e 0,43 m (correndo) do lugar da pose parada; correndo chegava ao lado do ombro (0,11 m à frente).
  Agora `sword_rig.bake(..., steady=pose)` lê o braço do escudo no giro do peito da pose parada
  (`steady_chest_turn`, `STEADY_SHIELD` em `sword_moves.py` e `shield_holds.py`) e a corrida de guarda
  (`Block_Run_Loop`, `Block_Run_Shield_2H_Loop`) tira 85% do giro do tronco acima do quadril em volta da vertical
  (`build_melee_animations.steadied`, `STEADY_TRUNK_SHARE` 0,85, `RESHAPE_BY_CLIP`). Pernas iguais. Medido: 0,016 m
  andando, 0,105 m correndo (dois-mãos igual), antebraço no tronco 0,0 cm nos quatro clipes (com 1,0 o escudo em duas
  mãos entrava 2,3 cm; com 0,7 o broquel passava de 0,45 m do peito). Números 0,85 e limites 0,1/0,15 m do teste: número
  do Claude, dono não escolheu. Teste novo `test_the_buckler_held_up_on_the_move_stays_where_the_standing_block_has_it`
  (falha com o melee.glb anterior: 0,28 / 0,43 / 0,14 / 0,39 m).
- melee.glb rebakeado de novo com bpy 5.2.3 do PyPI (receita abaixo; KayKit REUSED; pegadas de duas mãos 0,0 cm).
- P4 capa ("pano duro e reto com cantos vivos"): olhei `tools_src/build_apparel.py` (`cape`: grade 15x9, barra reta,
  cantos em ângulo reto, sem dobras). Arredondar a barra/pôr dobras exige rodar o build_apparel no Blender com os
  pacotes CC0 de `tools/vendor` (não existem na nuvem) e ver em print: não mexi.
- Receita do bake na nuvem: `python3 -m venv ../bpyenv && ../bpyenv/bin/pip install bpy==5.2.3`, depois
  `../bpyenv/bin/python tools_src/build_melee_animations.py` (~70 s) e `--import` do Godot.

Testes desta rodada (depois de a85dd6a9): sword_moves 16/16, plunge_legs 3/3, blade_edge 1/1, blade_grip 2/2,
two_hand_clips 9/9, weapon_poses 15/15, shield_holds 5/5, gear_roll 7/7, roll_commitment 6/6, player_controller 16/16,
fighter_moves 10/10, blow_step 5/5, sword_and_shield 12-13/13 ("the blade leaves a ribbon while it cuts" instável:
falhou 2 de 6 execuções, já falhava assim na rodada 1; não toca nos clipes de escudo). Suíte inteira depois de a85dd6a9: 1706 testes, 1703 passando; falham só
test_creature_balance (slime guard 4/5, dificuldade), test_trailer4_shots (tavern_night 0,7 < 0,78), ambos iguais
na main, e o rastro instável de test_sword_and_shield.
`features/player/player_controller.gd` continua passando do limite de 500 linhas do gdlint (vem da main).

## Próximo passo
1. Rodada 3: sobra pouco para fazer sem tela. Opções, em ordem: (a) investigar o rastro instável de
   `test_sword_and_shield` ("the blade leaves a ribbon while it cuts"; falha ~1 em 3) e dar um teste firme, se a causa
   for desta frente; (b) A19 mão livre / A20 socos: só se houver medida em teste que mostre defeito (sem mudar gosto).
   Se nada disso render, só registrar e passar.
2. P4 capa: barra arredondada e dobras em `tools_src/build_apparel.py` (`cape`) — só no PC do dono (Blender + vendor).
3. Gravar no PC do dono (não dá na nuvem): bloqueio parado, andando e correndo pela frente e pelos lados
   (`fight_reel.tscn --reel=sword`), mergulho (pés no pouso, pernas no ar), rolamento encolhido, corrida armada com o
   calcanhar, socos de lado (`fight_shots.tscn FightSide --animation=combat/Punch_Jab --seconds=0 --until=0.9 --strip=8`),
   passo do golpe em chão limpo com alvo travado, capa parando. Depois, revisão cega.
4. Perguntas ao dono: A05 (o dae6e459 fez o joelho de trás dobrar até 35° na corrida armada: fica ou volta?), A19 (abrir
   mais a mão vazia?), A21 passo (curto e agachado foi tirado a pedido dele; o tronco da corrida de guarda agora fica de
   frente, sem o giro da passada: aprova?), P6 direção apertada.

## Registro das rodadas
(cada rodada acrescenta 1 bloco: data/hora UTC, commits, testes rodados com resultado, o que ficou pela metade)

### Rodada 1 — 15/12/2026, 00:14 a ~01:05 UTC (nuvem)
- Commits: f1bd6b5e (lint das cenas de medida grab/sheath), 7f4bc379 (P6 passo exato), 920c02a8 (teste da corrida armada
  com o calcanhar do A05), a744a933 (A18 pernas do mergulho + melee.glb rebakeado com bpy), e este do bastão.
- Testes: suíte inteira 1702/1698 antes do A18; depois do A18: test_plunge_legs 3/3, sword_and_shield 13/13,
  sword_moves 15/15, blade_edge 1/1, blade_grip 2/2, two_hand_clips 9/9, weapon_poses 15/15, fighter_moves 10/10,
  gear_roll 7/7, shield_holds 5/5, roll_commitment 6/6, player_controller 16/16, blow_step 5/5.
  Falham (iguais na main): test_creature_balance, test_trailer4_shots.
- Pela metade: nada. Nada visto em vídeo (nuvem sem tela).

### Rodada 2 — 15/12/2026, 02:04 a ~02:50 UTC (nuvem)
- Commits: ca7ae431 (A21: braço do broquel no peito da pose parada, primeira versão com meio caminho na corrida),
  a85dd6a9 (A21: tronco da corrida de guarda de frente, broquel fixo andando e correndo; melee.glb rebakeado com bpy),
  e este do bastão (+ linha Status do A21 no relatório).
- Medido (mão do broquel, a partir do peito, contra a pose parada): andando 0,28 -> 0,016 m; correndo 0,43 -> 0,105 m;
  escudo em duas mãos 0,14 -> 0,016 e 0,39 -> 0,106 m; antebraço no tronco 0,0 cm nos quatro.
- Testes: suíte inteira 1706/1703 (falhas: creature_balance e trailer4_shots iguais na main; rastro instável de
  sword_and_shield). Teste novo do A21 falha com o melee.glb anterior.
- Pela metade: nada. Nada visto em vídeo (nuvem sem tela).
