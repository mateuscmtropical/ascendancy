---
name: fps-bench
description: Medir fps jogando de verdade (correr no mundo aberto, magias em área destruível de perto e de longe) e comparar base x mudança em um comando. Use antes e depois de qualquer otimização ou mudança que pese na GPU/CPU (shader, mundo, efeitos, sombra).
---

# Medir fps rápido

Um comando, um lançamento do jogo, ~4 min, todos os cenários:

```
env BENCH_SCENE=res://tests/shots/play_bench.tscn bash tools_src/fps_bench.sh --scenarios=all
```

Comparar base e mudança (as duas na mesma condição da máquina, uma depois da outra, ~8 min):

```
tools_src/fps_compare.sh <pasta_base> <pasta_mudanca>
```

Base = worktree limpa no commit antes da mudança (`git worktree add ../base <commit> --detach`,
junction `tools` para o `tools` do checkout principal, copiar `.godot`). Apagar depois (skill
godot-run / regra de limpeza: desfazer a junction antes do `git worktree remove`).

## Cenários (`SCENARIOS` em tests/shots/play_bench.gd)
| Nome | O que faz | Olhar |
|---|---|---|
| `ruinas_magias` | parado a 25 m de uma casa em ruínas: corte (2 s), bola de fogo (6 s), explosão cheia (10 s) | fps antes da explosão; `worst_ms` = travão do estrondo |
| `mundo_correndo` | corre a oeste fora da vila, câmera girando 35° | fps médio e `low1`; meta >80 |
| `mundo_explosao` | corre ao sul e solta a explosão de longe (cai a 25 m, na mata) | travão e fps do fogo/fumaça depois |

Saída: `BENCH <cenário> fps= low1= gpu_med_ms= cpu_med_ms= worst_ms= calls= tris_m= shadow_calls=`
e `BENCH <cenário> timeline [...]` = fps de cada segundo (mostra onde cai).
`gpu_med_ms` > `cpu_med_ms` = gargalo na GPU.

## Achar o gargalo
Técnicas, armadilhas e perfilador por função: skill `performance`.
- `--disable=shadows,ssao,glow,fog,volumetric` desliga um custo da luz.
- `--hide=Grass,FarTrees,...` esconde filhos diretos da vila.
- `--no-shadow=WildsStreamer` tira a sombra de tudo embaixo de um filho; `--no-shadow-mesh=FloraTree,Ground` tira pelo nome da malha.
- `--scenarios=mundo_correndo` roda um só; `--seconds=` encurta.

## Regras
- GPU sozinha: nada de outro Godot, Blender, vídeo ou jogo aberto. Dois benches juntos = número errado.
- O `fps_bench.sh` imprime `BENCH gpu temp_max= clock_min_mhz=` da rodada: fps caindo pela metade no mesmo código com clock baixo = GPU limitada (energia/temperatura), não a mudança. Compare rodadas com clock parecido; sem espera de esfriar.
- **Rodada suja se vê antes da magia.** Se os primeiros segundos (parado, sem efeito) já estão longe dos de sempre, a máquina estava ocupada, quente ou na bateria: a rodada vai fora, das duas versões. Na dúvida, rodar junto `performance/scripts/machine_noise.ps1 -log <txt> -stop <arquivo>` (quem usa o processador, relógio e temperatura da placa, tomada; para quando o arquivo aparece).
- **Inverter a ordem** quando a segunda versão sai sempre pior: o notebook esquenta ao longo da medida (87 °C) e quem roda por último perde. Só vale a diferença que se repete nas duas ordens. Esperar uns 4 min depois de rodar a suíte.
- 2 rodadas bastam para mudança pequena; mais só com resultado apertado.
- Nunca comparar com número de outra sessão. Sempre base e mudança em seguida (`fps_compare.sh`).
- Sem APPDATA o Godot desliga o cache de shader e aparecem travões falsos; o `fps_bench.sh` já acerta isso.
- Não medir enquanto um ajudante (agy) ainda edita a worktree.
- "not settled (horizon=false)" é normal: o relevo distante refaz em volta do jogador; mede assim mesmo.
- Ganho só vale sem perda visual: print antes/depois na visão do jogador + recortes (skill godot-run).
