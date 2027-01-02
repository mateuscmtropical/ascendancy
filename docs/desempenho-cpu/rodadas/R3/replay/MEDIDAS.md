### R3: replay de magias e terreno (R2 → R3)

Godot 4.7.2, CPU interna, 49 chunks, semente 4.242. Dois blocos em ordem oposta: R2–R3–R3–R2 e R3–R2–R2–R3. Médias de quatro execuções por versão. O segundo bloco foi definido antes de executá-lo, para conferir a oscilação do primeiro, não para escolher os números mais favoráveis. **Nas oito execuções os cinco estados finais bateram em células em chamas, terreno, colisões e vegetação.** Não houve comparação de pixels renderizados nesses replays.

| Ensaio com Godot 4.7.2 | Antes (R2) | Depois (R3) | Ganho bruto (%) |
|---|---:|---:|---:|
| Primeiro impacto na borda: avançar fogo | 0,145 ms | 0,132 ms | +8,82% (sinais alternados) |
| Bola de fogo sobre terreno já danificado: avançar fogo | 2,522 ms | 2,463 ms | +2,31% (sinais alternados) |
| Explosão sobreposta: avançar fogo | 0,143 ms | 0,146 ms | -2,28% (sinais alternados) |
| Passagem entre quatro chunks: avançar fogo | 3,280 ms | 3,337 ms | -1,75% (sinais alternados) |
| Explosão larga de 136 m: avançar fogo | 0,320 ms | 0,289 ms | +9,77% (4/4 na mesma direção) |
| Primeiro impacto na borda: latência completa | 108,297 ms | 111,606 ms | -3,06% (sinais alternados) |
| Bola de fogo sobre terreno já danificado: latência completa | 7,208 ms | 6,826 ms | +5,31% (sinais alternados) |
| Explosão sobreposta: latência completa | 132,116 ms | 128,423 ms | +2,80% (sinais alternados) |
| Passagem entre quatro chunks: latência completa | 9,417 ms | 9,489 ms | -0,76% (sinais alternados) |
| Explosão larga de 136 m: latência completa | 622,208 ms | 634,935 ms | -2,05% (sinais alternados) |
| Primeiro impacto na borda: CPU acumulada do processo | 107,500 ms | 115,000 ms | -6,98% (sinais alternados) |
| Bola de fogo sobre terreno já danificado: CPU acumulada do processo | 7,500 ms | 10,000 ms | -33,33% (inclui empate) |
| Explosão sobreposta: CPU acumulada do processo | 162,500 ms | 157,500 ms | +3,08% (sinais alternados) |
| Passagem entre quatro chunks: CPU acumulada do processo | 10,000 ms | 10,000 ms | 0,00% (todos empatados) |
| Explosão larga de 136 m: CPU acumulada do processo | 972,500 ms | 990,000 ms | -1,80% (sinais alternados) |

O avanço do fogo é uma fase interna medida com relógio de microssegundos. A latência completa inclui preparação, crateras e fila; a CPU acumulada soma o trabalho das threads e seu contador só distingue incrementos de 10 ms. Ganhos negativos indicam que a média depois foi mais lenta; “sinais alternados” não confirma uma regressão ou melhora causal. Estes números não são FPS.

| Pares R2 → R3 (ms) | A1 → B1 | A2 → B2 | A3 → B3 | A4 → B4 |
|---|---:|---:|---:|---:|
| Primeiro impacto na borda: avançar fogo | 0,195 → 0,113 | 0,130 → 0,151 | 0,134 → 0,125 | 0,119 → 0,138 |
| Bola de fogo sobre terreno já danificado: avançar fogo | 2,779 → 2,553 | 2,336 → 2,455 | 2,441 → 2,444 | 2,531 → 2,402 |
| Explosão sobreposta: avançar fogo | 0,128 → 0,122 | 0,148 → 0,160 | 0,145 → 0,138 | 0,150 → 0,164 |
| Passagem entre quatro chunks: avançar fogo | 3,922 → 3,188 | 2,986 → 3,530 | 3,045 → 3,055 | 3,166 → 3,575 |
| Explosão larga de 136 m: avançar fogo | 0,399 → 0,300 | 0,311 → 0,297 | 0,288 → 0,285 | 0,282 → 0,273 |
| Primeiro impacto na borda: latência completa | 141,474 → 92,692 | 93,539 → 121,970 | 96,951 → 109,604 | 101,223 → 122,157 |
| Bola de fogo sobre terreno já danificado: latência completa | 8,007 → 6,309 | 6,720 → 7,293 | 6,921 → 6,925 | 7,185 → 6,776 |
| Explosão sobreposta: latência completa | 136,185 → 116,590 | 127,891 → 134,177 | 128,539 → 135,377 | 135,850 → 127,547 |
| Passagem entre quatro chunks: latência completa | 10,297 → 8,514 | 8,899 → 10,196 | 9,030 → 9,050 | 9,443 → 10,194 |
| Explosão larga de 136 m: latência completa | 663,371 → 578,546 | 632,658 → 759,663 | 615,963 → 596,158 | 576,841 → 605,373 |
| Primeiro impacto na borda: CPU acumulada do processo | 140,000 → 90,000 | 90,000 → 130,000 | 90,000 → 120,000 | 110,000 → 120,000 |
| Bola de fogo sobre terreno já danificado: CPU acumulada do processo | 10,000 → 10,000 | 10,000 → 10,000 | 10,000 → 10,000 | 0,000 → 10,000 |
| Explosão sobreposta: CPU acumulada do processo | 160,000 → 150,000 | 160,000 → 160,000 | 160,000 → 180,000 | 170,000 → 140,000 |
| Passagem entre quatro chunks: CPU acumulada do processo | 10,000 → 10,000 | 10,000 → 10,000 | 10,000 → 10,000 | 10,000 → 10,000 |
| Explosão larga de 136 m: CPU acumulada do processo | 960,000 → 960,000 | 1050,000 → 1140,000 | 1030,000 → 960,000 | 850,000 → 900,000 |
