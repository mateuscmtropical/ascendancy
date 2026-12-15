# Bastão: otimizar as magias (corte, bola de fogo, explosão)

Ramo `perf/magias` (saiu de `origin/main` em `b5b5b964`). Passado em 15/12, no meio do turno 1.

## Pedido do dono (15/12)
"Otimizar as magias de corte e bola de fogo, pois acho que os efeitos delas estão muito pesados
(explosão, destruição de terreno, e todos os outros)". Sem perder nada da imagem: muda-se como o
trabalho é feito, nunca quanto se vê. Meta: 100 fps em 1080p e 80 no pior segundo da explosão
(i7-11800H + RTX 3060 Laptop). Ganho só vale com número medido antes e depois.

## O que foi medido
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
