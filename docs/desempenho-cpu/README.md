# Ascendancy: mapa da CPU – rodada 2
Godot 4.7.2.ed1daf0bf; main 88ebe2fe; controle desta rodada 23662543 (código a9a1d088). Somente computador interno. Inventário primeiro, alterações individuais depois. Sem merge.

## Índices reproduzíveis
inventory/files.tsv indexa todos os 9.411 caminhos do tree de código com SHA de blob, finalidade e área sem abrir mídia. inventory/functions.tsv: 18.230 definições em 1.689 scripts GDScript presentes, com arquivo:linha, gatilho aparente, loops e categorias de chamadas nativas. 903 scripts e 9.005 definições nos domínios do jogo features/, world/ e core/. Único GDScript ausente do checkout de execução é ferramenta sob .claude, sem uso runtime. inventory/scene-native.tsv: 4.346 declarações tipadas explícitas de cenas/recursos. inventory/paths-ref.tsv: 3.005 referências literais res:// (não é grafo completo de chamadas dinâmicas). inventory/cpu_inventory.py reproduz os índices. O índice de arquivos/funções/sítios nativos completo é gerado localmente, para não versionar 4 MiB redundantes. A lista dos 903 scripts do runtime nesta revisão está em [runtime.tsv](inventory/runtime.tsv), o resumo (inclusive testes) em [subsystems.tsv](inventory/subsystems.tsv) e a [fila por domínio](fila.tsv) registra o que ainda falta. Gere os quatro TSV completos com: python3 docs/desempenho-cpu/inventory/cpu_inventory.py CAMINHO_DO_CHECKOUT_DO_CONTROLE PASTA_DE_SAIDA. Use a revisão a9a1d088 e declare o conteúdo realmente presente no seu checkout.
Índice estático não é perfil medido: instâncias multiplicam custos, callbacks podem estar desativadas, e o custo nativo não é medido contando funções. Gatilhos nominais podem conter homônimos. Não dar como otimizado um sistema só porque foi indexado.

|ID|Domínio e trabalho da CPU|Arquivos GD / funções|Investigar|Prova de equivalência|
|---|---|---:|---|---|
|B01|**core**: Configurações, input e saída|3 / 40|Medir eventos reais evitando polling|boot, consultar e alterar opções, salvar ao sair|
|B02|**features/audio**: Voices, passos, superfícies e eventos|11 / 116|Medir dispatch/seleção/pool sem mudar número/prioridade de vozes|ordem, tempo e parâmetros; silêncio não mede decodificação original|
|A03|**features/barrow**: Movimento Old Barrow e passageiros|17 / 134|Separar parado/movendo; não duplicar fix de transformações do #316|transforms, deslocamentos e mola equivalentes|
|B04|**features/boot**: Inicialização, recursos e loading|3 / 26|Perfilar Boot→Hub fria/quente, I/O, deserialize e spawn|mesma sequência e restore do save|
|B05|**features/combat**: Buffer, combos, hitstop, ataques, colisão|60 / 608|Custo por golpe/alvo vs ocioso; eventos repetidos e queries|replay hit/parry/dash/recuperação e tempos|
|A06|**features/destruction**: Recorte malha, crateras, colisores, fogo e VFX|44 / 546|Listas de atividade, pincéis e projeção duplicada|vértices/colisão, máscaras, dano e reparação|
|A07|**features/floor**: Bosses, masmorras, armadilhas, switches, loot|108 / 795|Construção e simulação, procura de nós estáticos|ciclo por sala, gates, dano, luz e animação|
|A08|**features/hub**: Praça, NPCs, tavernas, lojas e escolha de personagem|30 / 270|Atualizações das lojas fechadas e eventos NPC|mesma oferta, horários, rotas e transforms|
|B09|**features/inventory**: Itens, grids, ícones, comércio e equipamento|26 / 258|Reabertura, montagem, invalidação de grid|mesmos slots, ordem e peso; equipamentos reservados|
|A10|**features/life**: Bandos, fumaça, soldados, moradores|14 / 137|Alocação, busca por grupo e tarefas constantes|snapshots nos mesmos instantes e mesma densidade|
|B11|**features/magic**: Invocações, VFX, projéteis, mana e estados|55 / 600|Medir alocações/queries redundantes sem tocar armas/roleta|timings, contagem, transform e trajetórias por tick|
|B12|**features/map**: Máscara explorada L8, tela e viagem|3 / 39|Custo mesma célula/atravessar várias e diferença de bytes|máscara bit a bit em bordas, raios e save/reload|
|B13|**features/mobs**: AI, grupos, facções, aggro, navegação e animação|107 / 966|Busca de vizinhos e caches conservadores, respeitar seed e ordem|replay de alvo, ataque, dano e posição; reservados sem edição|
|B14|**features/player**: Física, câmera, IK, animador, input, interação|72 / 801|Transformações duplicadas em repouso e movimento|poses/inputs por tick em rampa, salto e combo|
|B15|**features/progress**: Save de posição, inventário e quests|3 / 24|Comparação de snapshots sem atrasar gravação|mesmo payload, round-trip inclusive corrupção e saída|
|B16|**features/quests**: Tracker, diálogos, telas e estado de missões|6 / 59|Rebuild por evento com janela aberta/fechada|ordem, estado e texto de cada missão|
|A17|**features/road**: Encontros, caravanas, animais, itens e lojas de estrada|33 / 274|Após buscas já otimizadas, rever spawns e varredura em teleporte|mesmos IDs, ordem, orientação e horários|
|A18|**features/roc**: Voo e movimentação do Roc|6 / 79|Separar atualizações de estado no chão e no ar|trajetória, transições e eventos por tick|
|A19|**features/sky**: Tempo, eclipse, clima, composição e luz|21 / 165|Eliminar setters idênticos sem alterar curva do entardecer|cores, luz, estado e frame software A/B|
|A20|**features/town**: Peças da cidade, transição de LOD e NPCs|67 / 568|Construção/ordenação e pequenos callbacks; preservar ganho anterior|mesmas malhas, cores, colisores e alcance|
|B21|**features/ui**: HUD, admin, rótulos, tipografia e barras|11 / 183|Medir estado inalterado versus redraw e mudança de layout|mesmos controles, valores e pixels 720p/1080p|
|A22|**features/water**: Volumes, flutuação, travessia, gotas e oceanos|12 / 61|Consultas de corrente/nível redundantes e upload de parâmetros|mesmos níveis, partículas e transforms por frame|
|A23|**features/westfold**: Região, pontos especiais e interação|11 / 99|Custos na entrada vs durante permanência|mesmos eventos, colisão e visibilidade|
|A24|**features/wilds**: Streaming, jobs, chunks, árvores, grama, LOD e marcas|85 / 1146|Rever consultas duplicadas/transferências; sem reduzir distância nem cadência|mesma ordem de streaming, buffers e teleporte|
|A25|**world**: Terreno, rios, estradas, seed, lotes e colisão|79 / 896|Reutilizar projeções nas passagens de carve, não refazer RNG em regiões presentes|alturas, vértices, ordem e colisões por seed|
|A26|**world/dungeons**: Planos de oito masmorras, portais e coberturas|16 / 115|Rever reconstrução de tabelas por sala e transição|gerar oito masmorras, igualdade de topologia e transforms|
|A27|**world/floors**: Layout de andar, relevo, trilhas e marcos|0 / 0|Separar parse frio e leitura quente|mesmos mapas, coordenadas e seed|

## CPU fora do script
- Godot/OS: loop, SceneTree, despache de sinais, timers, Tween, Variant/refcount, ObjectDB/filas de liberação, Thread/WorkerThreadPool/Mutex, I/O, descompressão e memória. Aferir desde boot até teleporte, transição e saída; sem limites globais de threads especulativos.
- Jolt e navegação: corpos/shapes, fases ampla e estreita, integração, queries, caminhos/NavigationServer3D. Medir corpos/pares/ilhas e replay, sem desligar física de entidades.
- Animação e cena: AnimationMixer/Player/Tree, Skeleton3D/modificadores, transforms, visibilidade e hierarquia. Inclui trabalho nativo sem callback GDScript.
- Render lado CPU: preparação de cena e MultiMesh/LOD/culling, ordenação/submissão de superfícies, RID/buffer, upload de materiais/texturas, parâmetros de luz/partículas, compilação de shaders. Vertex/fragment são GPU em produção; render software só como oráculo visual, não benchmark da 3060.
- UI: layout, shaping/fontes, Canvas, input, clipping e invalidação. Áudio: mix/decodificação e filas nativas; nenhum áudio original foi coletado e som não faz parte das capturas.
- Recursos: carga de GLTF/GLB, malhas, skins, colisões, PNG, fontes, streaming; tipos declarados indexados. Instâncias produzidas durante execução não são contadas pela inspeção das cenas.
- Rede: procurar sítios HTTP/multiplayer no índice de API sem presumir conexão ativa. Importadores VRM/MToon e @tool, GUT, scripts de captura e geração offline, docs e CI separados: o custo de um gerador não é custo de frame e bibliotecas de terceiros não serão reescritas.

## Execução e aceitação
Dois donos no máximo; diretórios separados e benchmarks pesados serializados via flock. Na fila fila.tsv, MAPEADO não equivale a concluído. Cada item recebe hipótese, alteração, número de repetições, A/B alternado de ordem com mediana/cauda, testes e ganho observado ou motivo de não retenção. Nada de reduzir frequência/qualidade, omitir NPCs, efeito, distância ou feature. Cenário idêntico por seed/hora/câmera/input. Nos caminhos visuais, antes de alterar, guardar buffers/poses/máscaras e captures software com o mesmo backend; comparar diferenças de pixels. Não confundir proxy com render de GPU; não usar GPU externa. Sem claim de suíte verde com falhas/fixtures. Arquivos reservados são mapeados, não editados.
Primeiro par sem conflito: A pega rios em world/wilds_rivers.gd e testes próprios; B pega exploração e máscara em features/map/ e testes próprios. Avançar item por item nas demais linhas, não só hotspots. Integrador único publica no PR vigente, mantendo histórico e sem merge. O trabalho anterior está em docs/desempenho-3060.md; medir incrementalmente versus o runtime do #316, não a main anterior.

## Resultados da rodada (depois do inventário)
Os **27 domínios do projeto** foram revistos; [fila com a alteração, arquivo de evidência e estado da validação](fila.tsv). Há um passe estático para os 903 scripts e 9.005 locais de métodos; não são 9.005 benchmarks. [Revisão por arquivo](inventory/revisao-arquivos.tsv) · [todos os métodos, TSV compactado](inventory/revisao-funcoes.tsv.gz) · [totais por domínio](inventory/revisao-dominios.tsv) · [1254 linhas de callbacks por etapa](resultados/perfil-callbacks.tsv). O perfil inclusivo no jogo registra 151 callbacks distintos em 20 subsistemas; dependências internas, dados e engine não ficam individualmente cronometrados. O registro indica zero quando o callback não rodou no percurso observado, não como conclusão de custo zero.

- [Geração de terreno, rios e 12 vistas técnicas](resultados/A25-mundo.md), [cenas, física e mundo: todos os ensaios, inclusive desfavoráveis](resultados/A03-A27.md).
- [Mapa e exploração](resultados/B12-mapa.md), [sistemas de gameplay e UI](resultados/REVISAO-B.md), [formações](resultados/B13-formacao.md), [voo e input](resultados/B05b-B14b.md), [teste isolado de concorrência durante a cura](resultados/QA-interrupcao.md).
- 25 arquivos GUT focados no trabalho de mundo, cenários e iluminação: 241/241, 17.769 asserções. O runner ainda relatou 5 avisos GUT, 73 órfãos e mensagens de liberação de recursos do motor; não confundir asserções verdes com console limpo. Para os cinco efeitos musicais nessa bateria foram usados arquivos de silêncio com as durações originais verificadas, não áudio musical original.
- O A/B do jogo completo e a regressão integral estão separados dos microbenchmarks. A prévia não afirma FPS de GPU, uso de VRAM nem que cada caminho possível e cada máquina estão no ótimo. O escopo não permite retirar efeitos, alterar cadência de IA ou trocar feature por desempenho.
- Para refazer o cruzamento entre perfil e inventário: gere os TSV do controle como acima e execute `python3 docs/desempenho-cpu/inventory/revisar_cpu.py CAMINHO_DO_CHECKOUT_DO_CONTROLE PASTA_DO_INVENTARIO docs/desempenho-cpu/resultados/perfil-callbacks.tsv PASTA_DE_SAIDA`. As linhas e os indicadores estáticos referem-se ao mesmo código-base; reservados são somente leitura.

- [Qualidade da execução, áudios substituídos por silêncio, teste antigo do pé e verificações Python dos geradores](resultados/QA-ambiente.md). [As três regenerações byte por byte passaram juntas](resultados/Python-reproducao.md) com a configuração reproduzível de OpenBLAS Haswell (9/9 em Python); a ocorrência original nos kernels automáticos permanece documentada.

## Resultados do jogo e do integral

- [Tempos das duas rotas oficiais](resultados/Roteiros-CPU.md) e [108 observações individuais](resultados/etapas-individuais.tsv). São medições incrementais desde o runtime anterior do PR, não GPU; resultados mistos no mundo e causas de invalidação documentadas.
- [Pranchas da cidade, do terreno, das masmorras, da exploração e da UI](resultados/comparacoes-tecnicas.md), com os limites de cada projeção técnica.
- [473 arquivos do GUT](resultados/GUT-por-arquivo.tsv), [comando e resumo](resultados/GUT-integral.json) e [diagnóstico das três falhas, da mídia local de teste e dos geradores](resultados/QA-ambiente.md). 3.484/3.487, exit 1; não está tudo verde.
- [Controle da floresta: tempo de CPU real do processo, espera do thread principal, composição de chunks/fauna e resultados mistos](resultados/Controle-mata.md). O trecho parado não pode ser apresentado como ganho; o relatório preserva também os pares inválidos e por quê.
- [Construção e simulação das oito masmorras diretamente desde a main](resultados/oito-masmorras.md), com [64 etapas](resultados/masmorras-64-etapas.tsv) e 23.040 quadros headless. A construção total diminuiu nas duas ordens; não há ganho uniforme nas lutas.

- [Da main original até o PR: 108 observações nas 27 etapas oficiais](resultados/main-a-pr/Roteiros-CPU-main-original.md), separadas das medidas incrementais da segunda rodada. [Mata: comparação com 45 criaturas no mesmo estado inicial](resultados/Mata-populacao-fixa.md) e [como reproduzir](sondas/mata/COMO-RODAR.md).
