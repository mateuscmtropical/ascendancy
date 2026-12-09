# Passagem: espada a duas mãos

STATUS: IN PROGRESS (etapa 1 de 5 feita; próxima rodada começa na etapa 2)

## Ambiente na nuvem (refazer a cada rodada, ~3 min)

- `download.blender.org` é bloqueado pela política de rede. Blender = módulo `bpy==5.2.3` do PyPI:
  `uv venv /opt/tools/bpyenv --python 3.13 && uv pip install --python /opt/tools/bpyenv/bin/python
  bpy==5.2.3 numpy pillow`; rodar os geradores com `python tools_src/build_melee_animations.py
  [-- --review <pasta> clipes]` (eles leem `sys.argv` depois do `--`). O render de conferência
  (workbench) precisa de `apt-get update && apt-get install -y libegl1 libegl-mesa0`.
- Godot: zip do GitHub funciona. `--headless --import` uma vez (~3 min) e de novo depois de cada
  bake do `melee.glb` (~20 s).
- Bake completo do melee.glb: ~10 s. Sem o pacote KayKit, esquivas e morte são reaproveitadas
  do melee.glb anterior (mensagem `REUSED`).

## Feito

### Etapa 0/1: lâmina invertida nos golpes 2 e 3 (commit "Sword stays upright in the hand...")

Causa medida (o bake agora imprime `WRIST <clipe>`: quanto a lâmina vai ao longo do antebraço e
o maior giro da mão entre duas amostras):
- `Slash_Horizontal`, `Chop` e `Jump_Chop` chegavam a -0,87 (lâmina dobrada de volta para o
  cotovelo, espada de cabeça para baixo) e a mão girava 90 a 115 graus em meio quadro.
- Duas origens: (a) poses da continuação chaveadas com a lâmina para trás no espaço do peito, sem
  contar a inclinação do tronco (`CUT2_THROUGH/HOLD`, `CUT3_THROUGH/HOLD`); (b) no rig, a lâmina
  cruzando a linha do antebraço pulava de um lado do limite do pulso para o outro.
- Correção no rig (`tools_src/sword_rig.py`, só nos clipes `cut`): o cotovelo gira em volta da
  linha ombro-pulso (`elbow_swing`, até 50 graus, 8 por amostra, contínuo), a lâmina não dobra
  para o cotovelo mais que 30 graus além do esquadro (`CUT_FOLD_DEGREES`) e gira em volta do
  antebraço no máximo 45 graus por amostra (`twist_limited`).
- Correção nas poses (`tools_src/sword_moves.py`): continuação dos golpes 2 e 3 com a lâmina
  seguindo o braço; chave de atraso da lâmina (`CUT2_LEAD`, `CUT3_LAG`) para a mão chegar ao pico
  depois do tronco (o teste Disney passava antes por causa do giro falso).
- Depois: pior dobra -0,22; maior giro 69 graus por amostra (corte de verdade).
- Teste novo `tests/unit/test_blade_grip.gd` (falha com o melee.glb antigo: conferido) e apoio
  `tests/unit/melee_poser.gd` (`MeleePoser`: posa clipe, mede mãos e lâmina; usar nos testes das
  próximas etapas).
- Verdes: test_blade_grip, test_sword_moves (15), test_disney_motion (3), test_melee_clips,
  test_unarmed_fighter, test_sword_reach, test_wilds_chopping. Suíte inteira ainda NÃO rodada.
- Quadros: `docs/review/duas_maos/etapa1_*_antes.jpg` e `*_depois.jpg` (de trás e de lado).

## Próximo (na ordem do plano do brief)

2. Uma mão sem escudo: clipes `_Free`, tabelas em `features/player/weapon_poses.gd`, sufixo da
   pegada atualizado em toda troca. Ideia para o rig: canal do braço esquerdo opcional; sem ele o
   braço esquerdo e os dedos vêm do clipe da biblioteca (`swinging=("l", ...)` já faz isso nos
   clipes carregados: basta `SWINGING_ARMS` com "l" e os dedos da biblioteca em vez do punho).
3. Transições suaves (Draw/Sheathe com ease, variantes de mão livre, 1H<->2H).
4. Conjunto de duas mãos (pulso esquerdo derivado da mão direita pelo cabo; combo de 3 golpes).
5. CLAUDE.md, limpeza, STATUS: DONE. PR rascunho já aberto: #178 (não abrir outro).

## Problemas em aberto

- test_two_hand_grip `test_the_left_hand_reaches_the_hilt` segue falhando (0,83 m): some na etapa 4.
- test_sword_and_shield `test_unequipping_a_drawn_sword_sheathes_the_hand` (array tipado com
  instância solta, em `WeaponHands._held`): consertar na etapa 2, quando mexer no arquivo.
- test_bandit tem 1 falha ([85] != [3]) que é da rotina dos lugares.
- Slash_Diagonal e Slash_Windup mudaram só no detalhe (giro máximo 51 -> 54 graus); nomes iguais.

## Testes que já falham na base (combate/duas-maos @3657677)

Suíte inteira rodada no PC do dono: 1463 testes, 1450 passam, 13 falham. Estes são DESTA rotina
consertar (área do jogador), com a causa de verdade, sem afrouxar o teste à toa:

- test_two_hand_grip.gd `test_the_left_hand_reaches_the_hilt`: mãos a 0,87 m (limite 0,25). O
  IK provisório não alcança; some ou se corrige com os clipes 2H.
- test_sword_and_shield.gd `test_unequipping_a_drawn_sword_sheathes_the_hand`: erro
  `Condition "!_p->typed.validate(value, "set")"` (array tipado recebendo valor errado).
- test_wilds_chopping.gd `test_a_sword_slash_marks_the_impact_as_edged_and_a_punch_does_not`.
- test_combat_state.gd `test_killing_the_hunter_ends_the_fight_at_once`: "Trying to assign invalid
  previously freed instance" (provável trava de mira nova: TargetLock._lose_target).
- test_quick_use_wheel.gd `test_pointing_picks_the_slice_on_that_side`: "Out of bounds get index
  '1' (on base: 'Array[StringName]')" (refatoração para RadialDial).
- test_vitals_hud.gd `test_the_stamina_ring_shows_only_while_spent`: anel de estamina não aparece
  quando gasta.

As falhas de bichos/bandidos (test_bandit, test_creature, test_creature_tiers,
test_creature_balance) são da rotina dos lugares; não mexer.
