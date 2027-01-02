# Cruzamento na mesma execução: protocolos B na mata

Cena diagnóstica, não medição de FPS gráfico. O jogador fica ancorado, 45 criaturas reais continuam a pensar, mover, perseguir e lutar. Em cada época, todas as 16 combinações (separação de bando; passos; entrada e mapa; bit placebo sem efeito) aparecem uma vez em ordem embaralhada por semente fixa. A segunda exposição inverte a ordem de cada época. Cada bloco dura 24 ticks; pré-carga e escrita de log ficam fora dos blocos. Os dois corpos de cada função têm despacho simétrico e são copiados, sem alteração de algoritmo, da base intermediária e do candidato. É uma análise complementar: não repete a montagem do cenário e não avalia caminhos inativos.

512 blocos, 32 épocas completas, 12,288 ticks medidos. Efeitos em %; contraste pareado por época (bootstrap determinístico de épocas, 5.000 replicações, intervalo 95%; épocas vizinhas não são processos independentes).

| Intervenção | Parede | CPU principal | CPU total | Pensamentos/tick |
|---|---:|---:|---:|---:|
| Separação (criaturas) | +1.15% [-0.71; +3.48] | +1.16% [-0.51; +3.38] | +0.92% [-2.31; +4.43] | +0.46% [-0.31; +1.34] |
| Passos (áudio) | +0.17% [-1.91; +2.69] | +0.16% [-1.73; +2.65] | +0.22% [-3.20; +3.92] | -0.93% [-2.82; +0.59] |
| Entrada parada + mapa | -1.62% [-3.52; +0.28] | -1.36% [-3.29; +0.34] | -2.46% [-5.20; +0.51] | -0.16% [-1.28; +0.90] |
| Placebo (código idêntico) | -1.15% [-3.30; +0.88] | -1.06% [-3.13; +0.75] | -1.60% [-4.41; +1.27] | +0.75% [-0.41; +2.10] |
| Três ligados vs três desligados | +0.10% [-3.42; +3.74] | -0.08% [-2.73; +2.68] | -0.38% [-6.53; +6.27] | -0.08% [-1.97; +1.78] |
