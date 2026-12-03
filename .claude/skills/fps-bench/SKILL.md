---
name: fps-bench
description: A medição padrão de fps (um comando, roteiro fixo na mata mais densa com corrida, golpes e as três magias de perto, contra a meta e a rodada anterior) e o medidor avulso para achar a causa. Use antes e depois de qualquer otimização ou mudança que pese na GPU/CPU (shader, mundo, efeitos, sombra).
---

# Medir fps

## A medição padrão (a única que se compara entre versões)
Um comando, sempre o mesmo roteiro, num lançamento só, ~3 min, 1080p:

```
bash tools_src/fps_standard.sh [nome da rodada]
```

Rodar em segundo plano, **uma vez antes e uma depois** de cada mudança que pese. Sai uma tabela com
cada etapa ao lado da rodada anterior e da meta, e a rodada fica em `docs/fps_padrao.csv` (vai no
commit: é o histórico). Meta no **pior segundo** de cada etapa: 100, e 80 na explosão.

| Etapa | O que faz |
|---|---|
| `vila`, `morro` | 8 s dando uma volta inteira com a câmera na praça e no morro íngreme (770, −217) |
| `mata_parado`, `mata_correndo` | mata mais pesada do mapa (−1280, −768); corre 15 s girando a câmera |
| `soco_e_chute`, `corte`, `bola_de_fogo` | alternando golpes; as duas magias de carga cheia batem a ~12 m |
| `explosao_carga`, `_estouro`, `_depois` | explosão de 22 s no ponto mais perto que o jogo deixa; 10 s do estouro e 15 s depois. Fica por último: destrói a mata |

Hora do dia, raios e clima são fixos. O roteiro está em `tests/shots/standard_bench.gd`; mudar lugar,
ordem ou tempo quebra a comparação com o histórico, então só com motivo e começando outro csv.
Diferença abaixo de ~5 % pode ser só a placa quente: repetir antes de acreditar.
Ele diz **onde** caiu. O **porquê** é outra medida, só na etapa ruim: `play_bench` avulso naquele lugar
(abaixo), `--costs` (quanto custa cada parte do mundo) ou o perfilador (skill `performance`).

## Medidor avulso
```
env BENCH_SCENE=res://tests/shots/play_bench.tscn bash tools_src/fps_bench.sh --start=x,z --heading=graus --stand --sweep=0 --seconds=20 [--spell=3,24]
```
Saída: `BENCH play fps= low1= gpu_med_ms= cpu_med_ms= worst_ms= calls= tris_m= shadow_calls=` e
`BENCH play timeline [...]` = fps de cada segundo. `gpu_med_ms` > `cpu_med_ms` = gargalo na GPU.

## Achar o gargalo
Técnicas, armadilhas e perfilador por função: skill `performance`.
- `--disable=shadows,ssao,glow,fog,volumetric` desliga um custo da luz.
- `--hide=Grass,FarTrees,...` esconde filhos diretos da vila.
- `--no-shadow=WildsStreamer` tira a sombra de tudo embaixo de um filho; `--no-shadow-mesh=FloraTree,Ground` tira pelo nome da malha.
- `--costs` com `--stand`: esconde e congela uma parte do mundo por vez e imprime o que cada uma custa.

## Regras
- GPU sozinha: nada de outro Godot, Blender, vídeo ou jogo aberto. Dois benches juntos = número errado.
- O `fps_bench.sh` imprime `BENCH gpu temp_max= clock_min_mhz=` da rodada: fps caindo pela metade no mesmo código com clock baixo = GPU limitada (energia/temperatura), não a mudança. Compare rodadas com clock parecido; sem espera de esfriar.
- **Rodada suja se vê antes da magia.** Se os primeiros segundos (parado, sem efeito) já estão longe dos de sempre, a máquina estava ocupada, quente ou na bateria: a rodada vai fora, das duas versões. Na dúvida, rodar junto `performance/scripts/machine_noise.ps1 -log <txt> -stop <arquivo>` (quem usa o processador, relógio e temperatura da placa, tomada; para quando o arquivo aparece).
- **Inverter a ordem** quando a segunda versão sai sempre pior: o notebook esquenta ao longo da medida (87 °C) e quem roda por último perde. Só vale a diferença que se repete nas duas ordens. Esperar uns 4 min depois de rodar a suíte.
- 2 rodadas bastam para mudança pequena; mais só com resultado apertado.
- Nunca comparar com número de outra sessão. Base e mudança em seguida, na mesma condição da máquina.
- Sem APPDATA o Godot desliga o cache de shader e aparecem travões falsos; o `fps_bench.sh` já acerta isso.
- Não medir enquanto um ajudante (agy) ainda edita a worktree.
- "not settled (horizon=false)" é normal: o relevo distante refaz em volta do jogador; mede assim mesmo.
- Ganho só vale sem perda visual: print antes/depois na visão do jogador + recortes (skill godot-run).
