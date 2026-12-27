# Ascendancy: revisão gráfica Astra

Este trabalho nasceu em `teste/jogar` no commit `d524fe1231ef2d0ae58ce3e98e3839a9bb9edca6`. A branch de desenvolvimento é `astra-graphics`; a base não foi modificada.

**O que se buscou:** distinguir os planos da paisagem sem aumentar saturação ou contraste globalmente. O céu deve continuar parecendo entardecer mesmo de costas para o sol, com cristas douradas e sombras lilases. As copas devem ler como volumes à média distância; as falésias, como planos de rocha, preservando a textura de perto. A comparação busca direção artística, não a reprodução de mapas ou criaturas das referências.

## Evidência de componentes — não são capturas de gameplay

| Ensaio | Leitura e limite |
|---|---|
| [Céu a 135° do sol: primeira proposta e revisão](hora-dourada.jpg) | As duas imagens usam o shader do jogo e os mesmos atlas, direção, horário e nuvens. A primeira proposta estava fria; a revisão preserva calor até no lado oposto ao sol. Mesa EGL, sem pós-processamento da cena. |
| [Luz do sol em objeto de teste: base e revisão](disco-solar.jpg) | Luz direcional extraída do Godot; iluminação Lambert aproximada na esfera/plano. Não é a catedral, uma foto do mapa ou prova de sombras no jogo completo. |
| [Copa: base e revisão](copa.jpg) | Malha, texturas e partes vertex/fragment/light reais da árvore `tier_tree_1`, em luz de controle. Frente e contraluz conservaram a máscara; a 270 m o ensaio não mudou pixel algum. Não substitui observação em movimento. |

## Alterações e onde ajustar

- **Céu / luz** (`art/shaders/sky.gdshader`, `art/materials/sky.tres`, `features/sky/sky_palette.gd`): o shader conserva o atlas e o número de camadas. O preenchimento dourado do céu é **0,84**, o das nuvens **0,86**, o intervalo da crista **0,28–0,93** com peso **0,56**, e o ombro de luz **1,04**. No horário `0.465`, direção idêntica (sol a **8,87°**) e cor de luz inalterada **(1,00; 0,84; 0,58)**; energia observada **1,6823 → 1,7858**. Refaz o volume das nuvens sem retirar a luz do sol. O teste de meio-dia/noite conserva os valores de ambiente; dois ângulos do céu noturno não mudaram na prova isolada.
- **Copas** (`art/shaders/foliage_canopy.gdshaderinc`, `features/wilds/wilds_foliage.gd`): `crown_mass_strength=1,0`, `crown_dome_target=0,42`, `crown_diffuse_gain=0,32`. Dá coesão à luz entre **6–24 m** e volta ao visual do atlas entre **180–265 m**. A resposta direcional compensa a segunda multiplicação pela cor da folha; a das luzes pontuais permanece. Preserva o alfa e encaminha os parâmetros às variantes de material.
- **Pradaria / rocha** (`art/shaders/wilds_ground_color.gdshaderinc`): `meadow_mass_strength=0,85`, `cliff_plane_strength=0,75`. Repondera texturas já lidas; não adiciona textura, passe nem geometria. No ensaio a **6 m**, a relva não mudou e a maior diferença da rocha foi de **1/255**. A **250 m**, o desvio da luminância na amostra de relva passou de **0,0118 a 0,0301**; na rocha, de **0,0695 a 0,0825**. O teste não prova ausência de repetição ou cintilação em escala de mapa.
- **Margens** (`world/riverbank_paint.gd`, `art/materials/riverbank_paint.tres`, `world/wilds_chunk_builder.gd`): depósitos largos de argila úmida **(0,39; 0,43; 0,34)** e areia clara **(0,72; 0,64; 0,46)**. Ruído determinístico por vértice (semente **239**, frequência **0,03125**), só dentro da faixa de margem já existente. Não há amostragem nova por pixel, mudança de altura ou colisão; o canal que o jogo usa para água e vegetação continua igual.
- **Criaturas:** nenhum modelo, rig, animação, material de lobo comum nem telégrafo de combate foi alterado. A referência de criatura orientou o contraste; não justifica transformar os lobos do jogo ou diminuir a leitura dos sinais dos chefes.

## Validação e próxima revisão

Rodaram **68/68 testes GUT** focados no Godot **4.7.2**, além de **5/5** testes de contrato do utilitário. Os novos testes isolados de atmosfera, margens e superfícies passaram. O encerramento da suíte focada continua relatando as mesmas **6.541 instâncias ObjectDB e 16 recursos** observados na base. Não confundir um processo headless com render da cena: o driver dummy não desenha frames.

[Como tirar fotos A/B e medir em hardware real](../../tools_src/astra_graphics/README.md). Para comparar o mapa, use a mesma câmera, resolução, hora, semente e renderer. Compare cidade à hora dourada, vale e água ao meio-dia, a árvore à noite e uma vista de personagem. A meta de **60 FPS / 6 GB** não pode ser aferida nestas amostras. Não declare equivalência às referências ou cumprimento da meta sem prova no mapa e na GPU-alvo.

[Segunda rodada: estudos de bosque, catedral, rochedos e paisagem](segunda-rodada.md).

[Terceira e quarta rodadas: relva, calçamento, cidade e caminhos](terceira-quarta-rodadas.md) — prévia CPU intermediária, ainda sem validação visual/performance no jogo completo.

[Quinta rodada: solo pintado e silhueta dos Arcos Longos](quinta-rodada.md) — revisão CPU restrita, provas de mundo e regressão da arcaria; GPU permanece pendente.
