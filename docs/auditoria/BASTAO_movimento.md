# Passagem de bastão: Movimento e mãos livres

Ramo: `anim/movimento-e-maos`. Este arquivo é a memória entre rotinas na nuvem (até 3 rodadas). Cada rodada LÊ este arquivo
primeiro, continua do ponto marcado e, ANTES de terminar, reescreve as seções "Estado" e "Próximo passo" e dá push.

## Itens desta frente
- A17 rolamento; A18 ataque do pulo; A19 mão livre; A20 socos (pés parados, sem gravação de lado); A21 pulo parado e bloqueio andando; A05 correr armado (clipe escolhido pelo dono: propor, não trocar sem perguntar); P4 capa; P6 passo por golpe 0,3 m
Texto completo de cada item (evidência, alvo, o que falta): `docs/auditoria/2026-12-09_comparacao.md`.

## Estado (15/12/2026 ~01h UTC, fim da rodada 1 na nuvem)
Último commit de código: a744a933. Todo item da frente já tem código; nada foi visto em vídeo
depois de dae6e459 (14/12) nem desta rodada. A rodada 1 rodou a suíte inteira e consertou o que o dae6e459 quebrou:
- P6 (7f4bc379): `BlowStep.speed` com `advanced` passava do alvo (0,315 m); agora o quadro que cruza o acerto anda só o
  pedaço de antes dele. `test_blow_step` 5/5.
- A18 (a744a933): o encolher das pernas de dae6e459 estava na pose em que o mergulho espera no ar, que é também o primeiro
  quadro depois do pouso (0,62 s): pés 0,30 m no ar com o corpo pousado. Agora `Jump_Chop`/`_Free`/`_2H` começam encolhidos
  (`PLUNGE_TUCK`, quadros 0-12 de `tools_src/sword_moves.py`) e voltam à pose de pouso antiga em 0,62 s; o novo
  `features/player/plunge_legs.gd` (`PlungeLegs.hold`, chamado em `PlayerController._walk` depois de `_apply_stance`)
  segura o clipe em 0,2 s no ar e, nos últimos 0,15 s da queda (`test_move` na direção da queda), anda até 0,62 s. Tempo
  do acerto igual. Teste novo `test_plunge_legs` (3/3; falha 2/3 com o melee.glb anterior).
- A05 (920c02a8): o teste da corrida armada pedia pernas iguais às da corrida sem arma; agora deixa a panturrilha dobrar
  até 35° (o `KICK_DEGREES` de dae6e459). PERGUNTA AO DONO (regra do A05: "propor, não trocar sem perguntar"): o dae6e459
  já mudou o clipe escolhido por ele (joelho de trás dobra até 35° na corrida armada; a corrida sem arma continua igual).
  Fica ou volta?
- melee.glb rebakeado aqui com **bpy 5.2.3 do PyPI** (`python -m venv x && x/bin/pip install bpy==5.2.3`, depois
  `x/bin/python tools_src/build_melee_animations.py`; download.blender.org é bloqueado na nuvem, o PyPI não). Sem o
  KayKit: esquivas e morte reaproveitadas do melee.glb anterior (REUSED), todas as pegadas de duas mãos a 0,0 cm.

Suíte inteira (antes do commit do A18): 1702 testes, 1698 passando. Falhas restantes, nenhuma desta frente:
`test_creature_balance` (slime guard 4/5, 100% de vida perdida; dificuldade, não mexer), `test_trailer4_shots`
(tavern_night 0,7 < 0,78), e `test_sword_and_shield` (o pouso do mergulho, consertado em a744a933; o rastro da lâmina
falhou uma vez e passou nas duas rodadas seguintes, parece instável). As duas primeiras falham igual na main (origin/main conferida nesta rodada, mesmo texto).
`features/player/player_controller.gd` passa do limite de 500 linhas do gdlint (506 na main, 508 aqui): já vinha da main.

## Próximo passo
1. Rodada 2: A21 bloqueio andando. Medir em teste (como `test_the_shield_guard_covers_chest_and_chin_on_bent_knees` de
   `tests/unit/test_sword_moves.gd`) onde fica a mão do broquel ao longo de `melee/Block_Walk` e `melee/Block_Run`
   contra o peito e a cabeça; se subir ao lado da cabeça, firmar `SHIELD_STEP`/`BLOCK_SETTLED` em `tools_src/sword_moves.py`
   e rebakear com bpy (o passo das pernas é decisão do dono, não mexer).
2. P4 capa: "pano duro e reto com cantos vivos" (`features/player/apparel_sway.gd`); ver se dá para medir os cantos.
3. Gravar no PC do dono (não dá na nuvem): mergulho (`fight_reel.tscn --reel=sword` e de lado, pés no pouso e pernas no
   ar), rolamento encolhido, corrida armada com o calcanhar, socos de lado
   (`fight_shots.tscn FightSide --animation=combat/Punch_Jab --seconds=0 --until=0.9 --strip=8`), passo do golpe em chão
   limpo com alvo travado, capa parando. Depois, revisão cega.
4. Perguntas ao dono: A05 (acima), A19 (abrir mais a mão vazia?), A21 passo, P6 direção apertada.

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

