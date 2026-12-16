# Bastão: otimizar as magias (corte, bola de fogo, explosão)

Ramo `perf/magias` (saiu de `origin/main` em `b5b5b964`). Última rodada: 16/12, nuvem (sem placa).

## Estado
Medido e com quatro mudanças no corte, todas com teste. **Nenhuma tem fps medido: falta medir fps
no PC do dono para cada uma** (`bash tools_src/fps_standard.sh`, etapas `corte` e `bola_de_fogo`,
antes em `b0245264` e depois em `de979e43`).

| Commit | O que mudou | Medido aqui (script, sem tela) | Falta |
|---|---|---|---|
| `37cf46a0` | Talho do corte varre só as amostras debaixo da pegada da lâmina (antes: o quadrado em volta da diagonal dela) | `cut_trench` no corte riscado: 105 → 73 fatias; 379 → 213 ms na mesma máquina | fps no PC do dono |
| `37cf46a0` | **Defeito achado e corrigido**: na encosta o talho pintava de terra queimada cerca de metade das amostras do quadrado em volta da lâmina, fora da faixa dela (a altura voltava arredondada de um `Vector3` e "descia" 0,0000001 m). No teste, 1042 amostras fora da lâmina eram tocadas; agora 0 | teste `test_ground_the_blade_never_reaches_is_neither_dug_nor_burnt` | **foto no PC: o corte na encosta deixa de sujar de terra o quadrado em volta do talho. É mudança que se vê** (o CLAUDE.md diz "fora da faixa nada muda", por isso tratei como defeito). Se o dono gostava da terra em volta, dizer |
| `d1c1aa4a` | Eixos e plano da lâmina contados uma vez por trecho (`TrenchBlade`), não por amostra | 213 → 192 ms na mesma máquina (10%); chão igual byte a byte em 9 lâminas | fps no PC do dono |
| `7e2e65a0`, `de979e43` | Lâminas do corte prontas na cena antes do golpe (`CleaveEffectStock`, 6 = uma por lâmina do risco mais largo, **número do Claude, dono não escolheu**), montadas uma lâmina ou um estouro por passo de física; nenhuma partícula troca de visível no golpe nem no que a lâmina cruza | quadro do golpe: `CleaveSpell._slash` 2,1 → 0,35 a 0,7 ms (deitado) e 5,8 → 0,8 a 0,9 ms (riscado); estouro no que a lâmina cruza 1,16 → 0,32 ms; nós criados no pico do riscado +233 → +193. Custo: +217 nós parados na cena o tempo todo e até 2,9 ms num passo da carga ao montar uma lâmina | fps no PC do dono, e **vídeo do corte deitado e do riscado** (o que aparece não devia mudar; aqui não dá para ver). A espera da thread de desenho não se mede sem placa |

Tempos entre rodadas diferentes variam muito aqui: depois de um reinício do contêiner a máquina
ficou mais lenta (função em que não mexi, `BlastGroundBody.follow`, foi de 80 para 96 ms) e a
última rodada inteira (`de979e43`) deu `cut_trench` 272 ms em 73 fatias. Firme é a contagem
(105 → 73 fatias, as mesmas 51 chamadas de golpe); o ganho de tempo do talho fica entre 28% e 49%
conforme a rodada. **A média do quadro e o pior segundo do corte riscado não melhoraram de forma
que se separe do ruído** (10,8 ms antes; 8,5 e 11,5 ms depois, em máquinas diferentes): o que
sobra na fila é o mesmo talho mais as plantas e a colisão. Medidas inteiras em
`docs/auditoria/medidas/`.

Testes: `test_trench_sweep.gd` 5/5, `test_cleave_effect_stock.gd` 8/8, `test_cut_trench.gd` 17/17,
`test_cleave_spell`, `test_cleave_drawing`, `test_cleave_ribbon`, `test_spell_feel`,
`test_render_waits`, `test_effect_prewarm`, `test_wilds_scars`, `test_wilds_scar_joins`,
`test_every_test_loads` todos passando.

Suíte inteira em `de979e43` (16 min): 1802 de 1808 passam, 0 erros de script. As 6 falhas:
- Já falham igual no commit base `b0245264` (rodados lá, numa worktree separada): `test_creature_balance`
  (slime com escudo, abaixo), `test_scorch_prewarm`
  (`test_prepared_scorch_mark_textures_match_synchronous_bake_byte_for_byte`),
  `test_trailer4_shots` (`test_the_day_passes_only_once`: "tavern_night goes back in the day") e
  `test_two_hand_clips` (`test_the_empty_hand_swings_with_the_step`, `melee/Run_Armed_Free`).
  Vieram da main; são de outras frentes.
- Falharam só dentro da suíte inteira e passam sozinhos neste ramo (e no base):
  `test_voice_budget` (`test_after_the_gap_the_next_voice_sounds`, depende do relógio) e
  `test_wilds_scene` (`test_player_lands_on_the_generated_ground_and_stays`: erro do renderizador
  falso, `Parameter "m" is null` em `mesh_get_surface_count`; sozinho passou 2 de 2). Não rodei a
  suíte inteira no base para saber se lá também falham em conjunto: **conferir na próxima rodada**.

`test_creature_balance.gd`: 16 de 17. Falha `test_two_slime_groups_bring_down_shield_and_dodge`
("slime guard 4/5 caiu em 42,8 s vida perdida 200"). **Já falha igual no commit base `b0245264`**
(rodado duas vezes numa worktree separada, mesmos números): veio da main, não é desta frente.
Não mexi (é balanço). Avisar a frente dos bichos.

## Próximo passo (em ordem)
1. **PC do dono**: fps antes e depois (acima), vídeo do corte deitado e riscado, foto do talho na
   encosta. Se o estoque de lâminas não der ganho de fps, pesar os +217 nós parados contra ele.
2. **Plantas acertadas com o chão a cada leva de trechos** (`WildsScarPlants.conform_soon` →
   `WildsScarFlora.conform_part`, 121 a 182 ms no corte riscado, hoje o segundo maior custo).
   Cada leva confere **todas** as plantas do chão de cratera, e há uma leva a cada vez que a fila
   chega no acerto entre dois trechos; quanto mais rápido o talho, mais levas (subiu de 121 para
   170 ms quando o talho ficou mais barato). Ideia: o chão guardar o retângulo mexido desde o
   último acerto e a leva conferir só as plantas dentro dele (`_conform_entry` em
   `features/wilds/wilds_scar_flora.gd`). Cuidado: o queimado também muda pela `FireGrid`; o
   retângulo tem de pegar toda mudança de altura e de máscara, senão planta fica no ar.
3. **Subida do chão por trecho** (`WildsScarGround.cut_trench`, fim da função):
   `_height_texture.update` da textura inteira e `_body.follow` (laço em GDScript por todas as
   células, 1,6 ms) a cada um dos 51 trechos. Ideia: acertar só as células da área mexida
   (`BlastGroundBody.cells_over` por retângulo). Cuidado: só vale se nada mais mexeu nas alturas
   sem subir (sulco da bola de fogo `_is_groove_dirty`, cratera em fatias); nesses casos, a subida
   inteira de hoje.
4. **O talho que sobra** (192 ms, ~3 µs por amostra, 8 chamadas de função por amostra; fatia de
   1000 amostras chega a 7 ms contra o teto de 2 ms da fila): é o caso para C++ (GDExtension, já
   aprovado na skill `performance`), ou fatia menor só para o talho (isso espalha, o talho
   apareceria mais tarde: é mudança que se vê, pergunta para o dono).
5. **Relva** (`WildsGrass.cut_along`, 0,6 a 0,9 ms por trecho, 51 trechos): mandar de uma vez os
   trechos do mesmo quadro. Achado: `MAX_CUTS` é 16 e o zigue-zague manda 51 trechos; só os 16
   últimos ficam deitados na relva. Não mexi (muda o que se vê): **pergunta para o dono**.
6. **Bola de fogo**: aqui o script dela é pequeno (ver a medição base). O pior quadro (21 a 25 ms,
   uma vez, na etapa `bola_de_fogo`) não cai em nenhuma função medida: achar com
   `BENCH SLOW`/`BENCH FRAME` do `profile_functions.py` no PC. O resto do peso dela é da placa.
   Suspeitas não medidas: `ScorchTrail` tem um `Tween` por trecho chamando `_cool` todo quadro
   por 12 s (até 96 trechos); `Fireball._set_ball_radius` escreve 5 parâmetros de material de
   partícula por passo de física na carga e no voo.
7. Explosão: não medida nesta rodada (o roteiro `--spells` não a lança; o roteiro inteiro lança).

## Perguntas para o dono
- O corte riscado em zigue-zague manda 51 trechos e a relva só guarda 16 cortes deitados
  (`WildsGrass.MAX_CUTS`): é para todos ficarem deitados?
- Na encosta, o talho deixava terra queimada espalhada no quadrado em volta da lâmina; tirei por
  ser defeito. Confirmar olhando.
- Estoque de 6 lâminas prontas (+217 nós parados): aceitar, se o fps confirmar o ganho?

## Técnicas e de onde vêm
- Estoque de efeitos prontos (object pool): Nystrom, *Game Programming Patterns*, capítulo
  "Object Pool" (o exemplo dele é um sistema de partículas),
  https://gameprogrammingpatterns.com/object-pool.html ; Unreal Niagara, "Pooling Method" do
  `Spawn System at Location` e o "pool priming" por sistema (a documentação avisa que encher o
  estoque de uma vez também trava: daí encher um por passo),
  https://dev.epicgames.com/documentation/unreal-engine/scalability-and-best-practices-for-niagara ;
  Unity, "Use object pooling to boost performance",
  https://unity.com/how-to/use-object-pooling-boost-performance-c-scripts-unity
- Mostrar o efeito antes para não travar na primeira vez: prática corrente no Godot (fórum,
  "Particles huge lag spike on first instance",
  https://forum.godotengine.org/t/particles-huge-lag-spike-on-first-instance/45839); a espera de
  `particles_is_inactive` ao passar a visível é achado deste projeto (skill `performance`), não
  achei fonte de fora que a descreva.
- Varrer só a caixa do que mudou (dirty rectangle) e tirar do laço o que não muda (loop-invariant
  hoisting): técnicas clássicas, sem fonte específica.

## Como medir aqui (nuvem)
Godot 4.7.2 Linux fora do repositório, `--import` (~10 min). Sem `rsync` na máquina. Cópia
descartável do projeto (sem `.git`), nela `EXTRA="<arquivo.gd:função,...>" python3
.claude/skills/performance/scripts/profile_all.py <cópia>`, **`--import` na cópia** (classe nova
sem import dá milhares de `SCRIPT ERROR` e a função some do perfil, parecendo ganho: conferir a
contagem de erros antes de ler número), e
`godot --headless --audio-driver Dummy --fixed-fps 60 --path <cópia> res://tests/shots/headless_bench.tscn -- --spells --out=<saida.json>`
(~3 min). Rodar uma coisa de cada vez: outra suíte junto suja os tempos.

## Pedido do dono (15/12)
"Otimizar as magias de corte e bola de fogo, pois acho que os efeitos delas estão muito pesados
(explosão, destruição de terreno, e todos os outros)". Sem perder nada da imagem: muda-se como o
trabalho é feito, nunca quanto se vê. Meta: 100 fps em 1080p e 80 no pior segundo da explosão
(i7-11800H + RTX 3060 Laptop). Ganho só vale com número medido antes e depois.

## Medição base (16/12, nuvem, sem placa: só tempo de script e contagens)
Roteiro novo `--spells` do bench sem tela (`tests/shots/headless_bench.gd`): na mata (-1280,-768),
corte deitado cheio, corte riscado em zigue-zague cheio (6 lâminas), bola de fogo cheia a 12 m e
bola de fogo cheia rasante (mira a 60 m). Perfil por função com `profile_all.py` numa cópia
descartável (`EXTRA=` com a lista de "Alvos" abaixo). Commit `b0245264`, 4 núcleos, `--fixed-fps 60`.
JSON inteiro em `docs/auditoria/medidas/magias_base_b0245264.json`. Com o perfil ligado os tempos
incham; servem para achar e para comparar na mesma máquina, não são fps.

| Etapa | quadro médio | pior segundo | pior quadro | nós (antes/pico) |
|---|---|---|---|---|
| mata parado | 4,29 ms | 4,38 ms | 6,96 ms | 42512 / 42512 |
| corte deitado | 4,70 | 5,62 | 10,26 | 42513 / 42583 (+70) |
| **corte riscado** | **6,43** | **10,84** | **20,92** | 42553 / 42786 (**+233**) |
| bola de fogo perto | 4,73 | 5,02 | 21,25 | 42714 / 42729 (+15) |
| bola de fogo rasante | 5,21 | 5,81 | 13,23 | 42720 / 42751 (+31) |

### Os maiores custos (tempo de script somado na etapa, a mais que parado)
| # | Onde | Custo medido | Causa lida no código | Plano |
|---|---|---|---|---|
| 1 | Corte riscado: `WildsScarGround.cut_trench` | 379 ms em 105 fatias (3,6 ms cada, pior 7,2); é 2/3 do tempo da fila `WildsScars` (519 ms) | Varre o quadrado em volta da *diagonal* da pegada de cada trecho, amostra por amostra em GDScript (≈10 chamadas de função por amostra), quando a lâmina só cobre uma faixa dele | Varrer só as amostras debaixo da pegada; depois tirar da conta por amostra o que é igual para o trecho inteiro |
| 2 | Corte riscado: subida do chão por trecho (`BlastGroundBody.follow` 80 ms em 51 chamadas, 1,6 ms cada, + textura de alturas inteira 51 vezes) | 80 ms + envio à placa (não medido aqui) | Cada um dos 51 trechos refaz a colisão e reenvia a textura do chão inteiro | Uma subida por quadro, não por trecho |
| 3 | Corte riscado: plantas acertadas com o chão (`WildsScarFlora.conform_part`) | 121 ms em 143 partes | Refeito a cada leva de trechos | Ver se a leva pode ser uma só por corte |
| 4 | Corte: relva (`WildsGrass.cut_along` por trecho) | 41 ms em 51 chamadas (0,8 ms cada); no deitado 3,4 ms em 5 | Cada trecho refaz as máscaras de corte; e só cabem 16 cortes (`MAX_CUTS`), o zigue-zague manda 51 | Mandar os trechos do mesmo quadro de uma vez |
| 5 | Efeito do corte (`CleaveEffect`): nós e esperas da thread de desenho | +70 nós no deitado, +233 no riscado; `_slash` 2,1 ms (deitado) e 5,8 ms (riscado) num quadro só | Uma cena `cleave_effect.tscn` instanciada por lâmina no quadro do golpe; a raiz passa a visível (2 `GPUParticles3D` por lâmina) e cada coisa cruzada faz `_hit.duplicate()` (3 partículas + `Decal`) e acende: é o caso "partícula que passa a visível espera a thread de desenho" | Estoque pronto na carga, partículas visíveis e paradas desde o começo |

Bola de fogo: o script dela é pequeno aqui. Pior chamada `Fireball.explode` 5,0 ms (dela 3,8 ms em
`_mark_surface`, a mancha/cova), `FireGrid._process` 26 a 29 ms somados em 9 s, a carga
(`FireballSpell._physics_process` 19 a 22 ms somados, `set_charge` 9 a 10 ms em 130 chamadas) e o
rastro (`FireballTrail._look_down` 6,5 ms em 8 chamadas, `WildsGrass.burn_along` 11 ms em 14). O
pior quadro de 21 ms da bola perto não aparece em função nossa medida (é do motor ou de função fora
da lista): falta achar. O peso que o dono sente na bola deve estar na placa (partículas,
transparência, luz), que aqui não se mede: **falta medir fps no PC do dono**.

Fora das magias, parado na mata (não é desta frente, fica anotado): `Vitals._process` roda 62 vezes
por quadro (61 ms em 7 s), `FootstepPlayer._physics_process` 47 por quadro (63 ms),
`AnimalSounds._physics_process` 59 por quadro (27 ms).

## Alvos do perfilador (passar em EXTRA)
`TARGETS` de `profile_functions.py` só cobre a explosão. O regex dele não pega `static func`
(`Destruction.strike` é estática): aceitar `^(static )?func` e repetir o `static` no invólucro.
Somar (caminhos a partir de `features/`):

```
combat/cleave_spell.gd _slash _send_blade _fly_ribbon _sights_of_stroke _blade _reach_of
destruction/cleave_effect.gd play _physics_process _burst_where_it_crosses _burst_at _lay_dust_on_ground
destruction/cleave_ribbon.gd play _draw_at
destruction/destruction.gd strike find_pieces_in_reach _release_supported _play_strike_sound play_sound_at shake_cameras
combat/fireball.gd explode _play_burst _mark_surface _shape_sphere _grow launch set_charge
combat/fireball_trail.gd open_ground finish advance _look_down _burn_plants_along _dig_groove
combat/fireball_path.gd first_hit
combat/fireball_spell.gd _process _throw _physics_process
wilds/wilds_spell_marks.gd _cut_grass _cut_slope _mark_fireball ignite dig_groove settle_groove open_groove
wilds/wilds_breakables.gd take_world_impact _cut_tree _part_tree _hit_plant _sweep_away _wipe burn_at
wilds/wilds_tree_cut.gd slice finish stand_in trim
wilds/wilds_scars.gd cut_trench foresee_blast push
wilds/wilds_scar_ground.gd cut_trench dig_groove settle_groove foresee_blast show_blast
wilds/wilds_grass.gd cut_along
wilds/frame_jobs.gd run
destruction/scorch_mark.gd place
destruction/scorch_trail.gd place place_round
destruction/breakable_piece.gd take_impact _launch
```

`release` do corte e da bola e `_send_blade` têm `await`: o invólucro mede só até o primeiro.

## Armadilhas
- A worktree local não tem `tools/` (regra: sem link nem cópia); os scripts `fps_standard.sh`,
  `fps_bench.sh` e `bench_ab.sh` usam `tools/...` relativo.
- `bench_ab.sh` limpa a worktree (`git clean`): nunca apontar para a de trabalho.
- PC compartilhado: pegar `gpu_lock` antes de medir; suíte GUT de outro agente suja o fps mesmo
  sem usar a placa (CPU a 56%). Rodada suja se vê nos primeiros segundos parados.
- Na nuvem (sem placa) só vale tempo de script sem tela e contagem de desenhos pelo Vulkan por
  software; fps só no PC alvo. Não afirmar ganho de fps a partir da nuvem.
- `tests/unit/test_creature_balance.gd` não pode mudar de resultado.

## Registro das rodadas
### 16/12, ~00:00 a 05:00 UTC (nuvem, sem placa)
Commits: `e7731ff6` (roteiro `--spells` do bench sem tela e tabela de custos), `37cf46a0`
(varredura do talho e defeito do arredondamento), `d1c1aa4a` (`TrenchBlade`), `7e2e65a0` e
`de979e43` (estoque de lâminas), mais o deste bastão. Push em `origin/perf/magias`.
Medidas: `docs/auditoria/medidas/magias_base_b0245264.json`, `magias_talho_d1c1aa4a.json`,
`magias_depois_de979e43.json` (esta última depois do reinício do contêiner, máquina mais lenta).
Testes: ver "Estado". O contêiner reiniciou uma vez no meio; nada se perdeu.

### 15/12 (turno 1, PC do dono)
Nada medido nem mudado: skills lidas, projeto importado, máquina ocupada por outros agentes.

