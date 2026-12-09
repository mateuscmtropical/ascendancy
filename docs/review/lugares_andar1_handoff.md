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

## Falta (ordem)
1. Testes novos (`test_wilds_places.gd`, `test_wilds_place_walls.gd`) e os antigos estendidos.
2. Rodar `tools_src/place_relief.gd` e anotar os números aqui.
3. Conferir visual (prints por Vulkan de software, se der), cena `--place=`.
4. Mapa com marcadores, gdformat/gdlint, suíte inteira, PR rascunho.
5. Falhas de teste da base listadas abaixo (bandos).

## Problemas em aberto
- Patamares: hoje a subida entre dois níveis é rampa lisa; o degrau de pedra pedido não existe.
- fps não medido (nuvem sem placa): rodar `fps-bench` no PC dentro da cidade grande.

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
