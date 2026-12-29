# Conferência do arsenal e das capas · 29/12

O [guia de arte](../../docs/art/arsenal.md) reúne as referências e explica como repetir cada tomada. A base do primeiro comparativo é `cc0cc040`, anterior às mudanças de Aldric, Grashnak, Floodwatch e Tidewake. O segundo parte de `88ebe2fe` e acompanha as peças que já existiam nos inventários.

## Capas

| Malha | Partes antes e depois | Maior aresta em repouso antes e depois |
| --- | --- | --- |
| Aldric | 7 → 1 | 35,95 → 7,99 cm |
| Herói | 7 → 1 | 33,91 → 8,12 cm |
| Heroína | 7 → 1 | 33,87 → 8,06 cm |
| Grashnak | 1 → 1 | 15,93 → 5,47 cm |

A rolagem mostrou um defeito na região lombar mesmo depois de corrigir a barra. Simulei a mola sobre os clipes brutos e medi a altura de cada vértice no espaço do esqueleto. Ao incluir a dobra de `c0ad2630`, as alturas mínimas mudaram de −15,11 para 3,10 cm no herói e de −14,90 para 3,22 cm na heroína. Na sequência completa de repouso, corrida, corte, rolagem, salto e golpe descendente, nenhum dos 992 quadros simulados atravessou o plano de apoio depois do ajuste.

Para o rei, testei a interseção de segmentos do corpo com os triângulos da capa em 38 poses e durante a interpolação das chaves, a 30 amostras por segundo. Com três valores de vento foram 492 combinações no puxão da corrente, 315 no salto e 261 na sequência de machado. Não encontrei cruzamentos do tronco ou das pernas nessas combinações. A altura mínima foi de 4,8 cm. A cinemática aproximada não inclui a mistura final das animações pelo motor.

## Conjuntos do armeiro

| Equipamento | Corpo masculino, triângulos | Corpo feminino, triângulos |
| --- | ---: | ---: |
| Floodwatch, elmo | 2.718 | 2.718 |
| Floodwatch, peitoral | 11.789 | 11.726 |
| Floodwatch, manoplas | 5.308 | 5.307 |
| Floodwatch, grevas | 5.308 | 5.308 |
| Coalward, capuz | 3.584 | 3.584 |
| Coalward, sobretudo | 11.305 | 11.306 |
| Coalward, luvas | 3.176 | 3.168 |
| Coalward, botas | 5.315 | 5.315 |

O elmo masculino passou de 43,4 para 29,6 cm de largura. Tidewake tem 3.924 triângulos. Kilnfall tem 2.352 e conserva o alinhamento das duas mãos com o machado do rei. Os oito GLBs de couro mantiveram as 65 juntas e as matrizes de vínculo originais. Regenerar as oito peças, a arma e os três WAVs produziu os mesmos bytes.

Os quatro testes de `c31d8102` passaram com NumPy. A síntese em 44.100 Hz gerou sons de 0,83 s, 0,37 s e 0,97 s. O pico isolado de cada arquivo foi de 84,4% da amplitude digital máxima. O teste da mixagem requer o áudio do jogo.

## O que falta conferir

A prova de imagem em 1920 × 1080, o som da gravação, os testes no Godot e a aprovação visual continuam pendentes nesta etapa. Conferir os dois corpos em repouso e em luta, as costas na rolagem, o instante em que a ponta da arma atinge o alvo, a reação da vítima e a dissipação do efeito.
