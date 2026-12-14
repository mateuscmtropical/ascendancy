# Passagem de bastão: Telas

Ramo: `telas/morte-nivel-inventario`. Este arquivo é a memória entre rotinas na nuvem (até 3 rodadas). Cada rodada LÊ este arquivo
primeiro, continua do ponto marcado e, ANTES de terminar, reescreve as seções "Estado" e "Próximo passo" e dá push.

## Itens desta frente
- P13 morte do boneco; P14 subida de nível; P15 inventário (três zonas com o herói no meio); aviso de saque (loot) ancorado
Texto completo de cada item (evidência, alvo, o que falta): `docs/auditoria/2026-12-09_comparacao.md`.

## Estado (14/12/2026, fim do dia, escrito pelo orquestrador)
Último commit c132487d (WIP do fim do dia, sem teste: inventory, equipment_panel, inventory_detail/screen/style, item_card, item_marks, item_stats, level_up_banner, defeat_screen, loot_toast e testes). Regras P13/P14 como no Elden Ring (decisão do dono de 13/12: 'faça com base nas referências'). Pesquisa do dono-agente em Downloads (não disponível na nuvem). Perguntas abertas: texto 'YOU FELL' e alternativas; câmera lenta na morte (~0,35 s, KILL_SLOW_SECONDS = 0 desliga); visual do painel de nível.

## Próximo passo
Começar pelo primeiro item da lista acima que não esteja FEITO, conferindo o código atual do ramo.

## Registro das rodadas
(cada rodada acrescenta 1 bloco: data/hora UTC, commits, testes rodados com resultado, o que ficou pela metade)
