## Oito masmorras: comparação direta da main ao PR, no computador interno

Godot 4.7.2 headless (CPU, passo fixo de 60 ticks/s). Quatro processos novos na ordem **main → PR → PR → main**, HOME e caches locais de usuário separados, mesma versão importada dos assets/fixtures, semente por masmorra, sem processo de jogo concorrente. `bench.lock` e afinidade Linux 4–8 para todos. O primeiro par visitou os oito IDs em ordem alfabética; no par reverso também se inverteu a ordem das visitas. O tempo da fábrica NÃO inclui inicialização do editor ou da VM. Alguns recursos são compartilhados entre masmorras no mesmo processo; não se deve confundir esta medida com abrir o jogo a frio.

Para cada ID o executor usou `Dungeon.make`, entrada da construção real na árvore e `station_boss`. A simulação usou o Player real, sem locomover o próprio controlador e com invulnerabilidade para não perder a amostra: primeiro afastado, depois movido para a arena. As demais físicas, animações e lógica do chefe avançaram normalmente. Em **cada uma das 32 visitas**: 90 quadros de aquecimento por etapa, 360 quadros medidos fora (0 em combate) e mais 360 com a luta efetivamente ativa. **23.040 quadros observados; 64 etapas válidas, 8 masmorras por árvore e repetição.** Não há Soundscape nem medição de reprodução musical; os sons não musicais/fixtures vêm do cache local comum.

|Chefe do catálogo|Construir (ms)|Entrar na árvore (ms)|Fora de combate (ms/quadro)|Na arena (ms/quadro)|p99 na arena (ms)|
|---|---:|---:|---:|---:|---:|
|boss_2|570.74 → 529.91|49.73 → 38.75|1.11 → 1.02|1.61 → 1.70|6.11 → 6.12|
|boss_3|43.28 → 34.30|95.06 → 93.81|0.85 → 0.83|1.35 → 1.36|5.18 → 4.82|
|floor_boss|86.92 → 77.27|106.61 → 106.65|0.71 → 0.79|1.48 → 1.49|5.36 → 5.43|
|mini_east|46.50 → 38.61|95.18 → 94.47|0.86 → 0.86|1.45 → 1.43|7.35 → 6.50|
|mini_island|198.84 → 61.52|81.39 → 74.79|0.81 → 0.88|1.63 → 1.37|8.01 → 5.74|
|mini_north|36.00 → 34.00|85.02 → 88.64|0.97 → 0.87|1.31 → 1.36|4.11 → 5.08|
|mini_south|41.76 → 31.50|114.37 → 109.96|0.86 → 0.89|1.40 → 1.54|5.22 → 5.37|
|mini_southwest|40.45 → 29.50|64.08 → 64.05|0.87 → 0.76|1.35 → 1.51|5.58 → 8.15|

As setas mostram as médias das duas medições de cada lado; o p99 é o percentil calculado em cada conjunto de 360 quadros, depois agregado. Piores quadros, percentis, estados, contagem de nós por etapa e posição inicial/final constam nos [64 registros originais](masmorras-64-etapas.tsv). Proximidade e golpes podem mudar o ponto final do alvo e o número de efeitos ativos; pequenas diferenças de custo dinâmico não são prova de alteração de feature nem de causalidade, mesmo com o mesmo número de quadros em combate. Esses resultados não medem VRAM nem FPS do Forward+; não são um percurso completo pelo mapa, luta controlada pelo usuário ou 60 FPS comprovados na 3060.

Reexecução: num checkout do jogo previamente importado e com cache de recursos equivalente, defina HOME/XDG novos e execute `DUNGEON_RESULT=/tmp/resultado.json DUNGEON_ORDER=forward godot --headless --render-thread safe --audio-driver Dummy --fixed-fps 60 --path /caminho/checkout --script /caminho/absoluto/docs/desempenho-cpu/masmorras/medir.gd`. Inverta a ordem com `DUNGEON_ORDER=reverse`; `DUNGEON_ONLY=mini_island` limita a um piloto. O teste não edita arquivos do jogo. Preservamos os diagnósticos de liberação no encerramento ao inspecionar estes executores; não os usamos como prova de que não existem vazamentos.

Leitura do agregado, com as oito masmorras tendo o mesmo peso: o custo somado da fábrica foi **1.064,51 → 836,61 ms** e o de entrar na árvore **691,44 → 671,12 ms**. A média dos quadros em repouso foi **0,882 → 0,864 ms**, mas a dos quadros em luta foi **1,447 → 1,470 ms**; portanto a construção ficou mais rápida neste conjunto, não há ganho uniforme nas lutas. Os dois totais individuais de fábrica da main foram 1.181,77 e 947,24 ms; no PR, 769,47 e 903,74. No templo, a primeira medida de fábrica na main (362,9 ms) foi muito maior que a segunda (34,8 ms); não interpretar os −69% desse ID como um ganho estável. Em todas as 64 etapas foram efetivamente observados 360 ticks de física por 360 quadros.
