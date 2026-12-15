# Passagem de bastão: Movimento e mãos livres

Ramo: `anim/movimento-e-maos`. Este arquivo é a memória entre rotinas na nuvem (até 3 rodadas). Cada rodada LÊ este arquivo
primeiro, continua do ponto marcado e, ANTES de terminar, reescreve as seções "Estado" e "Próximo passo" e dá push.

## Itens desta frente
- A17 rolamento; A18 ataque do pulo; A19 mão livre; A20 socos (pés parados, sem gravação de lado); A21 pulo parado e bloqueio andando; A05 correr armado (clipe escolhido pelo dono: propor, não trocar sem perguntar); P4 capa; P6 passo por golpe 0,3 m
Texto completo de cada item (evidência, alvo, o que falta): `docs/auditoria/2026-12-09_comparacao.md`.

## Estado (15/12/2026 ~04h40 UTC, fim da rodada 3 de 3, a última na nuvem)
**Resumo para o dono.** A frente fechou o que dava para fazer sem tela. Todo item tem código; NADA foi visto em vídeo
depois de dae6e459 (14/12), nem das três rodadas na nuvem.

FEITO (código + teste headless, falta ver em vídeo):
- P6 passo por golpe 0,3 m exato (7f4bc379, `BlowStep`): só corte e pancada de escudo; soco e chute ficam com os pés
  plantados (com passo eles escorregariam).
- A05 corrida armada: o teste aceita o calcanhar subindo (920c02a8); o clipe é o do dae6e459.
- A18 mergulho: joelhos encolhidos no ar, pés embaixo no pouso (a744a933).
- A21 bloqueio andando/correndo: broquel parado na frente do peito (ca7ae431, a85dd6a9); medido 0,28 -> 0,016 m andando,
  0,43 -> 0,105 m correndo; o mesmo no escudo em duas mãos. Tronco da corrida de guarda de frente (tira 85% do giro).
- Teste instável do rastro (rodada 3, ccb2846c): o código do jogo estava certo. O teste segurava o botão de corte, e
  segurar vira o corte pesado pouco antes do acerto (o clipe recomeça); com o 1º quadro travado ~0,4 s sem tela, a
  checagem num instante só ora pegava um, ora outro. Agora o teste toca (aperta e solta) e olha todo quadro até o
  acerto; 8/8 execuções passaram (antes ~1 em 3 falhava).
- melee.glb rebakeado na nuvem com bpy 5.2.3 do PyPI (KayKit REUSED: esquivas e morte vêm do glb anterior).

NÃO FEITO (precisa do PC):
- P4 capa (barra arredondada, dobras) em `tools_src/build_apparel.py` (`cape`): exige Blender + `tools/vendor`.
- A19 mão livre aberta: é gosto (RELAXED_CURL 0,5 hoje).
- A20 meio passo no soco: pede clipe de soco novo com o pé da frente avançando (hoje pés plantados de propósito);
  animação = sessão principal no PC, com vídeo.
- A17 rolamento encolhido (dae6e459): só falta ver.

Receita do bake na nuvem: `python3 -m venv ../bpyenv && ../bpyenv/bin/pip install bpy==5.2.3`, depois
`../bpyenv/bin/python tools_src/build_melee_animations.py` (~70 s) e `--import` do Godot.
`features/player/player_controller.gd` continua passando de 500 linhas no gdlint (vem da main).

Suíte inteira da rodada 3 (depois de ccb2846c): 1706 testes, 1703 passando. Falham test_creature_balance (slime guard
4/5, dificuldade) e test_trailer4_shots (tavern_night 0,7 < 0,78), iguais na main, e test_wilds_scene
("player lands on the generated ground": erros de RID do renderizador falso no meio da suíte; sozinho passou 2 de 2;
fora desta frente). O rastro do corte de test_sword_and_shield não falha mais.

## Próximo passo (para o dono, no PC)
1. Gravar e fazer revisão cega: bloqueio parado, andando e correndo, de frente e dos lados
   (`fight_reel.tscn --reel=sword`); mergulho (pés no pouso, pernas no ar); rolamento encolhido; corrida armada com o
   calcanhar; socos de lado (`fight_shots.tscn FightSide --animation=combat/Punch_Jab --seconds=0 --until=0.9 --strip=8`);
   passo do golpe em chão limpo com alvo travado; capa parando.
2. P4 capa no Blender (`build_apparel.py`, `cape`), com print.
3. Perguntas ao dono:
   - A05: o dae6e459 dobra o joelho de trás até 35° na corrida armada. Fica ou volta?
   - A19: abrir mais a mão vazia (hoje meio fechada, de longe parece punho)?
   - A20: quer um soco novo com meio passo do pé da frente (clipe novo, feito no PC com vídeo)?
   - A21: o passo curto e agachado foi tirado a pedido seu. Agora o tronco da corrida de guarda fica de frente, sem o
     giro da passada. Aprova?
   - P6: a direção do passo segue o alvo travado; está apertada demais?
4. Antes de juntar na main: rodar a suíte no PC (o rastro do corte agora é firme) e conferir o melee.glb da nuvem
   contra um bake com o KayKit presente.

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

### Rodada 3 — 15/12/2026, 03:54 a ~04:45 UTC (nuvem, última)
- Commits: ccb2846c (teste do rastro do corte toca o botão em vez de segurar: causa da instabilidade), e este do bastão.
- Testes: test_sword_and_shield 13/13 em 8 de 8 execuções. Suíte inteira 1706/1703: creature_balance e
  trailer4_shots (iguais na main) e test_wilds_scene (RID do renderizador falso; sozinho 2/2 passou).
- A19/A20 olhados: o que falta é gosto ou clipe novo com vídeo; não mexi.
- Pela metade: nada. Frente encerrada na nuvem; o resto espera o PC e as respostas do dono.
