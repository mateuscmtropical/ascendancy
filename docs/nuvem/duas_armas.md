# Uma arma em cada mão (P50): bastão da nuvem

Ramo `combate/duas-armas`, com a `origin/integra/22-12` até `390817f4`. Pedido do dono: "usar uma arma em cada mão, tipo o power stance do Elden Ring".
Referência de tudo aqui: **Elden Ring** (power stance). Duas armas do mesmo tipo batem juntas no botão da mão esquerda; de tipos diferentes, esse botão bate só com a esquerda; não há defesa.

## Estado
- **Jogo (etapa 1, aprovada):** equipar arma na esquerda, trocar com as armas na mão, clique direito bate com as duas ou só com a esquerda, segurado vira golpe forte.
- **Clipes (etapa 2):** os 35 de `tools_src/dual_moves.py` estão assados em `art/animations/melee.glb` (165 clipes; o arquivo foi de 25,6 para cerca de 34 MB).
- **Golpes ligados (etapa 3, turno 1, 22/12):** as duas juntas tocam os `Twin_*` (`Grip.TWIN`), a esquerda sozinha toca os `*_Off` (`FighterMoves.OFF_ANIMATION_BY_MOVE`, mesmos tempos da direita) e parado é `Dual_Idle`, em guarda ou não. Passo, rolagem, tranco, saque e o corte só da direita ainda são os clipes do broquel.

## Etapa 3, turno 1
- **Arquivos:** 19 `Move` novos em `fighter_moves.gd`; as três tabelas de tempo de todos os golpes foram para `move_times.gd` (limite de 500 linhas), com os mesmos nomes em `FighterMoves`. Tabelas por pegada em `moveset_blows.gd`.
- **Força (números do Claude, o dono não escolheu):** o combo das duas dá por segundo o que dá o de uma mão (diferença até 6%, `test_twin_moves.gd`). Estamina na mesma conta: mais por golpe, igual por segundo.
- **Luta contra dois javalis, espada só atacando, 12 sementes, vida perdida em média:**

| arma | uma | duas |
|---|---|---|
| espada curta | 34% | 20% |
| adaga | 36% | 34% |
| machado | 8% | 13% |
| lança | 20% | 37% |

  Vitória em todas. Espada curta e adaga na esquerda, só a esquerda batendo: 36%. Mais 24 sementes da espada: uma 28%, duas 28%.
- **Armadilha:** o javali quebra quando a soma dos golpes chega a 96. Com 60 e 58 nos dois primeiros, as duas espadas o quebravam um golpe antes e a luta custava 5%. A força foi para o golpe que fecha (52, 53, 98; mesma soma).
- **Repetir a luta:** `creature_fight.tscn -- --creature=boar --pack=2 --tactic=sword --right=espada_curta --left=espada_curta --seed=N`, com `--fixed-fps 60`.

## O que a rodada 1 mudou
1. **`Slice_Off` (corte da adaga esquerda):** preparava com a mão cruzada na frente do peito e a lâmina sumia atrás das costas. Agora arma por cima do próprio ombro, com o cotovelo aberto, e termina para fora do corpo (`OFF_SLICE_COCK`; número do Claude, dono não escolheu). Lâmina fora da silhueta, visto de costas: 97% ou mais do quadro 0 ao 18 (antes 0% nos quadros 2 e 6). Do 20 em diante ela some porque o corpo já voltou à guarda.
2. **`Stab_Quick_Off`:** a pose que já estava no ramo passou, sem mudança: 84% ou mais do quadro 0 ao 14. As duas sem `FAILED`.
3. **Golpes antigos:** os 130 clipes da `origin/main` comparados com os do bake novo: **0 diferem** (pior giro 0,0000 grau, pior posição 0,00006 cm).
4. **`SCABBARD_WEAPONS` voltou para `WeaponHands`**, onde a main a tem. Sem isso, este ramo e o do inventário se juntavam sem conflito de texto e a mochila não compilava (`hero_stage.gd` usa essa lista).
5. **Testes novos:**
   - `test_dual_clips.gd`: os 35 clipes existem, têm o tamanho certo, mexem um braço e terminam na guarda; a mão da adaga esquerda fica a mais de 20 cm do meio do peito. Falha com a pose antiga (a mão chegava a 12 cm para o outro lado).
   - `test_dual_pairs.gd`: toda arma com toda arma, inclusive as dos chefes (um acerto por golpe, com a força certa); combo de três; trocar a esquerda e a direita com as armas na mão, passando pelo escudo; os seis pares (espadas, adagas, lanças, machado e maça, clavas, machado e adaga) contra todos os chefes do `BossCatalog`; nível 11 fere o dobro do nível 1 com cada par.

## Suíte GUT inteira
Rodada em três filas ao mesmo tempo, Godot 4.7.2 sem tela: **294 arquivos, 2169 testes, 39.018 conferências, nenhuma falha.** `weapon_hands.gd` e `carried_weapons.gd` mudaram com a suíte no meio (só o lugar de uma constante); os 26 arquivos ligados ao jogador ou às armas que podiam ter rodado antes disso, e `test_creature_balance`, foram repetidos no código final e passaram.

Por arquivo (sem o `test_`; o número é quantos testes passaram, todos sem falha):

admin_panel 18, admin_panel_all 2, aim_drone 6, ambient_audio 6, animal_sounds 2, bandit 7, bandstand_bard 7, blade_edge 1, blade_grip 2, blade_trail 1, blast_ground 5, blast_wind 4, blow_damage_floor 5, blow_feel 14, blow_mark 8, blow_step 5, body_accents 4, body_sway 14, boitata 11, boitata_body 14, boitata_brain 11, boitata_gait 4, boitata_lair 9, boitata_model 3, boss 15, boss_catalog 8, boss_fight 16, boss_knight 5, boss_prize 8, boss_trappings 6, camera_ceilings 6, camera_overhangs 5, carriage 10, charge_circles 11, chimney_smoke 2, cleave_drawing 16, cleave_effect_stock 8, cleave_ribbon 2, cleave_spell 6, cloak_clear_of_back 2, combat_poses 4, combat_state 3, creature 18, creature_balance 17, creature_body_draws 4, creature_death 7, creature_feel 15, creature_flinch 3, creature_herd 16, creature_leap 6, creature_map 8, creature_models 13, creature_night 9, creature_pack 1, creature_perf 3, creature_push 3, creature_stride 3, creature_tiers 7, creature_vanish 3, creature_voice 5, creature_world 3, cut_trench 18, day_night_cycle 4, destruction 18, disney_motion 3, distance_fade 4, dragon_clock 7, dragon_path 14, dragon_spell 14, dragon_view 6, draw_attack 4, dual_clips 3, dual_pairs 6, dual_wield 12, dungeon 10, economy 12, effect_prewarm 3, equipment 18, every_test_loads 1, explosion_hearing 20, explosion_reach 2, explosion_spell 19, face_animator 7, fall_dust 7, fall_rescue 3, farm_machines 4, fight_camera 6, fight_summary 3, fighter_moves 10, fire_grid 15, fire_look 2, fireball_burst_look 9, fireball_charge_look 6, fireball_ground 5, fireball_over_old_ground 10, fireball_path 2, fireball_spell 17, fireball_tiers 6, fireball_trail 15, fireball_wilds_trail 6, floor_plan 6, flower_detail 3, frame_jobs 4, game_settings 4, gathered_items 4, gear_roll 7, grass_cover 3, grass_fire_ring 8, grass_pusher 3, ground_blast 4, ground_relief 7, ground_surface 3, guard_blow 2, heavy_clips 4, heavy_cut 9, heavy_in_game 3, heavy_two_hand 7, hero_attributes 12, hero_level 8, hit_sparks 4, hub_layout 18, idle_gestures 5, impact_frame 13, input_hints 3, interior_ambience 2, inventory 15, inventory_bag 8, inventory_in_game 1, inventory_sounds 8, item_icons 2, karma_crystal 4, lava_mark_pool 5, level_point_rows 8, level_up_notice 15, lightning_strikes 8, loot_toast 10, magic_circle_stack 5, map_travel 3, mask_brush 2, melee_clips 1, mesh_reads 3, mula_mount 17, mula_mount_terrain 2, mula_sem_cabeca 14, mushroom_cloud 20, outfit_in_game 10, own_threads 5, perf_explosion 6, perf_open_world 11, plane_slicer 6, player_combat 18, player_controller 16, player_death 15, player_fidgets 2, player_stagger 15, player_step 3, plunge_legs 3, post_garrison 9, quests 8, quick_use_wheel 17, radial_dial 7, regrowth 5, render_waits 5, render_waits_ahead 3, restore_wilds 2, roll_armed 1, roll_commitment 9, roll_cut 7, scabbard_clearance 3, scar_flora_areas 4, scorch_prewarm 4, secret_passage 4, shader_edges 1, shadowless_group 2, sheath_swing 1, shield_arc 3, shield_grips 5, shield_guard_clearance 1, shield_holds 5, shield_on_back 2, shop_screen 10, shop_trade 6, sight_clearer 3, sim_logic 17, single_shadow 6, sky_and_flowers 3, sky_clock 7, sky_events 9, sliced_hill 5, sooty_materials 14, soundscape 17, spell_aim 4, spell_caster 9, spell_detail 8, spell_feel 11, spell_grade 14, spell_mix 4, spell_wheel 10, spell_wheel_input 9, starter_weapons 3, storm 17, sun_through_glass 4, sunless_zone 2, sword_and_shield 13, sword_moves 17, sword_reach 6, target_lock 12, tavern_lute 8, tavern_night 16, tavern_seating 4, tavern_voices 12, thrust_level 1, town_gates 5, trailer4_shots 7, trench_sweep 5, two_hand_clips 9, two_hand_grip 4, two_hand_weapons 13, two_weapons 6, unarmed_fighter 18, village_folk 6, vitals 7, vitals_hud 10, voice_budget 3, walking_npc 14, water_buoyancy 7, water_crossing 6, water_distance 4, water_hits 5, water_pools 6, water_splashes 2, water_style 6, water_world 11, weapon_hand_over 2, weapon_movesets 16, weapon_poses 15, weapon_swap 2, wilds_big_scar 2, wilds_breakables 19, wilds_burn_cells 2, wilds_burnt_plants 3, wilds_camp_breakables 11, wilds_camp_layout 9, wilds_chopping 11, wilds_clearing 8, wilds_content 11, wilds_cut_strips 4, wilds_debris_ground 5, wilds_falling_group 10, wilds_far_grass 8, wilds_far_groves 11, wilds_flora_blanks 9, wilds_flora_cells 2, wilds_flora_index 3, wilds_flora_sweep 14, wilds_flower_picker 6, wilds_foliage 4, wilds_fort_layout 5, wilds_grass 7, wilds_grass_cuts 7, wilds_hull_forge 11, wilds_impostors 6, wilds_loose_piece 8, wilds_near_detail 5, wilds_place_walls 11, wilds_places 16, wilds_places_world 8, wilds_plant_fade 8, wilds_remnants 6, wilds_river_flow 6, wilds_roads 6, wilds_scar_draft_fire 3, wilds_scar_drafts 17, wilds_scar_fire 5, wilds_scar_joined_plants 2, wilds_scar_joins 3, wilds_scar_late_draft 2, wilds_scar_off_thread 1, wilds_scars 19, wilds_scene 2, wilds_spell_marks 8, wilds_streamer 11, wilds_thin_crown 14, wilds_tile_cut_masks 4, wilds_tree_cut 3, wilds_tree_falls 4, wilds_village 14, wilds_world 8, window_glass 3, wolf_grey 3, world_edge 4, world_life 12, world_map 8, wrist_snap 1.

## Etapa 3, turno 2 (parado em 22/12, 20:40, no meio)
Junta-22 está no ramo. **As poses novas estão só em `tools_src/dual_moves.py`: o `melee.glb` do ramo ainda é o antigo**, o cozimento completo não terminou.

Medido em revisão (`--review`, só os clipes pedidos), antes e depois:

| clipe | antes | depois |
|---|---|---|
| `Twin_Run_Cut`, lâminas à vista no impacto | 0% e 7% | 72% e 95% |
| `Heavy_Slash_Off`, `Run_Slash_Off`, lâmina na coxa | 4,0 e 4,3 cm | 0 |
| `Stab_Quick_Off`, giro do antebraço em meio quadro | 80 graus | 15 graus |
| `Slash_Rising_Off`, mão desviada (limite 30) | 64 graus | 27 graus |

Novos: 16 clipes `*_Dual` (a direita bate sozinha, a esquerda espera ao lado das costelas). **Não medidos na forma final:** `Heavy_Slash_Dual` e `Run_Slash_Dual` (a última chave subiu, para tirar 5,0 e 4,5 cm de lâmina na coxa).

## Falta, nesta ordem
1. Assar `melee.glb` inteiro. Clipes que mudam: `Twin_Run_Cut`, `Heavy_Slash_Off`, `Run_Slash_Off`, `Stab_Quick_Off`, `Slice_Off` (começa na pose nova da estocada), `Slash_Rising_Off`. Clipes novos: os 16 `*_Dual`. Comparar com o antigo: só esses 6 podem diferir, e nenhum `ARMS ... FAILED` nem lâmina na coxa nos `*_Off`, `*_Dual` e `Twin_*`.
2. `git apply docs/nuvem/duas_armas_ligar_dual.patch` e apagar o arquivo: liga os `*_Dual` em `WeaponPoses.MOVE_CLIPS_BY_HOLD[Hold.DUAL]`, volta o limite do teste para 80 e testa os clipes novos. **Só depois do passo 1**, senão o jogo pede clipes que não existem. Os testes do patch nunca rodaram.
3. Testes: `test_twin_moves`, `test_dual_clips`, `test_dual_pairs`, `test_dual_wield`, `test_weapon_poses`, `test_weapon_movesets`, `test_wrist_snap`, `test_thrust_level`; `test_creature_balance` em partes (`-gunit_test_name=`), porque inteiro passa de 1200 s.
4. Vídeo de até 40 s contra bandidos (duas espadas, duas adagas, esquerda sozinha), `creature_fight.tscn`, câmera do jogador. Nada gravado.
5. Pulo com duas armas (as duas batem no Elden Ring): sem clipe, fica para depois.
6. Abrir o PR.

## Assar e conferir
O site do Blender e o itch.io (KayKit) são bloqueados na nuvem. O Blender 5.2.3 vem do PyPI, com Python 3.13; sem o KayKit, as esquivas e a morte são reaproveitadas do `melee.glb` (`REUSED`).
```
python3 -m venv --system-site-packages bv && bv/bin/pip install bpy==5.2.3
apt-get install -y libegl1 libgl1-mesa-dri libglx-mesa0      # só para desenhar as folhas
# bake inteiro (uns 5 min), grava art/animations/melee.glb
bv/bin/python tools_src/build_melee_animations.py --
# folha de uma vista; com "none" no lugar da vista, só as medidas
bv/bin/python tools_src/build_melee_animations.py -- --review /tmp/f behind Slice_Off
python3 docs/nuvem/duas_armas_folha.py /tmp/f folha.jpg behind Slice_Off     # junta os PNG (Pillow)
git show origin/main:art/animations/melee.glb > /tmp/main.glb
python3 docs/nuvem/duas_armas_compara_glb.py /tmp/main.glb art/animations/melee.glb   # numpy; espera "0 diferem"
```
No PC, com o Blender instalado: `blender -b --factory-startup -P tools_src/build_melee_animations.py [-- ...]`.
Na saída, `ARMS ... FAILED` é o braço fora do limite (punho 90°, mão desviada 30°, antebraço 1 cm no tronco) e `SEEN` é a parte da lâmina fora da silhueta, de costas, por quadro. A amostra do `ARMS` vale meio quadro; a do `SEEN`, um quadro.

## Testar
```
godot --headless --path . --import
godot --headless --audio-driver Dummy --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/unit/test_dual_pairs.gd -gexit
```
Godot 4.7.2. Suíte em partes ao mesmo tempo: dar a cada fila o seu `XDG_DATA_HOME`, senão elas dividem o `user://`.

## Armadilhas
- A importação reescreve uns 35 `.import` (acampamento, `boss_knight.glb`) que estão incompletos na própria main. Não os devolva com `git checkout` antes de testar: o Godot perde a importação e `test_boss_knight` falha. Também não entram no commit.
- A câmera do jogo é de costas: lâmina curta na frente do peito some. Mãos na altura do ombro ou mais, pontas para cima e para fora.
- `P(direita, frente, cima)` guarda a frente como y **negativo**; comparar `.y` com número cru inverte a condição.
- Abrir a lâmina de uma vez logo depois do impacto entorta a mão. Mudar pouco e medir com `none`.
- `both_arms(...)` devolve as chaves das duas mãos: repetir uma delas na mesma chamada de `pose` dá erro; montar o dicionário antes.
- `unarmed_fighter.gd` está com 500 linhas e `weapon_hands.gd` com 497, no limite do gdlint.
- Não mexer em `inventory_screen.gd`, `hero_doll.gd` e `inventory_detail.gd` (outra frente).

## Registro das rodadas
- **Rodada 1, 22/12 00:06 a 00:57 UTC:** commits `b89acf67` (clipes e testes), `6588ef60` (`SCABBARD_WEAPONS`) e os do bastão. O `b89acf67` saiu com autor "Claude"; os outros, com a identidade do projeto.
- Suíte inteira terminada às 00:48 UTC, sem falha.
