# Passagem de bastão: Armas pesadas em duas mãos

Ramo: `anim/armas-duas-maos`. Este arquivo é a memória entre rotinas na nuvem (até 3 rodadas). Cada rodada LÊ este arquivo
primeiro, continua do ponto marcado e, ANTES de terminar, reescreve as seções "Estado" e "Próximo passo" e dá push.

## Itens desta frente
- A22 clava, machado, maça e adaga em duas mãos (corpo igual ao da espada, cabo curto, segunda mão)
Texto completo de cada item (evidência, alvo, o que falta): `docs/auditoria/2026-12-09_comparacao.md`.

## Estado (15/12/2026 ~05:00 UTC, fim da rodada 3 — ÚLTIMA rodada na nuvem)
### Resumo para o dono
- FEITO (rodadas 1–3, tudo no ramo `anim/armas-duas-maos`, sem PR):
  - Clava, machado e maça têm cabo longo e a segunda mão 8,75 cm abaixo da primeira (70cca9af).
  - Adaga fica só numa mão: a tecla de duas mãos não faz nada nela (ffc7a8c8; decisão tomada pelo Claude como o dono
    autorizou).
  - Postura e golpes próprios em duas mãos para as três (`tools_src/heavy_holds.py`, 14 clipes `*_Heavy_2H`): arma
    apoiada no ombro direito, golpe sai de lá, no acerto o tronco vai 6° à frente e o quadril desce 4 cm. Os golpes têm
    os mesmos quadros dos de espada de duas mãos (tempo de luta intacto). `melee.glb` reassado (f82f3290).
  - Rodada 3: teste no jogador de verdade (`tests/unit/test_heavy_in_game.gd`): em duas mãos o `WeaponHands` escolhe os
    7 clipes de postura pesados (guarda, descanso, andar, correr, sprint, pulo, pouso) e o `UnarmedFighter` os 7 golpes
    pesados; trocar para espada longa volta aos clipes de espada, trocar para maça volta aos pesados (e à pegada de uma
    mão até apertar de novo), guardar volta ao passo sem arma.
  - Costura do combo medida (salto das mãos entre o instante em que o golpe aceita o próximo e o começo do seguinte):
    Diagonal→Sweep 0,0 cm, Sweep→Overhead 0,0 cm, Smash→Sweep 39,5 cm. A espada (`Great_*`) já salta 38,7 cm no mesmo
    par Smash→Sweep: é o combo SMASH (maça) que começa num golpe de cima e segue num corte que parte da pose final do
    Diagonal. Não mexi (seria animar uma ponte nova ou mudar a ordem do combo; ver pergunta 2). O teste trava que o
    pesado não salta mais que a espada + 5 cm (número do Claude).
  - Ângulo do cabo medido no clipe: guarda 38°, descanso e andar 57–58° acima da horizontal (a rodada 2 escreveu
    "uns 30°": era o alvo, o resultado é mais em pé). Nos prints por software (FightFront, FightBehind, FightSide,
    FightThree, só eu conferi) o cabo passa rente à orelha direita e atrás da cabeça, sem atravessar.
  - Prints em tira: com `--camera` a câmera nomeada cobria a câmera da fila (por isso a tira saía cortada na rodada 2).
    Sem câmera sai certo; doc em `fight_shots.gd` e CLAUDE.md.
- FALTA no PC: vídeo no jogo (f_weapons_2h com clava, machado e maça, apertando duas mãos depois de cada troca) e
  revisão cega; o print por OpenGL no Xvfb não vale como prova final. Prints para o dono não foram para Downloads (não
  há PC aqui); refazer com `bash tools_src/shot.sh res://tests/shots/fight_shots.tscn <saida.png> "" --weapon=machado
  --animation=melee/Heavy_Smash_2H --seconds=0 --until=1.0 --strip=6`.
- Perguntas ao dono:
  1. O cabo no descanso a ~57° (quase em pé, junto da orelha) está bom, ou quer mais deitado no ombro (tipo 30–40°, como
     a guarda)? Ajuste em `heavy_holds.py` (`REST_HEAVY`/`CARRY_HEAVY`) e reassar (~3 min).
  2. Salto de ~40 cm no combo da maça (Smash→Sweep, igual ao da espada): aceitar, animar uma ponte, ou trocar a ordem do
     combo SMASH? A ordem mexe no jogo (é decisão sua).
  3. Os números do Claude (6° de tronco, 4 cm de quadril no acerto, 5 cm de folga da costura) ficam?

## Decisões do dono
- 15/12: o dono disse "pode decidir e só me avise depois". Decidido pelo Claude: (1) a adaga NÃO entra em duas mãos (a
  tecla não faz nada; `ItemCatalog.allows_two_hands`, campo `one_hand_only` no catálogo; `WeaponHands._set_grip` e
  `_place_weapons` filtram), como o relatório recomendava; (2) o cabo fica como está (8,5 cm/7 cm embaixo, 8,75 cm entre
  as mãos), a conferir no print do PC. Sem nenhuma arma do jogo usando o `LeftArmGrip` agora: os testes dele ligam o
  modificador à força na adaga (`_player_with_forced_grip` em test_two_hand_weapons) e ele fica pronto para arma futura.

## Próximo passo
1. Frente encerrada na nuvem. No PC: gravar f_weapons_2h e fazer a revisão cega; responder as 3 perguntas acima.
2. Se o dono pedir o cabo mais deitado: `heavy_holds.py` + reassar `melee.glb` (bpy 5.2.3 ou Blender 5.2 do PC) e
   rodar `test_heavy_clips` e `test_heavy_in_game`.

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

### Rodada 2 — 15/12/2026 02:12–02:45 UTC (rotina na nuvem)
- f82f3290 A22: clipes pesados no ombro (`heavy_holds.py`, 14 clipes, melee.glb reassado, `test_heavy_clips`).
- f8e3525e A22: `fight_shots` segura clava, machado e maça na pegada do jogo.
- f98defd3 teste do rastro toca o ataque em vez de segurar (frágil pelo tempo, não regressão).
- Testes (headless, .glb novo): test_heavy_clips 4/4 (parametrizados), test_heavy_two_hand 7, test_two_hand_clips 9,
  test_two_hand_weapons 13, test_starter_weapons 3, test_two_hand_grip 4, test_weapon_poses 15, test_equipment 17,
  test_weapon_movesets 9, test_weapon_swap 2, test_shield_grips 5, test_sword_moves 15, test_shield_holds 5,
  test_fighter_moves 10, test_blade_edge 1, test_blade_grip 2, test_disney_motion 3, test_melee_clips 1,
  test_sword_and_shield 13: todos verdes.
- Suíte inteira (-gdir tests/unit, teto de 25 min, parou em test_wilds_hull_forge sem chegar ao fim): 2 falhas, nenhuma
  de animação: test_creature_balance `shield_and_dodge... slime group` ("slime guard 4/5 caiu em 42.8 s", IGUAL com o
  melee.glb antigo, conferido; é balanceamento, pergunta de outra frente) e um teste de horário da taverna
  ("tavern_night goes back in the day", 0,7 < 0,78). Rodar a suíte em pedaços na próxima rodada.

### Rodada 3 — 15/12/2026 04:02–05:00 UTC (rotina na nuvem, última)
- ecaa5a5b + seguinte: `test_heavy_in_game.gd` (clipes pesados em toda troca no jogador; costura do combo medida).
- Commit da tira: sem `--camera` na tira (doc em fight_shots.gd e CLAUDE.md).
- Status do A22 no relatório atualizado com o medido.
- Testes headless (Godot 4.7.2 Linux): test_heavy_in_game 3/3, test_heavy_clips 4, test_heavy_two_hand 7,
  test_two_hand_clips 9, test_two_hand_weapons 13, test_two_hand_grip 4, test_weapon_poses 15, test_weapon_movesets 9,
  test_weapon_swap 2, test_equipment 17, test_sword_and_shield 13, test_fighter_moves 10, test_sword_moves 15: todos
  verdes. Suíte inteira não rodada nesta rodada (na rodada 2 as 2 falhas eram de outras frentes).
- Pela metade: nada.

