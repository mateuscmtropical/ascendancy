# Passagem: lugares do andar 1

STATUS: IN PROGRESS (rodada 1, 2026-12-09: falta o que está em "Falta")

## Feito
- Base `origin/combate/duas-maos` juntada (até 3657677). PR rascunho: #177.
- Chão: cada `WildsTerrain` mede os lugares numa cópia só dele da clareira (`_own_clearing`); a
  clareira do andar fica como veio (serve a outras sementes e threads). Miolo plano ou em 2-3
  patamares com rampa, anel que cresce com o desvio, terra batida, sem planta, pedra, relva nem rio.
- Peças por pedaço, na thread do pedaço: `WildsPlacePlan` (dispatch tipo -> gerador),
  `WildsPlaceCamp` (acampamento e forte de paliçada dupla), `WildsPlacePost` (posto e posto
  tomado), `WildsPlaceVillage`, `WildsPlaceTown` (quarteirões de 56 m indexados, largo, lojas;
  catedral e casarão na grande), `WildsPlaceKit`, `WildsPlaceWall`, `WildsPlaceSink`.
- Desenho: `WildsPlaceModels` + `WildsPlaceView` (MultiMesh por malha, alcance com sumiço, casa
  inteira até 150 m e massa simples dali em diante, sombra só nos anéis de perto, caixas de
  colisão só com o pedaço sólido; lojas, catedral e casarão entram como modelo inteiro). O muro
  de pedra usa a textura `M_GateStone` do portão (triplanar).
- `OpenWorld`: relva e miudezas leem a clareira do relevo (com os lugares); o som segue com a da vila.
- Tirados `ROAD` e `sink.plant`. `tools_src/place_relief.gd` refeito.
- Testes novos (35, verdes): `test_wilds_places.gd` (17), `test_wilds_place_walls.gd` (11),
  `test_wilds_places_world.gd` (8: streamer, cratera no chão achatado, relva e miudezas, rebanhos,
  bandos de bandido, clareira da vila igual, OpenWorld), com `tests/unit/wilds_place_probe.gd`.
- Mundo fora dos lugares conferido igual ao de antes (alturas em 7 pontos e flora de 6 pedaços,
  com e sem os lugares; números travados em `test_the_world_away_from_places_is_the_one_from_before`).
- Bandos da base consertados: `CreatureRings.ring_sites()` devolve só os anéis da vila; os testes
  de anel (`test_bandit`, `test_creature`, `test_creature_tiers`) passaram a usá-lo: os três
  arquivos verdes.
- Mapa com os lugares (`tools_src/world_map.gd` grava `places` no JSON, `world_map_labels.py`
  desenha miolo e chão limpo): `docs/review/lugares/mapa_andar1_lugares.jpg`.
- `CLAUDE.md` (parágrafo dos lugares) e skill `godot-run` (prints na nuvem) atualizados.

## Prints (Vulkan por software, palco leve `tests/shots/place_shots.tscn`), em `docs/review/lugares/`
`cidade_grande_rua.jpg`, `cidade_grande_portao.jpg`, `cidade_grande_largo.jpg`,
`cidade_media_cima.jpg`, `vila_largo.jpg`, `posto_portao.jpg`, `posto_tomado.jpg`,
`acampamento_dentro.jpg`, `acampamento_portao.jpg`, `forte_portao.jpg`, `forte_patio.jpg`.
Olhados um a um. Comando (um por vez, ~40 s; matar pelo PID depois do `SHOT`, ver `godot-run`):
`VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1920x1080x24" godot --path .
--audio-driver Dummy --resolution 1920x1080 res://tests/shots/place_shots.tscn --
--place="big city" --view=street --rings=4 --shot-out=<saida.png>`.
O palco não tem relva alta, bichos nem o céu do jogo: serve para ver forma e posição, não o clima.

## Números medidos (`godot --headless --path . -s tools_src/place_relief.gd`, semente padrão)
| Lugar | miolo | relevo natural | patamares | rampa | anel |
|---|---|---|---|---|---|
| Big city | 700 | -2..162 (164 m, pega a serra) | 3 (28 / 13 / 29) | 48 | 500 |
| Medium city | 450 | -6..36 (43) | 3 (28 / 18 / 2) | 48 | 101 |
| West village | 160 | 10..36 (25) | 2 | 29 | 40 |
| East village | 160 | -5..12 (18) | 2 | 28 | 44 |
| North post | 120 | -8..15 (22) | 2 | 25 | 40 |
| Middle post (tomado) | 120 | 2..11 (9) | 1 | - | 40 |
| East post | 120 | 24..36 (12) | 1 | - | 40 |
| 5 acampamentos | 73 | 5 a 20 | 1 (o de 1790,480: 2) | 22 | 40 |
| Forte | 224 | -6..3 (8) | 1 | - | 50 |

- Inclinação a mais que a natural no anel: até 0,43 (cidade grande); rampa entre patamares: 0,50
  (27 graus; 0,53 no acampamento do morro). Água e plantas no miolo: 0 em todos.
- Peças (antes do ajuste da grade das cidades): cidade grande ~2100 em 144 pedaços; média ~950;
  vila ~350; posto 84; acampamento 412 (toras); forte ~2600. Montar os 380 pedaços de todos os
  lugares: ~11 s sem tela.
- Rios: o que alcança o chão limpo de um lugar some inteiro (regra que já valia para a vila): de
  86 pontos com água numa grade de 240 m sobram 75.
- Alcances (`WildsPlaceParts`): casa inteira até 150 m, massa simples de 150 a 420 m, muro 460 m,
  paliçada e torres 380 m, tendas 300 m. O streamer só carrega 6 anéis de 64 m (~384 m): nada
  aparece além disso.

## Falta (ordem)
1. Patamares: degrau de pedra curto (muro de arrimo) no lugar da rampa lisa, com rampa só onde
   passa rua. Hoje a subida é rampa de até 27 graus e nenhuma casa é posta nela (a cidade média
   fica com duas faixas vazias de ~48 m).
2. Casarão: o modelo `casarao.gltf` é só fachada e telhado (os salões são modelos à parte); de
   perto ele aparece aberto. Pôr as cascas `shop_<salão>.gltf` dos cinco salões ou trocar por
   outra peça.
3. Estender dentro dos arquivos antigos pedidos (hoje os casos em cima de um lugar estão em
   `test_wilds_places_world.gd`): `test_wilds_far_grass`, `test_wilds_near_detail`,
   `test_wilds_spell_marks`, `test_wilds_roads`, `test_wilds_river_flow`.
4. `test_creature_balance` (3 lutas contra acampamento de bandidos): não usam os lugares de
   bando; ver se seguem falhando e de quem são.
5. Rodar `fps-bench` no PC dentro da cidade grande; conferir no jogo de verdade (clima, relva).
6. Marcar `STATUS: DONE` quando 1 e 2 fecharem e a suíte inteira estiver anotada aqui.

## Problemas em aberto
- A cidade grande corta 135 m de serra: fica num anfiteatro. Rever com o dono a posição dela.
- Som: a trilha de vila não toca nos lugares novos (o `Soundscape` segue com a clareira da vila).
- Cratera abre no miolo como em qualquer chão; as peças não descem com ela nem quebram.
- Lojas, catedral e casarão entram como modelo inteiro (centenas de malhas cada), com alcance
  curto; a primeira vez que um modelo de casa aparece ele é carregado na thread principal.
- Sem zona segura (`TownZone`) nem moradores nas cidades e vilas novas; sem ruas nem chefes
  (fora do pedido desta entrega).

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

## Vila nova (20/12, ramo mundo/cidades-vivas)

O dono achou as cidades "ridículas". O plano do conjunto está em `cidades_plano.md`; a vila já está no
padrão novo e substitui o que este documento diz dela:
- `WildsVillagePlan` desenha a planta uma vez por vila (ruas, lotes, quintais), `WildsVillageDressing` e
  `WildsVillageYards` enchem, `WildsPlaceLayout` guarda e responde se cabe. O pedaço só copia o que cai nele.
- Rua é pintada pelo shader do chão: `WildsPlaceStreets` vira grade (`WildsRoadMap`), que vai nos globais
  `place_map` e `place_rect`. O chão entre as casas é gramado; terra batida só no rodapé delas.
- Massa de longe para todos os lugares: `WildsPlaceModels.far_mesh_of`, do próprio modelo, com a cor no
  vértice. A caixa branca acabou. A mesma malha faz a sombra das casas de perto.
- `GENERATOR_VERSION` 8. Cidade grande, média e postos ainda são os antigos, só com a massa nova.
- Falta refazer a imagem do mapa do jogador: as vilas mudaram de forma.
