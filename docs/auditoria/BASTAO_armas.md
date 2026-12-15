# Passagem de bastão: Animação de armas

Ramo: `combate/saque-guarda`. Este arquivo é a memória entre rotinas na nuvem (até 3 rodadas). Cada rodada LÊ este arquivo
primeiro, continua do ponto marcado e, ANTES de terminar, reescreve as seções "Estado" e "Próximo passo" e dá push.

## Itens desta frente
- P11 saque e guarda; P1 escudo como no Elden Ring; P2 espada guardada não atravessa a perna; P5 duas mãos; P7–P10 pulso, braço do escudo, segurar ataque, atacar com guarda; A01, A02 combos; A16 duas mãos correndo; rastro do corte fino
Texto completo de cada item (evidência, alvo, o que falta): `docs/auditoria/2026-12-09_comparacao.md`.

## Estado (15/12/2026 ~04:20 UTC, fim da rodada 3 — ÚLTIMA rodada na nuvem)
A frente na nuvem ACABOU. Tudo o que dava para medir sem tela foi feito; o resto é gravar/revisar no PC e decidir.

### Resumo para o dono
FEITO nas 3 rodadas (medido com cápsulas por osso a 60 quadros/s, sem vídeo):
1. Guardar a espada: os antebraços passam por fora da bainha (eram 4 cm dentro) — rodada 1, `test_scabbard_clearance`.
2. Sacar/guardar freando da corrida: o braço parte da pose daquele instante em vez de seguir o balanço por baixo
   (5,1 → 1,4 cm na bainha) — rodada 2, `UpperBodyOverlay.play(..., from_still_body)`.
3. Correndo armado o joelho direito entrava no broquel 7,3 cm (corrida rápida) e 7,1 (trote); o broquel do passo foi
   6 cm para fora e 6 para cima (`sword_moves.CARRY`/`CARRY_BOB`, número do Claude, dono não escolheu) → 1,3 / 1,4 cm.
   Erguer a defesa correndo (`_show_guard`) não varre o broquel pelo corpo: o pior quadro é o primeiro, ainda no passo,
   e em 0,1 s ele sai. Rodada 3, `test_shield_guard_clearance` (falha com 7,3 cm sem a pose nova). `melee.glb` reassado.
   Efeito colateral: no começo da rolagem e da queda armadas (partem dessa pose) o punho esquerdo dobra 61° (era 42°);
   abrir a face do broquel para fora devolvia o pulso (55°) mas o aro voltava ao joelho (2,9 cm), então ficou assim.

FALTA GRAVAR E REVISÃO CEGA NO PC (cenas prontas: `tests/shots/measure_scabbard.tscn`, `fight_reel.tscn --reel=sword`):
- Correr/trotar armado com o broquel na posição nova (ver se não parece erguido demais/aberto demais) e o pulso esquerdo
  no começo da rolagem armada.
- Sacar e guardar freando de andar/trote/corrida rápida (o braço parado no começo não pode parecer travado).
- Achados antigos da revisão cega de 13/12 sem prova: pernas/cabeça (knee_dip), escudo e espada sobrepostos no peito,
  "braço contorcido atrás da cabeça", "mão na cintura", legendas trocadas na gravação.
- P5, P7–P10, A16 e rastro fino: o relatório diz FEITO em parte; o que falta é só vídeo/revisão.

PERGUNTAS AO DONO (não mexi):
1. P2: andando (Ctrl) desarmado o antebraço esquerdo atravessa a bainha 3,9 cm por passada (trotando 1,4). Afastar o
   balanço do braço esquerdo ou mudar a bainha de lugar?
2. Saque 1,0 s / guarda 0,93 s contra ~0,4–0,5 s no Elden Ring: encurtar?
3. A01/A02: passo por golpe e início de 350–400 ms (mudam alcance e ritmo da luta).
4. A posição nova do broquel no passo armado (item 3 acima) serve?

## Próximo passo
Nenhum na nuvem. No PC: gravar os itens acima, revisão cega, e as respostas do dono às 4 perguntas. Se uma próxima
rotina for criada, ela só deve escrever uma linha no registro e terminar até o dono responder.
Ferramentas na nuvem (para referência): Godot do GitHub (import ~5–10 min); gdtoolkit do pip é 4.8 (o projeto usa
4.5); Blender: `pip install bpy==5.2.3` num venv e `python tools_src/build_melee_animations.py` (~1 min, KayKit
reaproveitado do melee.glb anterior, REUSED).

## Registro das rodadas
(cada rodada acrescenta 1 bloco: data/hora UTC, commits, testes rodados com resultado, o que ficou pela metade)

### Rodada 1 — 15/12/2026, 00:12–00:45 UTC (nuvem)
- Commits: 748a8bf6 (reassar melee.glb + test_weapon_hand_over), 0c09c6de (teste do rastro clica), f9bf83b7 (guarda sem
  antebraço na bainha + test_scabbard_clearance + measure_scabbard), 7ff5a822 (medida com andar e punho/cabo), e o deste
  bastão.
- Testes (headless, GUT): test_weapon_hand_over 2/2, test_scabbard_clearance 1/1, test_weapon_poses 15/15,
  test_sword_and_shield 13/13, test_shield_grips 5/5, test_draw_attack 4/4, test_sword_moves 15/15, test_weapon_swap 2/2,
  test_guard_blow 2/2, test_fighter_moves 10/10. Suíte inteira não rodada.
- Pela metade: nada aberto no código; (a) do Estado é o próximo.


### Rodada 2 — 15/12/2026, 02:02–02:25 UTC (nuvem)
- Commits: 2115f647 (saque/guarda partem dos braços parados; UpperBodyOverlay from_still_body; teste novo),
  da14851d (teste parametrizado andar/trote/corrida × saque/guarda), e o deste bastão.
- Testes (headless, GUT): test_scabbard_clearance 2/2 (8 asserts), test_weapon_hand_over 2/2, test_draw_attack 4/4,
  test_weapon_swap 2/2, test_sword_and_shield 13/13, test_shield_grips 5/5, test_shield_holds 5/5,
  test_weapon_poses 15/15, test_guard_blow 2/2, test_spell_caster 4/4, test_quick_use_wheel 16/16,
  test_two_hand_weapons 8/8, test_starter_weapons 3/3, test_weapon_movesets 9/9. Suíte inteira não rodada.
- Pela metade: nada aberto no código.

### Rodada 3 — 15/12/2026, 03:52–04:20 UTC (nuvem)
- Commits: 6cdc6688 (broquel do passo armado fora do joelho; melee.glb reassado; test_shield_guard_clearance), e o
  deste bastão (com a linha do P8 no relatório).
- Testes (headless, GUT): test_shield_guard_clearance 1/1 (6 asserts; sprint 1,3 / trote 1,4 / andar -7,8 cm),
  test_scabbard_clearance 2/2, test_weapon_hand_over 2/2, test_sword_moves 15/15, test_weapon_poses 15/15,
  test_sword_and_shield 13/13, test_shield_grips 5/5, test_shield_holds 5/5, test_draw_attack 4/4,
  test_weapon_swap 2/2, test_guard_blow 2/2, test_shield_arc 2/2, test_two_hand_weapons 8/8, test_fighter_moves 10/10,
  test_weapon_movesets 9/9. Suíte inteira não rodada.
- Pela metade: nada no código. Frente na nuvem encerrada.
