# A25 · rios e geração de terreno (CPU)
Comparação com o runtime anterior do PR (a9a1d088), no Godot 4.7.2 oficial, no computador interno com mesmo limite de CPU. Antes/depois sem render por GPU. Duas execuções de 24 gerações por versão: 12 coordenadas do andar 1, duas passagens em cada processo; seed 20261128 com a clareira padrão do hub. Inclui cidade, divisa de recorte, morro, floresta, vilas, água e terreno comum.

|CPU por trecho|Antes|Depois|
|---|---:|---:|
|Geração completa, média de 48 trechos|141,16 ms|131,16 ms|
|Geração, mediana|145,10 ms|138,08 ms|
|Geração, p95|175,33 ms|169,82 ms|
|12.288 pares de consultas de rio (carve + detail_share), mediana de 10 rodadas|39,67 ms|36,76 ms|

São tempos de trabalho por pedaço/consulta, não tempo de quadro nem FPS. As mudanças reaproveitam projeções de leito e margem sob o mesmo mutex, evitam RNG em regiões traçadas, compartilham amostras de ruído e testam interseções exatas depois de uma rejeição conservadora de área. Na malha os índices mantêm diagonal e ordem. A colisão mantém a mesma grade de 65 × 65 e interpolação, inclusive as bordas, os recortes urbanos e o NaN na boca da caverna. Não mudou nenhum limite/qualidade de sombra, distância, resolução, densidade ou física.

## Paridade
- SHA-256 dos 16 buffers e dicionários de cada um dos 24 pedaços em ordem: `760be4fbd8416d451baf405b1b833cceb86dfbea25061801afb586a4098fa522`, igual em todas as execuções. Abrange vértices, cores, normais, índices e alturas da malha/colisão; geometrias e cores da água; transformações de flora, fruto e lugares; obstáculos e bases. Soma das consultas de rios idêntica: 903166,810234836.
- Render técnico por rasterização em CPU, câmera, luz e escala fixas sobre as malhas do jogo: [antes](A25-antes.png) / [depois](A25-depois.png). 12 vistas, 960 × 960, **zero pixels diferentes**. Não é captura do Forward+, nem comprova GPU, FPS, VRAM ou partículas em movimento.
- GUT: 57/57 testes, 5.387 asserções em nove suítes: fluxo e threads dos rios, mundo, clareira, falésias, saliências, impostores, estradas e trilhas. O controle novo compara byte a byte as 4.225 alturas por trecho com o interpolador do jogo em 3 condições. Há diagnósticos legados de encerramento; esta não é a suíte inteira.
