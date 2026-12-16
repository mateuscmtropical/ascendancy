# Bastão: otimizar as magias (corte, bola de fogo, explosão)

Ramo `perf/magias` (saiu de `origin/main` em `b5b5b964`). Passado em 15/12, no meio do turno 1.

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

## O que foi medido antes (turno 1)
**Nada.** Nenhum número novo saiu deste turno. O turno foi gasto lendo as skills, importando o
projeto na worktree (~10 min, sem erro de script) e esperando a máquina: havia uma suíte GUT de
outro agente rodando desde 20:07 e outro agente segurava a trava da placa (`gpu_lock`) tirando
prints. A ordem de parar chegou antes de a trava ser pega.

O único número que existe é o histórico antigo de `docs/fps_padrao.csv` (rodada `folhas`,
03/12, outro commit, **não serve de base**): corte 76 fps / pior segundo 74; bola de fogo 72 / 65;
explosão carga 71 / 56, estouro 51 / 34, depois 95 / 82. Refazer a base no commit de hoje.

## O que mudou no código
Nada. Este arquivo é a única mudança do ramo.

## O que falta (tudo)
1. Base limpa: `bash tools_src/fps_standard.sh base` (precisa de `tools/` na pasta; numa worktree
   sem `tools/`, copiar o `tools_src/fps_bench.sh` trocando `GODOT=` por caminho absoluto).
2. Perfil por função das três magias na mata (`--start=-1280,-768 --heading=0 --stand --sweep=0`),
   com `profile_functions.py` + `play_bench_phases.patch` (skill `performance`):
   - corte e bola de fogo: `--cleave=3,1.5 --fireball=9,2 --seconds=18`
   - explosão cheia: `--spell=3,22 --seconds=40`
3. Tabela dos 3 a 5 maiores custos (script, desenhos, GPU) e plano por item, devolvidos ao dono
   antes de mexer.
4. Só então otimizar, uma coisa por vez, medindo de novo, com teste que conta chamadas.

## Alvos que faltam no perfilador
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

## Suspeitas tiradas da leitura do código (NÃO medidas; conferir no perfil antes de mexer)
- `CleaveSpell._send_blade` instancia `cleave_effect.tscn` no instante do golpe, uma por trecho
  do risco; `CleaveEffect._burst_at` faz `_hit.duplicate()` (3 `GPUParticles3D`) + `Decal` e
  torna as partículas visíveis ali: é o caso "partícula que passa a visível espera a thread de
  desenho" da skill `performance`. Candidato a estoque pronto durante a carga.
- O corte chama `Destruction.strike` por trecho de 5 em 5 por lâmina, e cada um corre
  `call_group(take_world_impact)` (grama, talho, plantas): ver se `_cut_slope`/`prepare_blast`
  repete trabalho por trecho.
- `FireballTrail._look_down` a cada passo do voo: `ScorchTrail.place` (um `Decal` por trecho),
  `burn_along` em cada grama, `dig_groove` + `ignite` no chão de cratera e `_burn_plants_along`.
  É o voo, não o estouro, que parece concentrar o trabalho da bola de fogo.
- `Fireball._play_burst` mexe em 3 `ParticleProcessMaterial` e reinicia 5 emissores no estouro.

## Armadilhas
- A worktree local não tem `tools/` (regra: sem link nem cópia); os scripts `fps_standard.sh`,
  `fps_bench.sh` e `bench_ab.sh` usam `tools/...` relativo.
- `bench_ab.sh` limpa a worktree (`git clean`): nunca apontar para a de trabalho.
- PC compartilhado: pegar `gpu_lock` antes de medir; suíte GUT de outro agente suja o fps mesmo
  sem usar a placa (CPU a 56%). Rodada suja se vê nos primeiros segundos parados.
- Na nuvem (sem placa) só vale tempo de script sem tela e contagem de desenhos pelo Vulkan por
  software; fps só no PC alvo. Não afirmar ganho de fps a partir da nuvem.
- `tests/unit/test_creature_balance.gd` não pode mudar de resultado.
