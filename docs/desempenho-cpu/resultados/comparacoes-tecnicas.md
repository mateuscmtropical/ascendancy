# Comparações reproduzíveis sem GPU

**Plantas das oito masmorras.** Controle e candidato consultam as mesmas APIs reais no Godot 4.7.2. São 2.173 células ou peças, na ordem original; em cada masmorra também houve 81 consultas na fronteira de exclusão do gerador. Comparados os 8 planos serializados, coordenadas e as 648 respostas booleanas. No castelo foram comparados ocupação, passagens, grades, buracos e cortes; nas outras sete, peças, arena e portas. O arquivo de dados A/B gerado por ambas as revisões é idêntico (SHA-256 `2489868d3f1d49bdbeff88275a9f37236338095a76c6c75fa627f7cd79e74e4a`).

![Plantas técnicas no controle](A26-planta-antes.png)
![Plantas técnicas no candidato](A26-planta-depois.png)

Tamanho 1024×1188; zero pixels diferentes nas duas plantas, SHA-256 PNG `25e6f3038783a04f0834ea776db1419055414ab641d71b1b8a69d0207aec3cc1`. São vistas superiores dos dados, não screenshots de dentro da masmorra. Não medem materiais, luz ou taxa de quadros.

**Exploração e bolsa/HUD.** A máscara L8 abaixo veio da exploração em Godot. A tabela da UI foi gerada com controles e geometrias da bolsa/HUD em 720p e 1080p para duas seleções. Máscara: três pares iguais. UI: quatro pares idênticos; o raster projeta esses dados em 2D, não é captura do renderizador do jogo.

| |Controle|Candidato|
|--|--|--|
|Máscara, percurso|[PNG](B12-mapa-antes.png)|[PNG](B12-mapa-depois.png)|
|Bolsa/HUD, 720p, seleção 1|[PNG](B21-bolsa-antes.png)|[PNG](B21-bolsa-depois.png)|
|Terreno, 12 vistas|[Controle e candidato](A25-mundo.md)|[Mesma geometria, triangulação e Z-buffer](A25-mundo.md)|

Não houve comparação real do frame final com Forward+ e pós-processamento, nem medição de GPU/VRAM. O display local não abriu; não se substituiu esse resultado por imagem sintética de qualidade visual pretendida.

## Nove vistas 3D da arquitetura realmente construída

Também instanciamos a fábrica `Dungeon.make` do próprio jogo separadamente no controle desta rodada e no candidato. Não usamos concept art. A sonda exportou para a CPU as malhas trianguladas montadas, cores/resumos de material, transformações estáticas e luzes pontuais. Os dados geométricos binários **e** os manifestos JSON foram idênticos nas duas versões das três masmorras. Projeção em perspectiva com teste de profundidade, 65° vertical, 960×540 por câmera. Resultado: **0 de 4.665.600 pixels diferentes** nas nove comparações (estão anotadas as câmeras, hashes RGB e pixels cobertos em [dados das nove vistas](A26-perspectivas.json)).

![Três pares para ver no celular](A26-arquitetura-comparativo.png)

- **Templo afogado:** 46 malhas distintas, 113 instâncias e 9 luzes pontuais. **Cidadela goblin:** 51 malhas, 123 instâncias e 41 luzes. **Fortaleza:** 103 malhas, 7.222 instâncias e 118 luzes.
- O backend Dummy não tem leitura confiável das transformações de MultiMesh. Na fortaleza, foram usados os arrays reais que a fábrica passa a `set_instance_transform`, conferindo o nome e tamanho de cada lote estrutural no destino. Itens sem fonte CPU identificável não foram substituídos por objetos na origem. Ficaram de fora 678 instâncias de MultiMesh sem leitura na fortaleza, 53 na cidadela, 116 malhas com skin e seis subárvores ocultas da fortaleza.
- É uma vista técnica opaca, com iluminação de inspeção fixa e as posições das luzes pontuais. Não renderiza os shaders do jogo, as texturas, as sombras, o céu, a neblina, a dinâmica, as partículas ou o pós-processamento; não prova equivalência do framebuffer final. [Todos os nove pares: controle](A26-arquitetura-antes.png) e [candidato](A26-arquitetura-depois.png).
- Para reproduzir no Linux em dois checkouts descartáveis importados com Godot 4.7.2, NumPy, Pillow e um compilador C: `python3 docs/desempenho-cpu/perspectivas/capturar.py /checkout/controle /checkout/candidato /saida_nova --godot /bin/godot`. Não usa GPU, não lê os dados de áudio nem modifica os checkouts.

**Integridade do conteúdo da main:** 5.073 blobs da pasta `art/` idênticos até o SHA do arquivo, zero adições ou remoções. Nos recursos de runtime: 1.783 malhas/buffers, 192 imagens/texturas, 1.700 receitas de importação, 182 shaders/includes, 42 cenas, 254 recursos .tres, 102 JSON e `project.godot` iguais. São classes que se sobrepõem, não devem ser somadas. [Relatório por classe](integridade-dos-recursos.json). Igualdade da fonte não substitui a comparação de pixels e não garante todas as sequências dinâmicas.

**Main → PR completo:** o executor acima também foi rodado desde a main `88ebe2fe` até `7deb5a7f`, além do controle incremental. As mesmas nove câmeras tiveram zero pixels diferentes; os pixels de cada revisão também são idênticos aos respectivos controles da segunda rodada. No castelo o número de recursos de mesh distintos capturados caiu de **283 para 103**, preservando **7.222 instâncias estáticas** e as **118 luzes pontuais** capturadas. Isso demonstra menor duplicação dos recursos CPU na estrutura medida; não equivale à memória VRAM total da fase. [Hashes do comparativo direto com main](A26-perspectivas-main.json).

## Cidade: ruela, portão e largo de Glasshaven (main → PR)

A sonda construiu a cidade com `Glasshaven.new` e a planta/terreno do mundo, pelos mesmos construtores do jogo. Das 22 peças autorais da rua, capturou a malha detalhada, os índices/cores de vértice e as posições. As duas revisões expuseram **22 malhas, 22 instâncias de arquitetura detalhada e 72.692.736 bytes de buffers exatamente iguais**. Em três câmeras fixas (portão sul, subida da rua e chafariz), **0 de 1.555.200 pixels** diferentes nas projeções CPU de 960×540. [Câmeras, cobertura e hashes](A20-rua-glasshaven.json).

![Glasshaven: portão, ladeira e chafariz, main e PR](A20-rua-glasshaven.png)

Comando: acrescente `--cena glasshaven` ao executor de perspectivas acima. Esta comparação força a arquitetura detalhada de perto; 43 malhas distantes/de sombra não são redesenhadas por cima. Personagens, lojas adicionais, árvores, água dinâmica, luzes do jogo, texturas, partículas e pós-processamento **não** fazem parte desta prova. O encerramento do extrator, após exportar os dados, gerou avisos do renderer Dummy de dependências e recursos ainda em uso nas duas revisões, sem SCRIPT ERROR.
