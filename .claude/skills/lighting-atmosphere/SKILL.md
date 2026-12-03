---
name: lighting-atmosphere
description: Luz, horário, noite, neblina, raios de luz, clima (chuva, neve, molhado, poeira, brasas, relâmpago), temperatura de cor das luzes e lente/luz de print e vídeo no Godot. Valores medidos convertidos para o nosso jogo. Use em qualquer trabalho de céu, sol/lua, ambiente, névoa, iluminação de área, efeito de clima ou enquadramento de print/trailer. A paleta da style-bible manda; estes números são o ponto de partida físico.
---

# Luz e atmosfera

Código atual: `features/sky/day_night_cycle.gd` (sol/lua, ambiente, névoa, exposição, postes `night_lights`) e o `Environment` de `features/hub/hub.tscn` / `features/wilds/wilds.tscn`. Valores de referência adaptados de EL4CTEO/blender-skills (MIT), medidos no céu físico do Blender 5.2.

## Ordem de decisão
1. Direção da luz primeiro, horário depois. Sol de lado ou por trás mostra forma: ~135° da direção da câmera. Luz de frente achata tudo.
2. Sol baixo (manhã, dourada, poente) = sombra longa, luz quente contra preenchimento frio do céu. É a combinação mais bonita; use nos momentos de destaque.
3. Conferir sempre em print do jogo (skill `godot-run`), nunca só no editor: névoa, glow e brilho só aparecem no render.

## Sol por elevação (`DirectionalLight3D`)
| Elevação | Momento | Cor do sol | Força relativa | Céu ÷ sol direto |
|---|---|---|---|---|
| 60° | meio-dia | 1.00 0.86 0.68 | 1.00 | 0.12 |
| 35° | tarde | 1.00 0.83 0.61 | 0.93 | 0.16 |
| 20° | manhã | 1.00 0.78 0.49 | 0.80 | 0.26 |
| 6° | hora dourada | 1.00 0.55 0.16 | 0.35 | ~1 |
| 1° | nascer/pôr | 1.00 0.22 0.00 | 0.05 | ~17 (céu domina) |
| −4° | hora azul | sem sol | 0 | só céu, bem azul, sem sombra |
| < −12° | noite | lua | — | — |
- "Céu ÷ sol" = quanto o ambiente (`ambient_light_energy`, cor do céu) pesa contra o sol. A style-bible pede preenchimento ~30% ao meio-dia (mais claro que o físico, de propósito); mantenha esse piso e **suba** o ambiente conforme o sol desce. Por isso a sombra da hora dourada é azul e a do meio-dia é funda.
- Sombra nítida: `light_angular_distance` ~0.5°. Mais macia: 2–5°.
- Hoje `LOW_SUN_COLOR` = (1, 0.6, 0.36) é mais pálido que o medido na dourada (1, 0.55, 0.16) e no poente (1, 0.22, 0). Ao mexer no céu, interpolar pela tabela e ajustar à paleta, sem chegar ao vermelho puro.

## Noite que parece noite
- **Contraste, não escuridão nem só azul.** Uma luz dura (lua, sombra nítida), poças de luz quente dos postes e janelas, fundo caindo para silhueta. Imagem toda escura e azulada lê como "dia subexposto".
- Separar cores: ambiente e lua frios (0.72 0.82 1.0, ~7000–9000 K) contra postes e janelas quentes (2000–3000 K).
- Saturação menor à noite: `adjustment_saturation` 0.7–0.85 (o olho perde cor no escuro). Hoje fica fixa em 1.08–1.1 o dia todo.
- Um pouco de névoa (visibilidade 200–500 m) faz as luzes brilharem e mostrarem cone.
- Poucas luzes bem colocadas: noite com dez luzes geralmente funciona com três. Acender uma por vez e conferir.
- Lua em ~35° de elevação.
- Subir a exposição à noite (`NIGHT_EXPOSURE` 1.35 > dia 0.95) tende a lavar o contraste; preferir contraste com luzes práticas.
- Hora azul (sol 4–6° abaixo do horizonte): céu sozinho, azul fundo, sem sombra. O melhor momento é quando postes e janelas equilibram o céu, sem estourar.

## Temperatura de cor das luzes
| Fonte | Kelvin | RGB aproximado |
|---|---|---|
| Vela, fogueira, tocha | 1800–1900 | 1.00 0.51 0.00 |
| Lampião de sódio / lanterna de óleo | 2000–2200 | 1.00 0.54 0.06 |
| Lâmpada incandescente | 2700 | 1.00 0.66 0.34 |
| LED quente | 3000 | 1.00 0.71 0.42 |
| Neutra | 4000–4500 | 1.00 0.82 0.64 |
| Luar (físico ~4100, mostrar mais frio) | — | 0.72 0.82 1.00 |
| Sol do meio-dia | 5500–5800 | 1.00 0.93 0.88 |
| Céu nublado | 6500–7500 | 1.00 0.98 0.99 |
| Céu da hora azul | 9000–12000 | 0.82 0.87 1.00 |
- Godot: `light_temperature` só vale com `rendering/lights_and_shadows/use_physical_light_units` ligado; sem isso, usar a cor da tabela em `light_color`.
- Proporção de força (para manter relação entre luzes): vela 1, lampião de mesa ~40–60 W, poste de rua 200–600 W em cone de 100–140°. Energia absoluta ajusta-se no print.
- Luz tremendo (tocha, vela, lâmpada ruim): ruído na `light_energy`, não seno regular.

## Névoa
- Densidade a partir da distância em que tudo some: `fog_density ≈ 3.912 / visibilidade_em_metros` (névoa exponencial do Godot).
| Visibilidade | Densidade | Aparência |
|---|---|---|
| 10000 m | 0.0004 | ar limpo, montanha distante desbota |
| 4350 m | 0.0009 | o nosso valor atual (bruma leve) |
| 2000 m | 0.002 | bruma |
| 500 m | 0.008 | neblina |
| 150 m | 0.026 | névoa |
| 40 m | 0.098 | névoa densa / terror |
| 15 m | 0.26 | não se vê o outro lado da rua |
- Névoa rente ao chão: `fog_height` + `fog_height_density`; altura 1–3 m para névoa de chão, 5–20 m para vale.
- Hora dourada com profundidade: visibilidade 2000–5000 m, cor da névoa (1, 0.85, 0.7).
- Névoa volumétrica (`volumetric_fog_*`): densidade do mesmo jeito (aproximado, conferir no print). Anisotropia 0.6–0.8 para brilho em volta das luzes e raios de luz; 0 deixa chapado.

### Raios de luz (god rays) — precisa dos quatro
1. Luz forte direcional (sol ou spot) com sombra e `light_volumetric_fog_energy` > 0.
2. Algo com frestas na frente (janela, vitral, galhos, ripas).
3. Névoa volumétrica com densidade 0.01–0.05 e anisotropia 0.6–0.8.
4. Câmera olhando em direção à luz.
- Em interior (catedral, cripta, casarão) é o maior ganho visual por custo.
- Mais barato: cartões de névoa (planos voltados à câmera, alpha suave) no fundo, longe de objetos para não mostrar o corte.

## Climas de área
| Clima | Luz | Atmosfera | Pós |
|---|---|---|---|
| Terror (cripta, mata à noite) | uma fonte motivada, lua baixa ~12°, tom ciano doentio | névoa 35 m rente ao chão (1.5 m) entre câmera e alvo | saturação ~0.55, mais contraste, vinheta funda; ameaça em silhueta |
| Embaixo d'água / gruta alagada | luz de cima, 70° | névoa uniforme ~30 m (turva = 8 m), tom verde-azulado | saturação ~0.9; cáustica falsa = Voronoi animado somado no shader do chão; partículas flutuando |
| Calor / deserto / incêndio | sol alto 45°, sombra curta | bruma quente 3000 m | brancos estourando de leve; tremor de calor por distorção na tela; poeira no ar |
| Poente / dourada | sol 0–8°, contraluz e rim no personagem | bruma 2000–5000 m quente | glow com threshold 1 (bloom ou fog glow) |
- Ordem do grade: glow (threshold 1) → balanço de branco → saturação → (dispersão de lente leve 0.01–0.03 só no estilizado).

## Clima (chuva, neve, molhado, poeira, brasas, relâmpago)
Clima no jogo é sistema do Godot: `GPUParticles3D` + `GPUParticlesCollisionHeightField3D` para parar no chão e telhado. Do Blender vêm só malhas e máscaras (cor de vértice: R poça, G neve, B parede; exportar glTF com cor de vértice ativa). Nunca exportar gota ou floco como malha.

### Chuva
- Velocidade: gota fina 2–4 m/s, normal 6.5–7, forte 9.
- Gota é risco esticado, não bolinha: comprimento ≈ velocidade × metade do tempo de quadro (7 m/s a 60 qps ≈ 6 cm; em vídeo 24 qps ≈ 15 cm).
- Densidade **visível** é bem menor que a física: 5 (fraca) / 15 / 40 / 80 (tempestade) riscos por m³ em volta da câmera. Tempestade se vende com vento e névoa, não com mais partículas.
- Vento inclina: 2–5 m/s inclinação leve, 10+ tempestade. Rajadas = variar o vento.
- Chuva só aparece com luz de trás ou de lado (poste, janela, céu claro atrás). Luz de frente some com ela. Contra céu claro ela lê escura; contra fundo escuro lê clara.
- Respingo: coroa de 2–4 cm, vive 50–100 ms, na normal da superfície.
- Esconder gotas a menos de 1.5 m da lente (bolhas enormes estragam a imagem).
- Orçamento: PC milhares de partículas GPU presas à câmera; nunca geometria por gota.

### Chão molhado
- Material poroso (pedra, terra, madeira, tecido, telha) **escurece 20–50%** quando molhado. Metal, vidro e plástico não escurecem, só ganham película.
- Roughness cai muito molhado. Poça é espelho (roughness ~0.02) e apaga o relevo de baixo (normal achatada).
- Poça só em face virada para cima e em parte baixa. Borda secando um pouco mais escura vende o efeito.
- Escorrido nas paredes: ruído vertical.
- Contradição com a style-bible ("sem roughness em pedra"): molhado é exceção controlada por máscara; seco continua sem roughness.
- Juntar camadas: névoa + riscos + respingo/ondinha + reflexo molhado. Uma sozinha parece falsa.

### Neve, poeira, cinza, brasas
- Neve: cai 0.5–1.5 m/s balançando; floco 2–10 mm. Albedo fresca 0.8–0.9, velha 0.6–0.8, suja 0.4–0.6. Assenta em face para cima, afina nas bordas, falta embaixo de beiral.
- Poeira: minúscula, lenta, flutuando; só aparece dentro de feixe de luz (junto com raios de luz).
- Cinza: flocos chatos caindo devagar girando, cinza-escuro (depois de incêndio ou explosão).
- Brasas: emissivas laranja forte, sobem balançando, vida curta; com glow e uma luz quente perto do fogo.

### Relâmpago
- Clarão = 3–4 descargas com 40–60 ms entre elas, 0.2–0.5 s ao todo; pico e queda de ~2 quadros, sem suavizar (corte seco).
- Luz fria (~8000 K) vindo do lado do raio, mais forte que a lua; o céu pisca junto.
- Raio com tronco brilhante + brilho em volta, ramificando para baixo.
- 1–3 clarões por cena. Piscar sem parar vira estrobo.

### Temporal que se forma (`features/sky/storm.gd`)
- Um número só (`amount`, 0 céu aberto a 1 fechado) manda em nuvem, luz, chuva, raio e som; serve para o clima de um andar e para a magia que fecha o tempo.
- Em degraus, cada um com o seu som, para quem joga ler a piora: chuva 0,30, clarão dentro da nuvem 0,36, raio no chão 0,58, granizo 0,80. Com todos juntos desde o começo não há para onde crescer.
- Clarão dentro da nuvem a 0,6 do raio que cai. Trovão atrasa pela distância (340 m/s); estalo até ~320 m, mais longe só ronco.
- Debaixo de teto a chuva cai só lá fora e o som baixa ~10 dB.
- Céu aberto: nada disso roda (nem partícula, nem som, nem conta por quadro).

## Materiais e luz (armadilhas)
- Material emissivo não ilumina nada: janela acesa ou brasa que deve clarear o entorno precisa de luz de verdade (ou GI assado).
- Textura de cor em sRGB; normal, rugosidade, máscara e altura em linear. Trocar isso lava ou escurece tudo.
- Repetição de textura tirada do tamanho real da malha (metros por ladrilho), nunca número chutado.
- Instanciar reduz chamadas de desenho, não triângulos: prop muito repetido ainda precisa de LOD/orçamento.
- Personagem e cenário com a luz vindo do mesmo lado; sombra presente e na direção do sol.

## Lente e luz de print, vitrine e trailer
- Godot `Camera3D.fov` é vertical. Equivalência (sensor 36×24): 24 mm ≈ 53°, 35 mm ≈ 38°, 50 mm ≈ 27°, 85 mm ≈ 16°, 135 mm ≈ 10°.
- Ambiente e interior: 24–35 mm, câmera nivelada (linhas verticais retas). Natural: 50 mm. Personagem e objeto: 85–135 mm (sem distorção).
- Vitrine de personagem/objeto: vista 3/4 com câmera 10–25° acima; luz principal 45° de lado e 30–40° de altura, preenchimento do lado oposto com ⅓ da força, rim atrás para recortar a silhueta. Fundo cinza neutro.
- Aprovar asset no jogo sob 2–3 luzes (meio-dia, dourada, noite); material bom aguenta as três.
- Composição: terços (horizonte fora do centro), linhas guiando, espaço acima da cabeça; produto centralizado e simétrico.
- Profundidade de campo depende da escala certa da cena; cena fora de escala estraga o desfoque.
