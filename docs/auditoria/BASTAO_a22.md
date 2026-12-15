# Passagem de bastão: Armas pesadas em duas mãos

Ramo: `anim/armas-duas-maos`. Este arquivo é a memória entre rotinas na nuvem (até 3 rodadas). Cada rodada LÊ este arquivo
primeiro, continua do ponto marcado e, ANTES de terminar, reescreve as seções "Estado" e "Próximo passo" e dá push.

## Itens desta frente
- A22 clava, machado, maça e adaga em duas mãos (corpo igual ao da espada, cabo curto, segunda mão)
Texto completo de cada item (evidência, alvo, o que falta): `docs/auditoria/2026-12-09_comparacao.md`.

## Estado (15/12/2026 ~00:45 UTC, fim da rodada 1)
- FEITO (70cca9af): clava, machado e maça com cabo longo; `grip_off` fica `HILT_SPACING` (8,75 cm) ABAIXO de `grip_main`,
  onde todo clipe `melee/*_2H` já põe a palma esquerda (como nas espadas). O cabo cresceu para baixo da mão o mesmo tanto
  que a mão subiu: da mão à cabeça (blade_base/blade_tip, alcance) nada mudou. Mão de baixo a 8,5 cm do pomo (clava) e
  7 cm do pé (machado, maça): "número do Claude, dono não escolheu". Com isso `TwoHandGrip.needs_correction` é falso para
  as três: o braço segue o clipe e o `LeftArmGrip` só liga na adaga. Medido: palma < 3 cm do cabo em todos os clipes de
  duas mãos (Sword_Idle_2H, Idle_Armed_2H, passos, pulo, rolagem, Great_*), alinhamento > 0,98.
- Geradores: `build_starter_weapons.py` e `build_more_weapons.py` aceitam `-- nome...` (refaz só os pedidos).
- Testes (depois da decisão da adaga): test_two_hand_weapons + test_heavy_two_hand 20/20; a falha antiga da adaga na
  estocada longa sumiu porque a adaga não tem mais golpes de duas mãos. Antes: test_two_hand_clips, test_starter_weapons, test_heavy_two_hand, test_two_hand_grip, test_weapon_poses, test_equipment,
  test_weapon_movesets, test_weapon_swap, test_shield_grips: 71/71.
- Ferramentas na nuvem (descoberto nesta rodada): download.blender.org é BLOQUEADO pela rede, mas o Blender como módulo
  Python funciona: `python3 -m venv ~/gd/bpyenv && ~/gd/bpyenv/bin/pip install bpy==5.2.3 numpy` (Python 3.13). Rodar um
  gerador: script de 4 linhas que faz `import bpy`, põe `sys.argv = [script, "--", nomes...]` e `runpy.run_path(script,
  run_name="__main__")` (o `import bpy` antes é obrigatório, senão falta `bmesh`). Refazer as 4 armas iniciais deu .glb
  idênticos byte a byte. `build_melee_animations.py` roda em ~1,5 min (REUSED das esquivas/morte, GRIP 0,0 cm em todos),
  mas o .glb NÃO sai idêntico ao do repositório (md5 diferente; não investiguei; desfeito). Render de conferência: Cycles
  CPU funciona, Workbench/EEVEE não (sem EGL).
- Visual: conferido só numa folha do Blender (Cycles) com as pegadas marcadas; falta print/vídeo no jogo e revisão cega no PC
  (`fight_reel.tscn --reel=sword` ou a gravação f_weapons_2h com clava, machado e maça em duas mãos).

## Decisões do dono
- 15/12: o dono disse "pode decidir e só me avise depois". Decidido pelo Claude: (1) a adaga NÃO entra em duas mãos (a
  tecla não faz nada; `ItemCatalog.allows_two_hands`, campo `one_hand_only` no catálogo; `WeaponHands._set_grip` e
  `_place_weapons` filtram), como o relatório recomendava; (2) o cabo fica como está (8,5 cm/7 cm embaixo, 8,75 cm entre
  as mãos), a conferir no print do PC. Sem nenhuma arma do jogo usando o `LeftArmGrip` agora: os testes dele ligam o
  modificador à força na adaga (`_player_with_forced_grip` em test_two_hand_weapons) e ele fica pronto para arma futura.

## Próximo passo
1. `tools_src/heavy_holds.py`: posturas pesadas no ombro para clava/machado/maça (clipes `melee/*_Heavy_2H` listados em
   `features/player/weapon_styles.gd`, `HEAVY_STANCE_CLIPS`/`HEAVY_MOVE_CLIPS`; `WeaponStyles` já cai no clipe padrão
   enquanto eles não existem). Golpes pesados com os MESMOS tempos de `FighterMoves`/`UnarmedFighter.*_SECONDS_BY_MOVE`
   (mudar tempo é balanceamento: pergunta ao dono). Mãos no rig com o mesmo `HILT_SPACING` (as três armas agora casam com
   ele), assar com `build_melee_animations.py` pelo bpy (ver acima) e conferir `GRIP` ≤ 2 cm. Antes de commitar um
   `melee.glb` novo, entender por que o bake daqui difere do repositório (comparar a lista de clipes e os tempos).
2. Cena de foto/vídeo para o PC: a gravação f_weapons_2h (relatório A22) com as armas novas.

## Registro das rodadas
(cada rodada acrescenta 1 bloco: data/hora UTC, commits, testes rodados com resultado, o que ficou pela metade)

### Rodada 1 — 15/12/2026 00:22–00:50 UTC (rotina na nuvem)
- 70cca9af A22: cabo longo em clava, machado e maça, grip_off 8,75 cm abaixo da mão direita (mesmo alcance); geradores
  com `-- nome...`; testes novos `test_the_clip_alone_closes_the_left_palm_on_the_heavy_grips` e as três armas no
  `test_the_swords_have_their_second_grip_where_the_clips_put_the_left_hand` (ambos falham com os .glb antigos).
- Testes: test_two_hand_weapons 11/12 (falha antiga da adaga, pergunta 1); 9 outros arquivos de arma 71/71.
- Pela metade: nada. heavy_holds.py não começado.
- Mesmo dia, depois: dono mandou decidir; adaga só numa mão (commit seguinte), teste `test_the_dagger_stays_in_one_hand`
  (falha sem a correção). Testes: 11 arquivos de arma, todos verdes.
