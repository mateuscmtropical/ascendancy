# Terceira e quarta rodadas: primeiro plano e leitura do conjunto

**Prévia CPU intermediária, não arte final nem resultado da GPU.** A comparação usa a mesma câmera, luz e materiais de cada ensaio. As cenas são rasterizações/renderizações de laboratório com malhas e shaders do jogo, não screenshots de gameplay. A versão anterior publicada é a segunda rodada (`71b15d78`); `teste/jogar` segue intacta. A busca por mais proximidade às referências continua.

## Antes e depois

| Intervenção | Evidência e alcance |
|---|---|
| [Grama de primeiro plano](grama-r3.jpg) | Shader e geometria reais. Folhas com formas mais variadas, faces e raízes legíveis. Preservam flores, centros e transição para os LODs existentes. |
| [Calçadão, dia](calcadao-r3.jpg) e [poente](calcadao-r3-poente.jpg) | Pigmentos sobre as pedras reais do mapa de albedo: cinza mineral, ardósia suave e calcário. A rua e a esplanada de tijolos são outros materiais e não foram substituídas. Mesma malha, render CPU. |
| [Cidade, dia](cidade-r4.jpg), [rua ao poente](cidade-r4-poente.jpg) e [casas dos arredores](casas-arredores-r4.jpg) | Pigmentos de telha/reboco das casas e lojas existentes, coordenados com a catedral. As 42 instâncias do cenário de estudo mantêm suas posições. Não se alterou monumento, rua ou arquitetura. Render CPU das malhas reais. |
| [Caminhos](caminhos-r4.jpg) e [preservação dos acabamentos](caminhos-r4-preservacao.jpg) | Inclui estradas, trilhas, sulcos de fazenda, Old Barrow e rua de pedra. Rasterização CPU do shader, malhas, texturas e mapas de rota reais; não foi acrescentada nem movida estrada. |

## Alterações concretas

### R3: relva e calçamento

- Em `features/wilds/wilds_grass_mesh.gd`, `art/shaders/grass_blades.gdshader` e `art/shaders/far_grass.gdshader`, a dobra intermediária de cada lâmina recebe multiplicadores de largura **[1,05; 0,44; 0,99; 0,43; 0,96; 0,35]** e fator de curvatura **0,8**. A raiz, o topo, a posição do tufo, os 30 triângulos (52 com flor), os LODs de 18/6 triângulos e a geometria de flores/caules não mudam. A área da lâmina amostrada passou de **0,076301 a 0,075890 m²** (−0,54%). Em 19.746 tufos gerados pelo Godot, 48 buffers de instâncias ficaram idênticos. O efeito pintado é **0,9**, diminuindo de **18 a 44 m**; raiz fria RGB **(0,67; 0,76; 0,93)**, AO na raiz 0,92→0,76; faces largas de **(0,83; 0,89; 0,98)** a **(1,09; 1,035; 0,92)**. Preserva o acabamento de flor e trigo no distante. Nenhum sampler adicional.
- Em `art/town/textures/T_Pavement_BaseColor.png` e na receita `tools_src/build_ground.py`, a paleta de cada pedra usa a máscara do roughness/normal já desenhados no asset. O relevo, juntas, materiais de rua e de tijolinho, UV e mapas normal/roughness não mudam. O albedo 2048² BPTC importado continua **5.592.484 B**. Só muda cor, sem novo material ou textura por objeto.

### R4: pigmento das casas e desgaste dos caminhos

- As doze casas (art déco w10_2/w8_1, hanseática w10_0/w10_2, mediterrânea w8_0/w8_1, palacete w10_0, sobrados w10_0/w8_1/w8_2, térreas w6_0/w6_2) e quatro lojas (armor, general, tailor, tavern) recebem pigmento em `COLOR_0` de telhas/reboco no próprio buffer glTF. **5.532 bytes RGB** foram alterados de **7.137.712 bytes** no conjunto de buffers. Permanecem índices, vértices, UV, normais, 584 primitivas, 122 registros de material, 143 registros de textura e colisores. A receita `tools_src/town_pigments.py` só troca a amostra exata de cor do acabamento autorizado: não colapsa variantes futuras. O teste percorre também a Térrea reutilizada nos arredores do hub e seu material de LOD. Não há duplicação de monumentos ou alteração de plantas, interiores ou layout.
- Em `art/shaders/wilds_ground_color.gdshaderinc`, o acabamento de `apply_road`/`apply_street` reutiliza os mapas de estrada e textura original. Detail footprint **0,10–0,45 m/pixel**, antialias de margem mínimo 0,06→0,12, oscilação orgânica limitada ao desvio nominal já existente de 0,75 m, sulcos visíveis conforme largura de **1,75–2,7 m**, redução de saturação **0,05 perto / 0,24 longe** e mistura variável do centro 0,18–0,78. No pavimento, brilho central 1,50→1,28, bordo 1,12→1,10, tint **(0,98; 1; 1,045)**; sombra do meio-fio 0,62→0,78, largura 0,09→0,11 m. O limite original `ROAD_REACH = 3,0 m` continua. Sob 15 câmeras de laboratório, pixel fora desse limite é idêntico, assim como máscaras da rota. A derivada vetorial do mapa foi movida antes da ramificação para não usar derivadas indefinidas em ramos divergentes. Nenhuma textura/leitura adicional, nenhum triângulo/draw/instância adicional. O cálculo aritmético do fragment shader mudou; isso **não** demonstra custo nulo em GPU.

O manifesto [prova-r3-r4.json](prova-r3-r4.json) identifica cada arquivo de produção alterado, seus hashes, origem das pranchas, contagens dos testes e contrato físico.

## O que foi inspecionado e recusado nesta etapa

- Nenhuma das seis propostas novas de atlas da falésia preservou simultaneamente as faces grandes e o detalhe mineral próximo. Algumas introduziam estratos escuros/cortinas, outras pareciam triângulos artificiais. O atlas não mudou.
- O estudo da copa com cartões reorganizados no mesmo envelope teve ganho discreto de silhueta; não se incluiu porque a transição para o atlas distante requer prova real/bake e o panorama quase não mudou.
- Uma prova mais completa do vale, incluindo 18.627 instâncias de impostores geradas pelo sistema **já existente** em 1.359 chunks amostrados, mostra que ele já tem bosques densos. O estudo anterior de paisagem não representava esses impostores. Não se adicionou floresta, não se alterou o shader/LOD do impostor: as alternativas reprovadas tinham ganho perceptivo fraco ou pior cobertura.
- Também mantivemos contato/névoa, céu dourado e relevo distante. Existem esses sistemas; as hipóteses de ajuste de contato, neblina, iluminar as sombras ou alterar a diagonal da malha não justificaram mudança artística. As tentativas não entraram na branch.

## Testes da junção R3/R4

Godot **4.7.2** headless importou com código de saída 0, sem erro de script/cena no relatório de importação. 33 scripts GUT focados: **206/206 testes, 74.105 asserções** (94 visual, 112 cidade e caminhos); a execução separada dos 4 novos scripts foi **11/11, 194** asserções, subconjunto das anteriores. **15/15** testes dos utilitários de captura (invocados com o caminho do Godot), contrato e geometria da rocha; **5/5** testes Python dos pigmentos, incluindo regenerar o buffer esperado desde a base. O contrato determinístico comparou a R2 com a candidata em **6 células, zero diferenças** nos campos físicos: posições do terreno/água, normais/triângulos, colisão, obstáculos/locais de apoio, estradas, construção e flora/frutos registrados.

Na saída dos grupos de mundo os diagnósticos de engine incluem órfãos/RIDs/recursos retidos (grupo visual: 89 órfãos, 11.685 ObjectDB, 58 recursos; cidade: 57 órfãos, 26.372 ObjectDB, 4.806 recursos; novos: 6.541 ObjectDB e 16 recursos). É uma classe de diagnóstico observada também nas bases anteriores com o dummy, não se confundindo com falha de script/scene nem com relatório limpo. Não são a suíte global de todo o jogo nesta rodada.

## Próximo gate

Foi identificado o renderer verdadeiro Forward+ Vulkan NVIDIA Tesla T4 na sessão compartilhada autorizada, mas os testes de cena não produziram nenhuma imagem de gameplay acessível: a comunicação com esse runtime foi bloqueada. Nenhuma nova GPU foi criada. O ensaio CPU não reproduz radiância/SSAO/TAA/sombras/tonemap completos, e as fotos de arte isolada não avaliam streaming, aparência em movimento, FPS ou VRAM. A meta de **60 FPS em 6 GB** e o grau de proximidade final às imagens de referência continuam pendentes. A prévia permite testar o código gráfico separado; não deve ser confundida com entrega final. Próximas capturas, [conforme o roteiro já versionado](../../tools_src/astra_graphics/README.md), devem usar base/candidata, mesma hora, seed, preset, resolução e câmera. Não modificar `teste/jogar` para isso.
