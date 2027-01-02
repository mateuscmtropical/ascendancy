# Foco adicional: magias e destruição de terreno

Pedido ampliado durante R1. O limiar para R4/R5 e as 27 áreas do plano não mudam. Os custos abaixo serão separados: não contar duração da animação, tempo de GPU ou silêncio de áudio como economia da CPU.

- **Magia usada pelo jogador:** reproduzir carga, soltura, voo/varredura, primeiro impacto, dano e recuperação pelas entradas existentes. Incluir bola de fogo, corte e explosão. Não alterar arte, partículas, mira, mana, dano, alcance, cadência ou áreas reservadas.
- **Chão e colisão:** testar o primeiro impacto em um terreno intacto, bola de fogo em chão já deformado, explosões sobrepostas, travessia de borda de dois chunks e área grande fora das cidades. Comparar bytes de alturas, máscara de queima, malha de colisão e estado das células/plantas. A igualdade desses campos não equivale a uma captura Forward+.
- **Medição:** cronometrar separadamente a chamada inicial, o trabalho adiado, o custo total de CPU de todas as threads e picos de quadro nos replays completos. Os cenários determinísticos de terreno, que forçam a conclusão das filas, serão identificados como tal: não são FPS nem latência de apresentação real.
- Preservar resultados sem ganho e incompatibilidades de estado. Não trocar fidelidade por tempo. Se o cenário, a quantidade de fogo ou crateras ou os dados físicos divergirem, investigar sem atribuir uma aceleração à mudança.

## Recuperação da execução R1

Durante o primeiro bloco de mundo/cidade/masmorra, o volume de trabalho foi reinicializado. O controle de referência chegou às 23 etapas; a primeira passagem candidata não terminou de forma recuperável. O bloco interrompido **não** conta como evidência de ganho. A cópia do código de jogo e testes foi restaurada a partir da cabeça congelada `d8416750`; 1.383 scripts foram confrontados com os blobs do Git. A suíte e os quatro processos de medição recomeçam isolados e não somam contagens às da tentativa perdida. Todos os resultados focais publicados antes da interrupção permanecem disponíveis em [R1](R1). Sem merge.
