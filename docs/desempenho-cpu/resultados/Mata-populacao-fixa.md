# Cena de diagnóstico: mata parada com população controlada

Compara o runtime intermediário do PR (a9a1d088) e a segunda rodada completa de CPU. O mundo, física, desenho da geometria, AI, modelos e animações permanecem na cena Hub real. Somente para este experimento, o ponto de injeção de testes `CreatureRings.use_sites` troca o sorteio de bandos por uma formação prescrita. São 45 atores (16 javalis, 5 slimes, 1 slime grande, 9 lobos, 6 goblins, 3 bandidos, 3 vacas, 2 cavalos), com posição de cada um calculada no terreno real, tamanho/rotação, bando e semente próprios idênticos em cada versão. Não se reduz a população entre os lados.

Para não mudar de cenário ou de população no meio do controle, a câmera do jogador acompanha a posição ancorada, o jogador e as criaturas não perdem HP nem gastam recursos; a IA física segue ativa. Isso **não mede jogo livre**, combate mortal, exploração ou renderização. Cada processo reinstancia a população duas vezes, 480 quadros por repetição. A cena aborta se o mundo não estabilizar. Antes e depois registramos para cada ator espécie, escala, variante de arco, posição 3D, rotação, humor, vida e quantos vizinhos estão a 15m. Os 45 valores são ordenados pelo ID lógico de criação, nunca pelo ID variável do engine.

| Ordem | Variante | Repetição | Média (ms) | p99 (ms) | CPU total (ms/quadro) | Ajuste máx. da âncora (m) |
|---:|---|---|---:|---:|---:|---:|
| 1 | base | mata_45_fixos_1 | 4.639 | 8.081 | 5.562 | 0.499 |
| 1 | base | mata_45_fixos_2 | 4.762 | 7.629 | 5.479 | 0.499 |
| 2 | full | mata_45_fixos_1 | 5.439 | 10.176 | 6.208 | 0.499 |
| 2 | full | mata_45_fixos_2 | 6.026 | 16.143 | 6.729 | 0.499 |
| 3 | full | mata_45_fixos_1 | 4.899 | 10.307 | 5.917 | 0.499 |
| 3 | full | mata_45_fixos_2 | 5.096 | 11.199 | 6.146 | 0.499 |
| 4 | base | mata_45_fixos_1 | 4.840 | 8.086 | 5.438 | 0.499 |
| 4 | base | mata_45_fixos_2 | 4.828 | 6.960 | 5.625 | 0.499 |

Alvos no grupo global do jogo (além de descrever os 45 controlados): 55. A assinatura de atores usa os 45 prescritos; a assinatura de censo por espécie também inclui os demais atores que o jogo já mantém. A âncora de teste é a posição de colocação do herói: ela repõe o personagem a cada tick; a adaptação de altura de colisão é registrada separadamente. Portanto o critério de estado igual desta sonda não implica fidelidade integral à caminhada livre.

**Resultado** (todas as observações):
- frame_mean_ms: 4.767 → 5.365 (+12.5%).
- frame_p99: 7.689 → 11.956 (+55.5%).
- physics_phase_ms: 3.067 → 3.413 (+11.3%).
- process_cpu_ms_per_frame: 5.526 → 6.250 (+13.1%).
- estado inicial completo dos 45 atores: 16/16 combinações base/completa.
- estado final completo dos 45 atores: 1/16 combinações base/completa.
- mesmas células iniciais de terreno: 16/16 combinações base/completa.
- mesmas células finais de terreno: 16/16 combinações base/completa.
- censo inicial, incluindo eventuais atores fora da formação: 16/16 combinações base/completa.
- censo final: 16/16 combinações base/completa.
- mesma posição inicial do jogador: 16/16 combinações base/completa.
- mesma posição final do jogador: 16/16 combinações base/completa.

Não considerar idêntico o mundo todo só pelo censo ou pelo hash inicial: simulação de física/AI, outros NPCs, streaming e o SO podem evoluir de forma distinta. A aprovação/negação de um patch requer considerar a dispersão por processo, não contar as duas exposições de um processo como duas máquinas independentes.
