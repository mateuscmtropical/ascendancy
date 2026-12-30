# P63: gráficos em padrão AAA

Turno 1, parado em 22/12 a pedido. Nada foi visto na placa nem medido em fps. Custos abaixo são ESTIMATIVA.

## Levantamento

`python tools_src/survey_materials.py [--list] [--json saida.json]`. Lê os arquivos, sem abrir o Godot; material
montado por script em jogo fica fora. Cada célula: materiais com a falha / parte dos triângulos do lugar.
"Material" conta por modelo (o mesmo nome em dois modelos conta duas vezes).

| lugar | materiais | triangulos | sem_normal (mat / % tri) | sem_roughness (mat / % tri) | cor_chapada (mat / % tri) | cor_so_no_vertice (mat / % tri) | metal_liso (mat / % tri) |
|---|---|---|---|---|---|---|---|
| heroi | 108 | 326019 | 77 / 57% | 87 / 59% | 57 / 45% | 8 / 5% | 34 / 26% |
| chefes | 58 | 77902 | 58 / 100% | 58 / 100% | 56 / 99% | 2 / 1% | 20 / 52% |
| bichos | 19 | 138171 | 11 / 25% | 18 / 71% | 4 / 15% | 6 / 7% | 3 / 9% |
| efeitos e escombros | 26 | 57524 | 11 / 24% | 26 / 100% | 0 / 0% | 0 / 0% | 0 / 0% |
| masmorra | 43 | 145925 | 25 / 15% | 25 / 15% | 0 / 0% | 25 / 15% | 0 / 0% |
| mundo aberto: cidade de vidro | 353 | 1935794 | 204 / 24% | 278 / 99% | 0 / 0% | 95 / 6% | 38 / 2% |
| itens | 44 | 40042 | 44 / 100% | 44 / 100% | 44 / 100% | 0 / 0% | 0 / 0% |
| mundo aberto: natureza | 42 | 76325 | 34 / 66% | 42 / 100% | 0 / 0% | 7 / 13% | 0 / 0% |
| mundo aberto: tumulo | 33 | 123946 | 10 / 21% | 33 / 100% | 0 / 0% | 10 / 21% | 2 / 0% |
| mundo aberto: acampamento | 90 | 116430 | 31 / 13% | 90 / 100% | 0 / 0% | 28 / 11% | 22 / 11% |
| vila | 846 | 3015763 | 528 / 68% | 799 / 99% | 123 / 6% | 350 / 56% | 92 / 16% |
| armas | 26 | 10546 | 26 / 100% | 26 / 100% | 7 / 12% | 11 / 61% | 13 / 58% |
| TOTAL | 1688 | 6064387 | 1059 / 49% | 1526 / 94% | 291 / 8% | 542 / 31% | 224 / 11% |

Poucos materiais pesam muito: M_TownPaint (985.647 triângulos, 67 modelos) e M_TownMetal (478.156, 62 modelos)
são a maior parte do que não tem normal. Sem mapa de roughness, dez nomes somam 72%: esses dois, haven_stone,
camp_wood, M_TownWood, haven_tile, M_CathedralTrim, haven_paving, M_TownTrim e M_KnightPlate.

```
shaders 3D: 82, com luz: 41
  sem_normal: 17: bird, breakable_block, breakable_block_sooty, butterfly, dove, fireball_sphere, flipbook_smoke, haven_glass, hill_ground, lava_vein, laylight_glass, shopfront_glass, smoke_ball, soot_overlay, water_stream, window_glass, dungeon_lava
  sem_roughness: 3: fireball_sphere, flipbook_smoke, smoke_ball

shader que mexe o vertice, para TAA e motion blur:
  transparente (nunca grava vetor): 17: arc_bolt, cleave_beam, dragon_aura, dragon_halo, fireball_sphere, fireball_swirl, fireball_wind, flame_ribbon, flipbook_smoke, hail_hop, lava_bolt, light_shaft, rain, smoke_ball, spark_streak, storm_bolt, water_stream
  TIME (vetor certo): 10: bird, blade_energy, blast_ground, boitata_crest, butterfly, dove, dragon_body, falling_leaf, karma_crystal, karma_crystal_outline
  nao mexe: 44: blast_ring, boitata_body, breakable_block, breakable_block_sooty, cleave_crescent, cleave_flash, dragon_solid, ember_spark, fire_pillar, fireball_orb, flame, grass_flame, haven_glass, hill_ground, inner_glass, lava_mark, lava_mark_flame, lava_vein, laylight_glass, light_wall, magic_circle, river_water, river_water_far, ruin_stone, shopfront_glass, smoke, smoke_puff, soot_overlay, sooty_standard, sooty_standard_two_sided, tree_bark_falling, tree_impostor, water, water_fountain, wilds_ground, wilds_ground_opaque, window_glass, boss_fog, dungeon_lava, blow_mark, creature_burn, creature_flash, creature_saddle, lock_dot
  misto: TIME e global de script: 9: far_grass, foliage_canopy, foliage_canopy_fading, foliage_canopy_falling, foliage_canopy_solid, foliage_canopy_solid_sooty, foliage_canopy_sooty, grass_blades, wilds_scar
  so global ou uniform de script: 2: boss_stack_bar, creature_bar

scripts que montam material padrao em jogo (fora da conta): 27: features/barrow/barrow_basket.gd, features/combat/blade_trail.gd, features/combat/dragon_effect.gd, features/combat/hit_sparks.gd, features/destruction/blast_debris.gd, features/destruction/sooty_materials.gd, features/floor/dungeon_surfaces.gd, features/floor/knight_model.gd, features/floor/knight_rage.gd, features/hub/tavern_lute.gd, features/inventory/hero_stage.gd, features/inventory/quick_use_wheel.gd, features/mobs/armor_spells.gd, features/mobs/creature_arrow.gd, features/mobs/creature_body.gd, features/mobs/creature_vanish.gd, features/mobs/fall_dust.gd, features/mobs/living_armor_model.gd, features/player/coin_stain.gd, features/player/weapon_mounts.gd, features/town/glasshaven_kite.gd, features/ui/level_up_glow.gd, features/water/water_splashes.gd, features/wilds/air_motes.gd, features/wilds/wilds_painted_mesh.gd, features/wilds/wilds_place_models.gd, features/wilds/wilds_tree_cut.gd
```

Shader sem normal nem sempre é defeito: vidro, fumaça e fogo entram na lista.

## O que o Godot 4.7.2 dá (documentação e código da versão 4.7.2)

- **TAA**: pronto (`use_taa`). Rastro esperado em material transparente (magia, fumaça, água: não grava vetor) e
  em vértice movido por uniform ou global de script. Vento por TIME na relva tem vetor certo. O manual avisa de
  defeito em partícula e malha com esqueleto.
- **Motion blur**: não existe no motor. Pede CompositorEffect com `needs_motion_vectors`; roda antes do TAA e do tonemap.
- **Sombra de contato**: não existe no 4.7 (a documentação "stable" já é a 4.8, que tem). Feita com CompositorEffect;
  se o jogo subir para o 4.8, usar a dele.
- **SSR**: pronto (`ssr_enabled`), meia resolução por padrão. Não reflete transparente; só rende com roughness feito.
- **Tonemap**: Filmic, ACES e AgX prontos. Hoje Filmic com white 1.4, que estoura o claro (o manual sugere 6 ou mais).
- **IBL**: já vem do céu do jogo (incremental, 128 px). Falta ReflectionProbe em masmorra e mundo aberto.

## Plano, por ganho visível por milissegundo

| ordem | parte | custo estimado | risco para o estilo |
|---|---|---|---|
| 1 | tonemap: white maior, depois AgX contra Filmic | perto de 0 ms | lavar as cores vivas |
| 2 | normal e roughness nos 10 materiais que mais pesam, depois armas e itens | até 0,3 ms | ruído na pintura |
| 3 | céu a 256 px e ReflectionProbe (UPDATE_ONCE) nas masmorras | até 0,3 ms | baixo |
| 4 | TAA com SMAA, ligado no menu | 0,3 a 0,8 ms | rastro e borrão no contorno |
| 5 | sombra de contato | 0,3 a 0,8 ms | sujar a sombra colorida |
| 6 | motion blur | 0,5 a 1 ms | esconder aviso de golpe |
| 7 | SSR em piso molhado ou polido | 0,8 a 2 ms | brilho fora do estilo |

Prova de cada uma: foto do mesmo lugar e hora, antes e depois (vila, mata, masmorra, inventário), vídeo em movimento
para 4 e 6, e fps com 3 gravações e mediana. A mata já marcava 86 e 81 fps em 03/12, abaixo da meta de 100.

## Onde parou

- Feito, no menu e desligados por decisão do dono (23/12): TAA e motion blur (`features/sky/motion_blur.gd`).
- Feito e ligado: **sombra de contato** do sol e da lua (`features/sky/contact_shadow.gd`), própria, pela profundidade
  já desenhada, até 32 m. Com MSAA roda depois dos transparentes, porque a imagem só fica pronta lá. Limite: escurece
  um pouco também o que já está na sombra, e só vê o que está na tela.
- Feito, no menu e desligado: **reflexo de tela** (`ssr_enabled`). Aparece em vidro, metal e pano liso.
- Quem põe os efeitos no mundo e conta onde está a luz é `features/sky/world_compositor.gd`.

Custo na T4 em 1080p, opções do dono, tempo de placa por quadro:

| lugar | sem os dois | sombra de contato | reflexo |
|---|---|---|---|
| mata | 12,9 a 13,1 ms | 13,6 ms | 13,9 ms |
| rua, andando | 8,8 a 8,9 ms | 9,2 ms | 9,5 ms |
| rua, parado | 7,1 ms | 7,5 ms | 7,8 ms |
| avenida, andando | 8,4 a 8,5 ms | 8,9 ms | 9,2 ms |
| avenida, parado | 5,6 a 5,7 ms | 6,1 ms | 6,3 ms |

Incerto: o style-bible proíbe AgX/ACES como padrão, normal no rosto e pedra sem roughness; conferir com a regra nova.
