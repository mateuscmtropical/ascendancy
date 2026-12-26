# Inventário (P51): passagem, rodada 1 da nuvem, 22/12 (UTC)

Ramo `ui/boneco-na-bolsa`, já com a `main` de 21/12 (PR #220) dentro. PR ainda não aberto: é aberto no PC.
Pedido e plano: item P51 de `docs/auditoria/2026-12-09_comparacao.md`. Regra: textos do jogo em inglês, conversa em português, commits em inglês. Não juntar o PR sem o coordenador mandar.

## Estado

Pronto para PR. Os 5 acertos da revisão cega estão feitos e testados, a suíte inteira passou e o print 1080p foi conferido (elmo e peitoral postos com a mochila aberta; moldura dourada visível no lugar com o teclado). Falta só o que depende do PC: o dono testar com placa de vídeo e abrir o PR.

## Pronto e testado

- Boneco próprio na mochila (`hero_stage.gd`), que se veste na hora, com o jogo pausado; arrastar gira.
- Clicar num lugar do corpo filtra a grade; etiqueta "Head ×" desfaz. Abas com nome; a aba Equipment saiu; totais sob o boneco (`hero_totals.gd`); carga acima do limite em laranja.
- Grade e trilho em arquivos próprios (`bag_grid.gd`, `bag_rail.gd`).
- Dano mostrado conta nível e força (`item_stats.gd`), igual ao que o bicho leva; testado nos níveis 1 e 100.
- Arma na mão esquerda desligada por UMA constante: `WornGear.LEFT_HAND_TAKES_WEAPONS = false`. O ramo `combate/duas-armas` a liga; os testes cobrem os dois estados trocando `WornGear.left_hand_takes_weapons`.

## Os 5 acertos da revisão cega: feitos e testados

Desfazendo os cinco de uma vez, 9 testes falham; com eles, passam.

| Acerto | Onde | Teste |
|---|---|---|
| X recusa a peça equipada e avisa "Unequip it first"; a cópia de sobra sai | `InventoryScreen.drop_chosen` | `test_inventory_bag` |
| Enter e duplo clique usam a comida; um clique só escolhe | `InventoryScreen._equip_here` | `test_inventory_bag`, com a tecla e o clique no próprio cartão |
| Setas chegam aos 7 lugares do corpo e voltam à grade; Enter abre o lugar | `hero_doll.gd` | `test_inventory_places` |
| Dano com a pegada atual de duas mãos (a adaga fica com uma) | `ItemStats.FirstBlow` | `test_shown_damage` |
| Quadro do boneco no tamanho da janela | `HeroStage._fit_world` | `test_hero_stage` (1080p, 4K e 540p) |

**Defeito achado nesta rodada, corrigido:** trocar de equipamento volta à pegada de uma mão (regra do Elden Ring, já em `WeaponHands`), mas a mochila se redesenhava antes das mãos e continuava com o dano velho: escrevia 75 para um golpe de 50. Agora ela só ouve o inventário enquanto está aberta (`set_open`), e por isso ouve depois das mãos. Teste: `test_a_change_of_gear_shows_the_damage_of_the_grip_it_leaves`.

**Referências das regras:** Elden Ring (lugar do corpo filtra a lista; a pegada cai ao trocar de arma), Diablo 4 e Witcher 3 (herói no meio), Genshin Impact (arma em uso não se vende; aqui também não se joga fora).

## Suíte inteira

Depois da junção com a `main` e do conserto do dano (`37d917d7`): **294 de 294 arquivos, 2181 testes, 0 falhas, 0 pendentes, 0 `SCRIPT ERROR`**. Rodada em 16 partes, 3 ao mesmo tempo, sem tela, cada parte com um `user://` próprio (`XDG_DATA_HOME`). Javali, pulso e tronco, que falhavam em `8b45c96b`, passaram.

<details><summary>Por arquivo (passaram/total)</summary>

admin_panel 18/18 · admin_panel_all 2/2 · aim_drone 6/6 · ambient_audio 6/6 · animal_sounds 2/2 · bandit 7/7 · bandstand_bard 7/7 · blade_edge 1/1 · blade_grip 2/2 · blade_trail 1/1 · blast_ground 5/5 · blast_wind 4/4 · blow_damage_floor 5/5 · blow_feel 14/14 · blow_mark 8/8 · blow_step 5/5 · body_accents 4/4 · body_sway 14/14 · boitata 11/11 · boitata_body 14/14 · boitata_brain 11/11 · boitata_gait 4/4 · boitata_lair 9/9 · boitata_model 3/3 · boss 15/15 · boss_catalog 8/8 · boss_fight 16/16 · boss_knight 5/5 · boss_prize 8/8 · boss_trappings 6/6 · camera_ceilings 6/6 · camera_overhangs 5/5 · carriage 10/10 · charge_circles 11/11 · chimney_smoke 2/2 · cleave_drawing 16/16 · cleave_effect_stock 8/8 · cleave_ribbon 2/2 · cleave_spell 6/6 · cloak_clear_of_back 2/2 · combat_poses 4/4 · combat_state 3/3 · creature 18/18 · creature_balance 17/17 · creature_body_draws 4/4 · creature_death 7/7 · creature_feel 15/15 · creature_flinch 3/3 · creature_herd 16/16 · creature_leap 6/6 · creature_map 8/8 · creature_models 13/13 · creature_night 9/9 · creature_pack 1/1 · creature_perf 3/3 · creature_push 3/3 · creature_stride 3/3 · creature_tiers 7/7 · creature_vanish 3/3 · creature_voice 5/5 · creature_world 3/3 · cut_trench 18/18 · day_night_cycle 4/4 · destruction 18/18 · disney_motion 3/3 · distance_fade 4/4 · dragon_clock 7/7 · dragon_path 14/14 · dragon_spell 14/14 · dragon_view 6/6 · draw_attack 4/4 · dungeon 10/10 · economy 12/12 · effect_prewarm 3/3 · equipment 18/18 · every_test_loads 1/1 · explosion_hearing 20/20 · explosion_reach 2/2 · explosion_spell 19/19 · face_animator 7/7 · fall_dust 7/7 · fall_rescue 3/3 · farm_machines 4/4 · fight_camera 6/6 · fight_summary 3/3 · fighter_moves 10/10 · fire_grid 15/15 · fire_look 2/2 · fireball_burst_look 9/9 · fireball_charge_look 6/6 · fireball_ground 5/5 · fireball_over_old_ground 10/10 · fireball_path 2/2 · fireball_spell 17/17 · fireball_tiers 6/6 · fireball_trail 15/15 · fireball_wilds_trail 6/6 · floor_plan 6/6 · flower_detail 3/3 · frame_jobs 4/4 · game_settings 4/4 · gathered_items 4/4 · gear_roll 7/7 · grass_cover 3/3 · grass_fire_ring 8/8 · grass_pusher 3/3 · ground_blast 4/4 · ground_relief 7/7 · ground_surface 3/3 · guard_blow 2/2 · heavy_clips 4/4 · heavy_cut 9/9 · heavy_in_game 3/3 · heavy_two_hand 7/7 · hero_attributes 12/12 · hero_level 8/8 · hero_stage 9/9 · hit_sparks 4/4 · hub_layout 18/18 · idle_gestures 5/5 · impact_frame 13/13 · input_hints 3/3 · interior_ambience 2/2 · inventory 15/15 · inventory_bag 11/11 · inventory_in_game 1/1 · inventory_places 14/14 · inventory_sounds 8/8 · item_icons 2/2 · karma_crystal 4/4 · lava_mark_pool 5/5 · level_point_rows 8/8 · level_up_notice 15/15 · lightning_strikes 8/8 · loot_toast 10/10 · magic_circle_stack 5/5 · map_travel 3/3 · mask_brush 2/2 · melee_clips 1/1 · mesh_reads 3/3 · mula_mount 17/17 · mula_mount_terrain 2/2 · mula_sem_cabeca 14/14 · mushroom_cloud 20/20 · outfit_in_game 10/10 · own_threads 5/5 · perf_explosion 6/6 · perf_open_world 11/11 · plane_slicer 6/6 · player_combat 18/18 · player_controller 16/16 · player_death 15/15 · player_fidgets 2/2 · player_stagger 15/15 · player_step 3/3 · plunge_legs 3/3 · post_garrison 9/9 · quests 8/8 · quick_use_wheel 17/17 · radial_dial 7/7 · regrowth 5/5 · render_waits 5/5 · render_waits_ahead 3/3 · restore_wilds 2/2 · roll_armed 1/1 · roll_commitment 9/9 · roll_cut 7/7 · scabbard_clearance 3/3 · scar_flora_areas 4/4 · scorch_prewarm 4/4 · secret_passage 4/4 · shader_edges 1/1 · shadowless_group 2/2 · sheath_swing 1/1 · shield_arc 3/3 · shield_grips 5/5 · shield_guard_clearance 1/1 · shield_holds 5/5 · shield_on_back 2/2 · shop_screen 10/10 · shop_trade 6/6 · shown_damage 6/6 · sight_clearer 3/3 · sim_logic 17/17 · single_shadow 6/6 · sky_and_flowers 3/3 · sky_clock 7/7 · sky_events 9/9 · sliced_hill 5/5 · sooty_materials 14/14 · soundscape 17/17 · spell_aim 4/4 · spell_caster 9/9 · spell_detail 8/8 · spell_feel 11/11 · spell_grade 14/14 · spell_mix 4/4 · spell_wheel 10/10 · spell_wheel_input 9/9 · starter_weapons 3/3 · storm 17/17 · sun_through_glass 4/4 · sunless_zone 2/2 · sword_and_shield 13/13 · sword_moves 17/17 · sword_reach 6/6 · target_lock 12/12 · tavern_lute 8/8 · tavern_night 16/16 · tavern_seating 4/4 · tavern_voices 12/12 · thrust_level 1/1 · town_gates 5/5 · trailer4_shots 7/7 · trench_sweep 5/5 · two_hand_clips 9/9 · two_hand_grip 4/4 · two_hand_weapons 13/13 · two_weapons 7/7 · unarmed_fighter 18/18 · village_folk 6/6 · vitals 7/7 · vitals_hud 10/10 · voice_budget 3/3 · walking_npc 14/14 · water_buoyancy 7/7 · water_crossing 6/6 · water_distance 4/4 · water_hits 5/5 · water_pools 6/6 · water_splashes 2/2 · water_style 6/6 · water_world 11/11 · weapon_hand_over 2/2 · weapon_movesets 16/16 · weapon_poses 15/15 · weapon_swap 2/2 · wilds_big_scar 2/2 · wilds_breakables 19/19 · wilds_burn_cells 2/2 · wilds_burnt_plants 3/3 · wilds_camp_breakables 11/11 · wilds_camp_layout 9/9 · wilds_chopping 11/11 · wilds_clearing 8/8 · wilds_content 11/11 · wilds_cut_strips 4/4 · wilds_debris_ground 5/5 · wilds_falling_group 10/10 · wilds_far_grass 8/8 · wilds_far_groves 11/11 · wilds_flora_blanks 9/9 · wilds_flora_cells 2/2 · wilds_flora_index 3/3 · wilds_flora_sweep 14/14 · wilds_flower_picker 6/6 · wilds_foliage 4/4 · wilds_fort_layout 5/5 · wilds_grass 7/7 · wilds_grass_cuts 7/7 · wilds_hull_forge 11/11 · wilds_impostors 6/6 · wilds_loose_piece 8/8 · wilds_near_detail 5/5 · wilds_place_walls 11/11 · wilds_places 16/16 · wilds_places_world 8/8 · wilds_plant_fade 8/8 · wilds_remnants 6/6 · wilds_river_flow 6/6 · wilds_roads 6/6 · wilds_scar_draft_fire 3/3 · wilds_scar_drafts 17/17 · wilds_scar_fire 5/5 · wilds_scar_joined_plants 2/2 · wilds_scar_joins 3/3 · wilds_scar_late_draft 2/2 · wilds_scar_off_thread 1/1 · wilds_scars 19/19 · wilds_scene 2/2 · wilds_spell_marks 8/8 · wilds_streamer 11/11 · wilds_thin_crown 14/14 · wilds_tile_cut_masks 4/4 · wilds_tree_cut 3/3 · wilds_tree_falls 4/4 · wilds_village 14/14 · wilds_world 8/8 · window_glass 3/3 · wolf_grey 3/3 · world_edge 4/4 · world_life 12/12 · world_map 8/8 · wrist_snap 1/1

</details>

## Queda no OpenGL (aberta)

Só com `--rendering-method gl_compatibility`; no Vulkan (llvmpipe) o ferro com duas armas passou 5 de 5. Vestir ou tirar algo com a mochila aberta às vezes derruba o Godot:

    ERROR: FATAL: Index p_index = 0 is out of bounds (size() = 0).
       at: get (./core/templates/cowdata.h:197)
    handle_crash: Program crashed with signal 4

O rastro é só de C++, na thread de desenho. Rodadas (quedas/total):

| Caso | Quedas |
|---|---|
| este ramo, ferro com duas armas | 3/3 |
| este ramo, vestir e tirar 60 vezes | 1/2 |
| o mesmo, sem desenhar o boneco | 2/3 |
| o mesmo, com `HeroStage.mirror` desligado | 1/5 |
| o mesmo, com `--render-thread safe` | 0/5 |
| este ramo, só redesenhar a mochila, sem vestir | 0/3 |
| este ramo, vestir com a mochila fechada (1 vez) | 0/3 |
| `main` antes dos níveis, vestir e tirar 60 vezes | 0/4 |

Leitura: parece corrida da thread de desenho separada (`driver/threads/thread_model=2` em `project.godot`, que o Godot marca como experimental), e não o boneco, pois cai com ele desligado. Não está provado. A `main` não caiu em 4, então algo deste ramo a torna mais provável. Próximo passo: repetir na `main` com mais rodadas e, no ramo, trocar a tela por partes (grade, lugares, totais).

O erro `Condition "p_image.is_null() || p_image->is_empty()" is true` (`texture_storage.cpp:1617`) já existe na `main`: apareceu em 4 de 9 rodadas lá. Não derruba nada.

## Falta, em ordem

1. Dono testar no PC, com placa de vídeo.
2. Abrir o PR para a `main` (texto abaixo).
3. Depois que `combate/duas-armas` entrar: ligar a constante, passar `has_off_blade` a `WeaponPoses.hold_of` em `HeroStage._hold` e mostrar o dano da mão esquerda.
4. Queda no OpenGL, acima: aberta. Não investigada nesta rodada; o jogo usa Vulkan.
5. Sabido, não mexido: com a pegada de duas mãos, o dano é o das duas, mas o boneco continua com a espada numa mão e o escudo na outra (mostra o que está equipado, não a pegada).

## Texto para o PR

Title: `Inventory: the hero's own figure dresses as you equip`

> - The bag shows the hero himself on a stage of his own. He puts on and takes off each piece the moment it is equipped, with the game paused; drag to turn him.
> - Clicking a place of the body shows only what goes in it. The arrows reach the places too.
> - The damage shown is what a creature takes, with level, strength and the current grip.
> - Worn gear cannot be thrown away; Enter or a double click eats food.
> - Weapons in the left hand stay hidden behind `WornGear.LEFT_HAND_TAKES_WEAPONS` until the dual-wield branch lands.

## Registro das rodadas

- **Rodada 1 (nuvem, 22/12 00:00 UTC):** juntou a `main` (`6bdd5624`); testou os 5 acertos; achou e corrigiu o dano velho depois de trocar de equipamento (`37d917d7`); argumento `--focus=LUGAR` em `inventory_shots.gd` para o print do teclado. Mochila: 11 arquivos, 109 testes, 0 falhas. Suíte: 2181 testes, 0 falhas. O commit `37d917d7` saiu com o autor "Claude", não com a identidade do repositório; não foi refeito porque isso pediria force-push.

## Comandos

Godot 4.7.2, na raiz do projeto. A primeira vez pede importação:

    godot --headless --audio-driver Dummy --path . --import
    godot --headless --audio-driver Dummy --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/unit/test_inventory_places.gd -gexit

Arquivos da mochila: `test_shown_damage`, `test_two_weapons`, `test_inventory_places`, `test_hero_stage`, `test_inventory`, `test_inventory_bag`, `test_inventory_sounds`, `test_inventory_in_game`, `test_outfit_in_game`, `test_equipment`, `test_shop_screen`.

Print (sem GPU: `mesa-vulkan-drivers` e `VK_ICD_FILENAMES=/usr/share/vulkan/icd.d/lvp_icd.json`; 1 a 2 min cada):

    xvfb-run -a -s '-screen 0 1920x1080x24' godot --path . --audio-driver Dummy --rendering-driver vulkan --resolution 1920x1080 tests/shots/inventory_shots.tscn -- --shot-out=/tmp/a.png --view=bag --wear=elmo_ferro,peitoral_ferro --off=adaga --place=OFF_HAND --choose=machado --shot-delay=4

A primeira vez compila os shaders e pode levar uns 4 min. `--focus=BODY` põe o teclado num lugar do corpo. `--off` liga sozinho a arma na esquerda. Outros argumentos no topo de `tests/shots/inventory_shots.gd`.

## Armadilhas

- gdformat embaralha comentários quando um dicionário tem lambda de várias linhas: olhar o diff depois de formatar.
- Limites: 100 colunas, 500 linhas por arquivo (`item_catalog.gd` tem 497, `inventory_screen.gd` 485), 20 funções públicas (`inventory.gd` está no limite).
- `WeaponMounts.mount_both` some em `combate/duas-armas`; o boneco já usa `WeaponMounts.mount`.
- Não commitar `.import` alterado por efeito colateral.
- Não mexer em `weapon_hands.gd`, `weapon_poses.gd` nem em `features/combat`: são do ramo das duas armas.
