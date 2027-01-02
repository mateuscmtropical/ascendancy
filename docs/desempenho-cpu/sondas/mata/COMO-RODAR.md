# Sonda de mata com população fixa (somente QA)

No checkout que deseja medir, copie os quatro arquivos `.gd.txt` / `.tscn.txt` deste diretório para `tests/shots/` **removendo só o sufixo `.txt`**. Os arquivos documentais não são importados pelo Godot até você copiá-los. Eles derivam do roteiro de CPU que o próprio jogo já traz; não substituem scripts de produção. Godot 4.7.2 oficial, Linux. Importe o projeto usando seus arquivos licenciados e o mesmo cache/configuração em ambos os lados. Use um diretório de usuário vazio/diferente em cada processo. Não use este benchmark para avaliar áudio musical, GPU, VRAM nem tela renderizada.

Exemplo em cada checkout, com a mesma afinidade de quatro núcleos e nenhum outro processo pesado em paralelo:

```sh
scratch=$(mktemp -d)
mkdir -p "$scratch"/{config,data,cache,runtime}
chmod 700 "$scratch/runtime"
HOME="$scratch" XDG_CONFIG_HOME="$scratch/config" XDG_CACHE_HOME="$scratch/cache" \
  XDG_DATA_HOME="$scratch/data" XDG_RUNTIME_DIR="$scratch/runtime" \
  taskset -c 0-3 godot --headless --render-thread safe --audio-driver Dummy --fixed-fps 60 \
    --path . res://tests/shots/fixed_population.tscn -- --out="$scratch/cpu.json" \
    >"$scratch/godot.log" 2>&1
```

Rode **base, candidata, candidata, base**. Preserve as quatro saídas JSON e logs; não selecione apenas a melhor execução. A sonda exige 4 GiB livres antes de montar o Hub, tem limite de 180 s por espera de streaming e usa 480 passos por exposição. No executor de lote que rode a cena, aplique também um limite de tempo e memória para todo o processo. Na avaliação registrada: cores 0–3; máximo de 8 min por processo e proteção se a memória livre caísse abaixo de 350 MiB. Não usar o mesmo checkout em revisão/importação enquanto outra instância roda.

- `CONTROL census`: estado dos 45 atores prescritos e censo global antes/depois, incluindo as espécies extras do mundo real. Exigir posições, vida, vizinhos e humor iguais inicialmente.
- `CONTROL state`, `CONTROL wait`: localização, chunks, tiles, nós, alvos e assentamento. `CONTROL relocation` destaca movimentos >100 m entre ticks; a sonda livre original não recolhia o tick de teleporte.
- `CONTROL clocks`: user/sys em ticks do Linux (use `getconf CLK_TCK`); /proc/self/schedstat é apenas o thread principal. `BENCH cpu`: tempo de parede dos quadros, p99, pior e fase física. Não equivale a FPS de GPU.
- A sonda de população fixa **não representa jogo livre**. O jogador foi ancorado e os presentes não perdem HP; IA, pathing, física, animações e terreno continuam. Outras criaturas nativas podem permanecer na cena e constam no censo global.
