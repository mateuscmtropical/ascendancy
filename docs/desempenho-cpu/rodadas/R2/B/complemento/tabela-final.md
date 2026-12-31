| Ensaio com Godot 4.7.2 | Antes | Depois |
|---|---:|---:|
| R1 Criaturas: 25.000 consultas, lotação cheia, sem relógio | 197,407 ms | 200,853 ms |
| R1 Criaturas: 25.000 consultas, lotação cheia, com relógio | 217,244 ms | 213,044 ms |
| R1 Criaturas: 25.000 consultas, vaga livre, sem relógio | 207,005 ms | 9,044 ms |
| R1 Criaturas: 25.000 consultas, vaga livre, com relógio | 237,899 ms | 26,509 ms |
| R1 Criaturas: 40.000 escolhas do próximo nascimento | 60,828 ms | 31,640 ms |
| R1 Ícones: 5.000 liberações de cache destacado sem tarefa | 14,266 ms | 14,097 ms (neutro) |
| R1 Ícones: fechamento com tarefa ocupada por 10 ms controlados | falha no original | conclusão segura em 10,374 ms |
| R1 Missões: 40.000 travessias de área | 18,622 ms | 40,899 ms no protótipo — **revertido à base** |
| R1 Missões: 400 travessias e 64 eventos por ciclo | 104,703 ms | 60,804 ms no protótipo — **ganho sacrificado na reversão** |
| R2 Bola de fogo: 9.000 voos contra paredes | 154,562 ms | 136,714 ms |
| R2 Bola de fogo: 9.000 voos contra quebráveis | 246,989 ms | 215,900 ms |
| R2 Bola de fogo: 9.000 voos contra chão | 167,266 ms | 146,873 ms |
