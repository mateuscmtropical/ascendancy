# Cavaleiro (boss_2): continuação na nuvem

Ramo `chefe/cavaleiro-fases`. Itens P44, P48, P49 e P57 de `docs/auditoria/2026-12-09_comparacao.md`. Desenho da luta: `docs/review/chefes_e_masmorras.md`.

## Estado (22/12, 00:50 UTC): pronto para PR, falta o dono ouvir os sons e ver a luta

- Três fases, 17 golpes, clipes da espada refeitos, ligações de pose exata, berserk, barra de três linhas (sobe com ele no salto).
- origin/main até o PR #220 está no ramo.
- Sons: 44 wavs, todos com `.import` no git. As adagas mudaram nesta rodada (abaixo). **Ninguém ouviu nada disso**: só medido.
- Estocada longa: o antebraço esquerdo não entra mais na barriga.
- Suíte de 22/12, um processo por arquivo, 3 por vez: **2170 testes, 2167 passaram, 3 falharam**. As três são o mesmo erro do Godot sem tela (textura ou malha nula no motor, em lugar sorteado) e passaram 3 de 3 vezes sozinhas. A `test_post_garrison` caiu igual na main (1 de 3). Lista por arquivo no fim.
- `gdformat` e `gdlint` limpos nos 26 arquivos .gd do ramo. Os 5 avisos do `gdlint` e os 2 do `gdformat` em `tests/unit` são de arquivos que o ramo não toca.

### Sons das adagas

Semelhança média entre as variações (1 = igual, `likeness()` do script):

| Som | 1ª versão | 2ª | Hoje | O par mais parecido hoje |
|---|---|---|---|---|
| Corte das adagas (5) | 0,98 | 0,77 | 0,59 | 0,74 |
| Saque das adagas (4, eram 3) | 0,99 | 0,86 | 0,44 | 0,65 |

Alinhando os sons no tempo antes de comparar, o corte dá 0,66 e o saque 0,50.

- Corte: um estalo seco e curto; uma puxada grave e larga; uma lâmina depois da outra; um rasgo longo; um que deixa o aço tinindo.
- Saque: uma lâmina depois da outra; as duas arrastadas devagar; sacudidas do cinto com corrente; as duas de uma vez.
- Referência: cavaleiros de Elden Ring e Dark Souls (a do P57), quase mudos, com o metal na frente. De memória, sem comparar com gravação do jogo. Desenho de cada variação: número do Claude.
- `test_knight_sounds.gd` reprova se voltarem a se parecer (teto 0,84 na conta dele, número do Claude; os sons velhos davam 0,89 e 0,96 e reprovam, os de hoje 0,80 e 0,61).

### Estocada longa

- Antes o cabo ia até o quadril e o braço esquerdo atravessava a barriga atrás dele: 18 cm no golpe, até 18,7 cm nas ligações. Hoje 0 cm no golpe e no máximo 0,2 cm nas ligações que chegam nele. O punho esquerdo do golpe foi de 103° para 80°.
- Quem recua é o tronco (74°) e o quadril; o cabo fica à frente do cinto. Referência: a estocada carregada das espadas grandes de Elden Ring, de memória. Números do Claude, dono não escolheu.
- Tempos, dano e alcance não mudaram. Os outros clipes saíram iguais no relatório do Blender.
- O teste em `test_boss_knight.gd` pede o antebraço a 12 cm ou mais do eixo do tronco: hoje 17 cm, antes 2 cm.
- Visto em folha de 8 quadros, de frente e de lado; falta vídeo.

### As duas falhas antigas (`test_wilds_big_scar` e `test_blast_ground`)

Não caem aqui, nem na main (abe68f7a) nem no ramo: cada arquivo rodou 4 vezes sozinho em cada um, e passou em todas. No ramo passaram também na suíte. A de `test_blast_ground` (textura nula) tem o mesmo texto do erro sorteado acima. A de `test_wilds_big_scar` era tempo, em máquina dividida. Não são do cavaleiro. Não rodei a suíte inteira da main.

## Próximo passo

1. Revisão cega do ramo, PR e merge (no PC).
2. O dono ouvir os sons. Se a voz ainda incomodar, o que falta é gravação de gente:
   - O esforço é o conjunto menos variado (0,75): só há três gritos de homem aproveitáveis no repo.
   - A respiração é ruído moldado pela vogal do grito, provisória.
   - **Baixar só com o sim do dono.** A busca deu estas como CC0; conferir a licença na página:
     - respiração: https://freesound.org/people/scarbelly25/sounds/33939/ e https://freesound.org/people/darranambler/sounds/321669/
     - brado: https://freesound.org/people/spookymodem/sounds/249807/ , https://freesound.org/people/WelvynZPorterSamples/sounds/621338/ e https://freesound.org/people/WelvynZPorterSamples/sounds/621343/
     - esforço e morte: o pacote inteiro do HaelDB, de onde vieram as quatro do repo, https://opengameart.org/content/male-gruntyelling-sounds
3. Vídeo da luta com placa de vídeo: espera o sim do dono.
4. Modelo final das armas (frente de arte): troca em `const SWORD` e `const DAGGER` e nos pontos de guardar de `features/floor/knight_arms.gd`.

Regra dos sons: voz entre 0,92 e 1,05 da velocidade e nenhuma gravação de criatura (o script recusa).

## O que está feio

- Na estocada longa a ponta da espada desce uns 28° no acerto (estimado na folha de quadros). Já era assim.
- No corte cruzado e no que sobe, o antebraço esquerdo ainda entra 9 cm na barriga. No que sobe, `DRAG` com `sword=P(0.26, 0.24, -0.20)` baixa para 5 cm; não apliquei.
- Punho esquerdo dobrado além do natural por cerca de 0,1 s em alguns golpes de espada (até 154°) e em algumas ligações (até 169°).
- Armas provisórias. Movimento julgado só por folhas de quadros e números, não por vídeo. Dificuldade não medida.

## Comandos

```
godot --headless --path . --import
godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/unit/test_boss_rage.gd -gexit
python tools_src/compose_knight_sounds.py          # refaz os sons e imprime LIKENESS (só numpy)
gdformat --check features/floor tests/unit && gdlint features/floor tests/unit
xvfb-run godot --path . res://tests/shots/knight_shots.tscn -- --only=6_grito --shot-out=saida
```

Testes do chefe: `tests/unit/test_boss.gd`, `tests/unit/test_boss_catalog.gd`, `tests/unit/test_boss_fight.gd`, `tests/unit/test_boss_knight.gd`, `tests/unit/test_boss_phases.gd`, `tests/unit/test_boss_prize.gd`, `tests/unit/test_boss_rage.gd`, `tests/unit/test_boss_trappings.gd`, `tests/unit/test_dungeon.gd`, `tests/unit/test_hero_level.gd`, `tests/unit/test_knight_sounds.gd`. Os prints pedem Vulkan de processador (lavapipe).

## Armadilhas

- `art/animations` do cavaleiro sai do Blender 5.2.3 (`tools_src/boss_knight_moves.py`, `knight_sword_moves.py`, `knight_dagger_moves.py`, `knight_chains.py`). Mudou a pose final de um golpe, refaça as ligações.
- Na nuvem o blender.org é bloqueado. O `bpy==5.2.0` do pip refaz os clipes com o mesmo relatório da versão antiga; o clipe de hoje saiu dele.
- No relatório do Blender sobram 76 linhas `ARMS ... FAILED` (as de "O que está feio" mais o punho parado no limite de 80°) e 3 `GRIP ... FAILED` (`rising_cleave` 2,5 cm, `low_reap_from_lunging_thrust` 2,4 e `falling_judgement_from_lunging_thrust` 3,0). As 3 já existiam; eram 4.
- Não desfaça o `.import` de um modelo com `git checkout` antes de testar: sem o caminho do cache o arquivo não carrega e os testes caem. Rode `--import` de novo.
- A lâmina dele tem 1,415 m (`knight_sword_moves.BLADE_LENGTH`). Mudou o tamanho da espada, mude ali e em `greatsword_moves.py` e reasse os dois; `test_blade_floor.gd` mede com a arma de verdade.
- `boss.gd` está com 497 linhas (teto 500) e no máximo 20 métodos públicos por arquivo.
- Testes com dano fixo usam `HeroLevel.blow_scale`.
- A postura de 25% e os números do berserk são do Claude, não do dono.

## Registro das rodadas

### 22/12, 00:03 a 00:50 UTC, rodada 1 de 2 (nuvem)

- Commits: `Make the knight's dagger cuts and draws differ and import his new sounds`, `Keep the knight's left forearm out of his belly in the long thrust` e este do bastão.
- Testes do chefe depois dos sons: 104 de 104, nos 11 arquivos. `test_no_sound_of_his_is_always_the_same_one` rodou pela primeira vez e passou.
- Falhas da suíte: `test_impact_frame` linha 67 e `test_wilds_places_world` linha 44 (`Parameter "t" is null`, `Parameter "texture" is null`); `test_post_garrison` linha 94 (`Parameter "mem" is null`, `Parameter "m" is null`).
- O `--import` cria `.uid` e `.import` que faltavam na main (37 arquivos, quase todos de outras frentes): entraram no ramo num commit só deles. Se outra frente gerar os mesmos, os `uid` serão outros e o merge vai acusar conflito: fique com os da main. As mudanças dele nos `.import` de `art/outlaw_camp` não entraram.

Resultado por arquivo (passaram/total, sem o `test_` do nome): admin_panel 18/18, admin_panel_all 2/2, aim_drone 6/6, ambient_audio 6/6, animal_sounds 2/2, bandit 7/7, bandstand_bard 7/7, blade_edge 1/1, blade_grip 2/2, blade_trail 1/1, blast_ground 5/5, blast_wind 4/4, blow_damage_floor 5/5, blow_feel 14/14, blow_mark 8/8, blow_step 5/5, body_accents 4/4, body_sway 14/14, boitata 11/11, boitata_body 14/14, boitata_brain 11/11, boitata_gait 4/4, boitata_lair 9/9, boitata_model 3/3, boss 12/12, boss_catalog 10/10, boss_fight 17/17, boss_knight 11/11, boss_phases 10/10, boss_prize 10/10, boss_rage 9/9, boss_trappings 6/6, camera_ceilings 6/6, camera_overhangs 5/5, carriage 10/10, charge_circles 11/11, chimney_smoke 2/2, cleave_drawing 16/16, cleave_effect_stock 8/8, cleave_ribbon 2/2, cleave_spell 6/6, cloak_clear_of_back 2/2, combat_poses 4/4, combat_state 3/3, creature 18/18, creature_balance 17/17, creature_body_draws 4/4, creature_death 7/7, creature_feel 15/15, creature_flinch 3/3, creature_herd 16/16, creature_leap 6/6, creature_map 8/8, creature_models 13/13, creature_night 9/9, creature_pack 1/1, creature_perf 3/3, creature_push 3/3, creature_stride 3/3, creature_tiers 7/7, creature_vanish 3/3, creature_voice 5/5, creature_world 3/3, cut_trench 18/18, day_night_cycle 4/4, destruction 18/18, disney_motion 3/3, distance_fade 4/4, dragon_clock 7/7, dragon_path 14/14, dragon_spell 14/14, dragon_view 6/6, draw_attack 4/4, dungeon 10/10, economy 12/12, effect_prewarm 3/3, equipment 18/18, every_test_loads 1/1, explosion_hearing 20/20, explosion_reach 2/2, explosion_spell 19/19, face_animator 7/7, fall_dust 7/7, fall_rescue 3/3, farm_machines 4/4, fight_camera 6/6, fight_summary 3/3, fighter_moves 10/10, fire_grid 15/15, fire_look 2/2, fireball_burst_look 9/9, fireball_charge_look 6/6, fireball_ground 5/5, fireball_over_old_ground 10/10, fireball_path 2/2, fireball_spell 17/17, fireball_tiers 6/6, fireball_trail 15/15, fireball_wilds_trail 6/6, floor_plan 6/6, flower_detail 3/3, frame_jobs 4/4, game_settings 4/4, gathered_items 4/4, gear_roll 7/7, grass_cover 3/3, grass_fire_ring 8/8, grass_pusher 3/3, ground_blast 4/4, ground_relief 7/7, ground_surface 3/3, guard_blow 2/2, heavy_clips 4/4, heavy_cut 9/9, heavy_in_game 3/3, heavy_two_hand 7/7, hero_attributes 12/12, hero_level 8/8, hit_sparks 4/4, hub_layout 18/18, idle_gestures 5/5, impact_frame 12/13, input_hints 3/3, interior_ambience 2/2, inventory 15/15, inventory_bag 8/8, inventory_in_game 1/1, inventory_sounds 8/8, item_icons 2/2, karma_crystal 4/4, knight_sounds 1/1, lava_mark_pool 5/5, level_point_rows 8/8, level_up_notice 15/15, lightning_strikes 8/8, loot_toast 10/10, magic_circle_stack 5/5, map_travel 3/3, mask_brush 2/2, melee_clips 1/1, mesh_reads 3/3, mula_mount 17/17, mula_mount_terrain 2/2, mula_sem_cabeca 14/14, mushroom_cloud 20/20, outfit_in_game 10/10, own_threads 5/5, perf_explosion 6/6, perf_open_world 11/11, plane_slicer 6/6, player_combat 18/18, player_controller 16/16, player_death 15/15, player_fidgets 2/2, player_stagger 15/15, player_step 3/3, plunge_legs 3/3, post_garrison 8/9, quests 8/8, quick_use_wheel 17/17, radial_dial 7/7, regrowth 5/5, render_waits 5/5, render_waits_ahead 3/3, restore_wilds 2/2, roll_armed 1/1, roll_commitment 9/9, roll_cut 7/7, scabbard_clearance 3/3, scar_flora_areas 4/4, scorch_prewarm 4/4, secret_passage 4/4, shader_edges 1/1, shadowless_group 2/2, sheath_swing 1/1, shield_arc 3/3, shield_grips 5/5, shield_guard_clearance 1/1, shield_holds 5/5, shield_on_back 2/2, shop_screen 10/10, shop_trade 6/6, sight_clearer 3/3, sim_logic 17/17, single_shadow 6/6, sky_and_flowers 3/3, sky_clock 7/7, sky_events 9/9, sliced_hill 5/5, sooty_materials 14/14, soundscape 17/17, spell_aim 4/4, spell_caster 9/9, spell_detail 8/8, spell_feel 11/11, spell_grade 14/14, spell_mix 4/4, spell_wheel 10/10, spell_wheel_input 9/9, starter_weapons 3/3, storm 17/17, sun_through_glass 4/4, sunless_zone 2/2, sword_and_shield 13/13, sword_moves 17/17, sword_reach 6/6, target_lock 12/12, tavern_lute 8/8, tavern_night 16/16, tavern_seating 4/4, tavern_voices 12/12, thrust_level 1/1, town_gates 5/5, trailer4_shots 7/7, trench_sweep 5/5, two_hand_clips 9/9, two_hand_grip 4/4, two_hand_weapons 13/13, unarmed_fighter 18/18, village_folk 6/6, vitals 7/7, vitals_hud 10/10, voice_budget 3/3, walking_npc 14/14, water_buoyancy 7/7, water_crossing 6/6, water_distance 4/4, water_hits 5/5, water_pools 6/6, water_splashes 2/2, water_style 6/6, water_world 11/11, weapon_hand_over 2/2, weapon_movesets 16/16, weapon_poses 15/15, weapon_swap 2/2, wilds_big_scar 2/2, wilds_breakables 19/19, wilds_burn_cells 2/2, wilds_burnt_plants 3/3, wilds_camp_breakables 11/11, wilds_camp_layout 9/9, wilds_chopping 11/11, wilds_clearing 8/8, wilds_content 11/11, wilds_cut_strips 4/4, wilds_debris_ground 5/5, wilds_falling_group 10/10, wilds_far_grass 8/8, wilds_far_groves 11/11, wilds_flora_blanks 9/9, wilds_flora_cells 2/2, wilds_flora_index 3/3, wilds_flora_sweep 14/14, wilds_flower_picker 6/6, wilds_foliage 4/4, wilds_fort_layout 5/5, wilds_grass 7/7, wilds_grass_cuts 7/7, wilds_hull_forge 11/11, wilds_impostors 6/6, wilds_loose_piece 8/8, wilds_near_detail 5/5, wilds_place_walls 11/11, wilds_places 16/16, wilds_places_world 7/8, wilds_plant_fade 8/8, wilds_remnants 6/6, wilds_river_flow 6/6, wilds_roads 6/6, wilds_scar_draft_fire 3/3, wilds_scar_drafts 17/17, wilds_scar_fire 5/5, wilds_scar_joined_plants 2/2, wilds_scar_joins 3/3, wilds_scar_late_draft 2/2, wilds_scar_off_thread 1/1, wilds_scars 19/19, wilds_scene 2/2, wilds_spell_marks 8/8, wilds_streamer 11/11, wilds_thin_crown 14/14, wilds_tile_cut_masks 4/4, wilds_tree_cut 3/3, wilds_tree_falls 4/4, wilds_village 14/14, wilds_world 8/8, window_glass 3/3, wolf_grey 3/3, world_edge 4/4, world_life 12/12, world_map 8/8, wrist_snap 1/1.
