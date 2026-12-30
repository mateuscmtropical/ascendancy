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
