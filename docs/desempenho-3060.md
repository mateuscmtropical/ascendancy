# Desempenho a 1080p: mundo, cidades e masmorras

**Base:** `88ebe2fe28b1f1f4fc85153c85dffa993a10cea8` de `main`. Godot oficial `4.7.2.stable.official.ed1daf0bf`. Alvo: RTX 3060 de notebook, 6 GB, 1920×1080, 60 FPS, com as mesmas features e a mesma imagem. O orçamento nominal é 16,67 ms por quadro. Tempo de uma função, soma dos vértices ou número de nós **não** é tempo de quadro, consumo de VRAM nem FPS.

## Trabalho eliminado sem reduzir qualidade

- **Encontros nas estradas:** a projeção na curva depende da estrada e do ponto consultado, não de cada trecho da mesma estrada. Uma caixa conservadora evita projetar curvas fora do alcance. Os testes comparam os resultados e a ordem com a busca exaustiva inclusive nas bordas.
- **Peças à beira da estrada:** a cada 120 ms só se examinam os candidatos que ainda podem entrar no alcance antes da próxima reconstrução da lista. Objetos já ativos são conservados até o teste original de saída, inclusive no teletransporte. Não se mudou o alcance, o ritmo, a prioridade nem o número de aparições por passo.
- **Construções e suas sombras:** o modelo distante já forneceu a malha da peça. A sombra usa a mesma fonte em vez de instanciar pela segunda vez a mesma cena. Material, transformação, colisão, geometria de sombra, distâncias e níveis de detalhe não mudam.
- **Fortaleza:** os lotes por região continuam separados, mas uma peça estática já convertida para a pedra fria não precisa de outra cópia de seus vértices e índices para cada um. Mantêm-se os materiais, as sombras, cada instância e cada limite de visibilidade.
- **Old Barrow:** quando o convés está em repouso, não propagar a mesma transformação para toda a estrutura. A comparação é exata: um desnível de 1 cm no chão atualiza o convés na mesma chamada. Durante a marcha a atualização original continua.

- **Mundo:** índice conservador de territórios de chefes (célula de 128 m), mesma ordem e teste exato no limite. Na geração dos impostores, memorizar só durante a construção do chunk as alturas dos mesmos cantos; não há mudança nos modelos nem na distância. O capim distante não envia lotes que o shader já reduz inteiramente a área zero. Mantêm-se todas as lâminas potencialmente visíveis, com mesma posição, rotação, densidade, sementes e alcance; a faixa de segurança preserva cada borda.
- **Horizonte das cidades:** indexar vértices inteiramente idênticos uma vez por protótipo (posição, normal, cor e UV). Preservam-se a ordem dos triângulos, a silhueta e o LOD. A atualização de marcos após mudança de chunk só visita marcos no grupo afetado. Não há alteração de textura, filtro, sombra, material ou distância de desenho.
- **Cercas e objetos de estrada:** reutilizar na peça seguinte o ponto de apoio já amostrado do segmento anterior, sem cache global. A contagem, o tamanho e as transformações das malhas e dos colisores são idênticos.

## Medidas de CPU e memória de geometria

Os números abaixo usam o motor real com `--headless --audio-driver Dummy`. Comparações intercaladas, sem captura, com base e alteração no mesmo computador. Testes funcionais também foram executados no projeto importado, não apenas nas sondas isoladas. Os arquivos de execução usaram silêncio local no lugar dos arquivos de áudio; os arquivos de áudio e os parâmetros de som do jogo **não** fazem parte do diff.

| Ensaio | Antes | Depois | Interpretação |
|---|---:|---:|---|
| Projeção de estrada, p95 da consulta, rota/campo/cidade | 515/624/617 µs | 56/40/57 µs | Três pares, planta real com 26 estradas; mesmos índices e ordem em 1.538 pontos distintos. |
| Busca de trechos e peças à beira de estrada, p95 da consulta, rota/cidade/campo distante | 481/594/581 µs | 16/16/5 µs | 1.505 trechos e 458 peças; ensaio isola seleção e não mede a instanciação das cenas. |
| Construção de oito tipos de objeto com sombra, p50/p95 | 269,5/408 µs | 182/250,5 µs | Igualdade das malhas, colisores, materiais, LOD e modo de sombra; ensaio com cópias vivas. Na variante artificial que também destruía cada cópia imediatamente, p95 sem ganho e p99 variável. |
| Malhas frias independentes da fortaleza | 242 | 62 | Oito regiões com os mesmos 242 lotes e 6.979 transformações. |
| Dados empacotados dos vértices/índices/LODs das malhas frias | 9.423.798 B | 3.869.266 B | Redução de 5.554.532 B (5,30 MiB) **nesses buffers**. Não é a diferença de memória da placa nem de todo o processo. |
| Trabalho de duplicação fria da fortaleza, mediana | 3,387 ms | 1,131 ms | Mesmo kit, 16 repetições; acontece na montagem, não a cada quadro. |
| Notificações de transformação redundantes no convés parado | 599 | 0 | Ensaio de 599 passos; 599/599 na marcha, como antes. Movimento da estrutura não foi congelado. |
| Construção de 24 chunks reais (12 locais×2), mediana de três rodadas | 4.063,552 ms | 3.566,066 ms | 12,24% menos. Coincidiu o SHA-256 dos dados de solo/colisão, obstáculos, vegetação, peças e buffers dos impostores nas seis execuções. |
| Montagem dos buffers de impostores, mesmos chunks | 60,064 ms | 48,876 ms | Amostras de altura 480→50. |
| Dados enviados pelo gerador de capim nesses chunks | 384 canteiros / 48 bandas / 850.224 B em pixels | 214 / 36 / 637.668 B | Só canteiros totalmente invisíveis. Ilha de um texel permaneceu; zero quadros da placa medidos nesta sonda. |
| Entrada síncrona do streamer: vila / campo / corrida | 875,8 / 1.316,2 / 1.940,7 ms | 790,3 / 1.099,0 / 1.673,6 ms | Chamadas reais a `WildsStreamer.load_around`, ABBA; 5/9/9 chunks sinalizados em ambos. Não é o tempo total do jogo ao iniciar. |
| Skyline no **piso real**, 226 chunks + 39 grupos | 400.872 vértices; 12.827.904 B | 224.338; 7.980.560 B | 265/265 geometrias expandidas iguais; 133.624 triângulos em ambos. Redução de 4,62 MiB nesse conjunto, não da VRAM total. |
| Upload das 265 malhas: cumulativo / p95 de uma chamada | 75,85 ms / 932,5 µs | 46,59 ms / 413 µs | Quatro execuções por versão; atualizações de visibilidade equivalentes em 46 transições. |
| Montagem do skyline em worker / carga até estabilizar | 38,53 ms / 5,961 s | 66,80 ms / 6,136 s | **Custo:** +28,27 ms de CPU fora da thread principal uma vez por piso; intervalos de estabilização se sobrepõem (5,77–6,35 s e 5,51–6,39 s). Não houve ganho comprovado no tempo total de estabilização. |
| Fortaleza completa: montar e entrar na árvore, mediana quente | 218,158 ms | 188,674 ms | 14 amostras por versão; mesmas 6.452 formas de colisão. Pico de RSS do processo ~806–807 MiB, sem diferença relevante. |
| 377 cercas reais (6.577 descendentes), número de amostras do solo / p95 de montagem | 8.316 / 1.952 µs | 3.781 / 1.002 µs | Mesmos nós/transformações/exibição e colisores; três pares. |

### Picos reais do subsistema de estrada

Três pares de execuções intercaladas com o mesmo terreno e modelos. Cada uma executou 180 passos em quatro percursos. A tabela mede a soma de `Roadsides.look_around` (inclui criar a peça de verdade) e `RoadCalendar.stretches_near`, não o quadro. A cada passo conferimos os identificadores e sua ordem.

| Percurso | p95 antes → depois | p99 antes → depois |
|---|---:|---:|
| Cidade | 1,364 → 0,545 ms | 3,495 → 1,844 ms |
| Morro | 1,063 → 0,078 ms | 1,262 → 0,855 ms |
| Floresta | 1,019 → 0,016 ms | 1,240 → 0,806 ms |
| Estrada carregando peças | 2,673 → 1,175 ms | 6,616 → 5,740 ms |

O pior passo de estrada continuou perto de 12 ms no ensaio: o primeiro contato com o terreno ao criar um marco domina a cauda, não a filtragem da lista. A redução é medida, não uma promessa de eliminar todos os engasgos.

## Protocolo para a GPU

Comparar os dois commits no mesmo dispositivo, driver, resolução **interna** 1920×1080, renderizador Forward+, preset, escala 3D e opções de qualidade. Guardar as configurações efetivas e o nome do adaptador. A tela/foco e as opções do menu podem mascarar o custo; desativar VSync para cronometrar sem limite. Rodar uma passagem de aquecimento e não misturá-la às repetições medidas.

- Mundo: `tests/shots/scene_bench.tscn` (cidade inicial, campo aberto, floresta com chuva noturna, combate e corrida que carrega chunks).
- Cidades/fortaleza: `tests/shots/place_bench.tscn` (avenida e canal em Glasshaven, entrada e sala do trono).
- Masmorras: `tests/shots/dungeon_tour.tscn`, entrada e sala do chefe; Old Barrow: `tests/shots/barrow_day.tscn -- --measure`.
- Salvar o tempo real entre apresentações, a média de FPS (quadros/tempo), p50/p95/p99 do tempo por quadro, 1% low (inverso da média do centésimo mais lento), quadros acima de 16,67/33,33/50 ms e máximo. Amostrar a memória dedicada durante cada etapa, não apenas no fim; indicar intervalo da coleta e se a medida é da placa inteira ou do processo. Não usar taxa de vídeo, `--write-movie`, `--fixed-fps` ou renderizador nulo nessas medidas.
- Capturar o antes e depois em **passadas distintas das cronometradas**, com posição/orientação da câmera, lente, hora do mundo e opções iguais. Separar diferenças em animações/partículas e bordas de qualquer regressão real. Publicar imagens do jogo, não reconstruções.
- Uma T4 não reproduz clocks, driver, TGP, CPU nem limite físico de 6 GB do notebook. A confirmação no alvo exige o notebook; não se projeta FPS por multiplicador.

## Limites desta etapa

O pico de VRAM, os FPS, a distribuição dos **quadros renderizados** e as imagens não foram validados no momento deste checkpoint. O Kaggle recusou o primeiro lote porque os dois slots de GPU já estavam em uso. Nenhuma configuração foi reduzida para produzir um ganho aparente. Não há aprovação de merge.
