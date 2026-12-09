# Passagem: lugares do andar 1

STATUS: IN PROGRESS (rodada 1, 2026-12-09)

## Feito
- Base `origin/combate/duas-maos` juntada (até 3657677).
- Compila de novo. `WildsPlacePlan` (dispatch tipo -> gerador), geradores `WildsPlaceCamp`
  (acampamento e forte), `WildsPlacePost` (posto e posto tomado), `WildsPlaceVillage`,
  `WildsPlaceTown` (cidades por quarteirão), `WildsPlaceKit` (fogueira, tenda, bandeira, caixas),
  `WildsPlaceModels` e `WildsPlaceView` (MultiMesh por malha, alcance com sumiço, sombra só perto,
  caixas de colisão só com o pedaço sólido; lojas/catedral/casarão entram como modelo inteiro).
- Risco 2 resolvido: cada `WildsTerrain` mede os lugares numa cópia só dele da clareira
  (`_own_clearing`); a clareira do andar fica como veio (serve a outras sementes e threads).
- Risco 1: `OpenWorld` usa `streamer.terrain.clearing` (falta o teste).
- Risco 3: `built_rects()` inclui os miolos (falta conferir o limite do shader da relva de longe).
- Tirados `ROAD` e `sink.plant`.

- Testes novos verdes: `test_wilds_places.gd` (16) e `test_wilds_place_walls.gd` (11), com
  `tests/unit/wilds_place_probe.gd` de ajuda. `test_wilds*` inteiro: 331 testes, 330 passam (a
  falha é `test_wilds_chopping`, já da base, da rotina da espada). `test_floor_plan`: 6/6.
- Mundo fora dos lugares conferido igual ao de antes (alturas em 7 pontos e flora de 6 pedaços,
  com e sem os lugares; números travados em `test_the_world_away_from_places_is_the_one_from_before`).
- Palco de print `tests/shots/place_shots.tscn` (`--place=<nome|índice> --view=gate|inside|above|corner`).

## Números medidos (`godot --headless --path . -s tools_src/place_relief.gd`, semente padrão)
| Lugar | miolo | relevo natural | patamares | anel |
|---|---|---|---|---|
| Big city | 700 | -2..162 (164 m, pega a serra) | 3 (28 / 13 / 29) | 500 |
| Medium city | 450 | -6..36 (43) | 3 (28 / 18 / 2) | 101 |
| West village | 160 | 10..36 (25) | 2 | 40 |
| East village | 160 | -5..12 (18) | 2 | 44 |
| North post | 120 | -8..15 (22) | 2 | 40 |
| Middle post (tomado) | 120 | 2..11 (9) | 1 | 40 |
| East post | 120 | 24..36 (12) | 1 | 40 |
| 5 acampamentos | 73 | 5 a 20 | 1 (o de 1790,480: 2) | 40 |
| Forte | 224 | -6..3 (8) | 1 | 50 |

- Inclinação a mais que a natural no anel: até 0,43 (cidade grande); rampa entre patamares: 0,37
  (0,53 no acampamento do morro). Água e plantas no miolo: 0 em todos.
- Peças: cidade grande 2136 em 144 pedaços; média 952; vila 347; posto 84; acampamento 412
  (toras); forte 2572. Montar os 380 pedaços de todos os lugares: ~11 s sem tela.
- Rios: o que alcança o chão limpo de um lugar some inteiro (regra que já valia para a vila): de
  86 pontos com água numa grade de 240 m sobram 75.
- Alcances (`WildsPlaceParts`): casa inteira até 150 m, massa simples de 150 a 420 m, muro 460 m.
  O streamer só carrega 6 anéis de 64 m (~384 m): nada aparece além disso.

## Falta (ordem)
1. Prints (Vulkan por software) dos 6 tipos, olhar, guardar alguns em `docs/review/lugares/`.
2. Mapa com marcadores (`tools_src/world_map.gd` + `world_map_labels.py`).
3. Estender os testes antigos pedidos (clearing, grass, far_grass, near_detail, scars,
   spell_marks, fauna_spots, streamer) com casos em cima de um lugar.
4. Falhas de teste da base listadas abaixo (bandos).
5. gdformat/gdlint de tudo, suíte inteira, PR rascunho, `STATUS: DONE`.

## Problemas em aberto
- Patamares: a subida entre dois níveis é rampa lisa (até 28 graus); o degrau de pedra pedido não
  existe ainda. Casa não é posta em rampa; muro e cerca afundam para não abrir vão.
- A cidade grande corta 135 m de serra: fica num anfiteatro. Rever com o dono a posição dela.
- Som: a trilha de vila não toca nos lugares novos (o `Soundscape` segue com a clareira da vila).
- fps não medido (nuvem sem placa): rodar `fps-bench` no PC dentro da cidade grande. Lojas,
  catedral e casarão entram como modelo inteiro (centenas de malhas cada), só com alcance curto.
- Primeira vez que um modelo de casa aparece ele é carregado na thread principal (pode engasgar).

## Testes que já falham na base (combate/duas-maos @3657677)

Suíte inteira rodada no PC do dono: 1463 testes, 1450 passam, 13 falham. Estes são DESTA rotina
consertar: vêm dos bandos espalhados pelo mapa inteiro (features/mobs/creature_wild_sites.gd,
CreatureRings._sites ganhou ~1100 lugares). Decidir caso a caso se o código está errado ou se o
teste ficou velho (os testes falam dos anéis em volta da vila); consertar o código quando o
comportamento antigo deve continuar valendo perto da vila:

- test_bandit.gd `test_bandit_camps_wake_with_three_bandits_each`: 85 bandidos onde esperava 3.
- test_creature.gd `test_sites_sit_in_their_rings_and_a_dead_group_comes_back_later`: lugares a
  4-6 km quando o teste espera os anéis de 90-400 m.
- test_creature_tiers.gd `test_slime_groups_spawn_with_one_brute_leader_except_the_nearest_site`:
  243 grupos onde esperava 12, e grupos sem líder.
- test_creature_balance.gd `test_a_bandit_camp_brings_down_a_plain_sword_on_its_buckler`,
  `test_waiting_for_the_opening_beats_a_bandit_camp_with_real_effort`,
  `test_two_bandit_camps_bring_down_shield_and_dodge`: luta contra acampamento de bandidos.

As outras falhas (two_hand_grip, sword_and_shield, wilds_chopping, combat_state, quick_use_wheel,
vitals_hud) são da rotina da espada; não mexer.
