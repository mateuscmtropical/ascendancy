# Espada fluida: estado (rascunho para o dono jogar)

Branch `combate/espada-fluida`, a partir de `combate/animacoes` (e0c89b5). PR em rascunho, nada mesclado.
Pedido do dono: "o combate com espada é muito travado e de curto alcance; fisicamente certo, mas não
é divertido". Pesquisa e limites dela: `docs/research/espada_fluida.md`.

## Aviso sobre as fontes

A rede da sessão bloqueou as wikis e os artigos; só trechos de busca foram lidos. **Nenhuma fonte
deu o avanço em metros nem os quadros do golpe leve de Elden Ring ou do Zelda TotK.** Os números
abaixo são pontos de partida (o "~1 m por golpe" vem da nota antiga do dono) e **todos precisam
do seu ajuste jogando**. Nada foi apresentado como medido.

## O que mudou (um botão por número, todos `const`)

| Mudança | Valor | Onde | Base |
|---|---|---|---|
| Avanço do corpo no corte parado (perfil em sino, soma exata) | diagonal 1,0 m, horizontal 0,8 m, golpe de cima 1,3 m | `UnarmedFighter.LUNGE_METERS_BY_MOVE` | nota do dono (~1 m em Elden Ring); root motion cedo parece mais rápido (louislefebvregd.com) |
| Janela do avanço | de 10% do tempo até o acerto até 0,04 s depois | `SlashFlow.LUNGE_START_SHARE`, `LUNGE_AFTER_STRIKE_SECONDS` | chute; acerto continua no mesmo quadro do clipe |
| Alcance do arco da lâmina | 1,0 → 1,4 m à frente do corpo (borda ~2,25 m, fora o avanço) | `UnarmedFighter.STRIKE_REACH_BY_ATTACK` | chute |
| Velocidade do clipe dos cortes | 1,12x | `SlashFlow.SLASH_SPEED` | chute (menos armar parado) |
| Próximo corte entra antes | 0,1 s antes do fim da continuação | `SlashFlow.CHAIN_EARLY_SECONDS` | tempo morto = "travado" (God of War, gamedeveloper.com); Patch 1.09 de Elden Ring encurtou recuperação |
| Próximo corte pula o começo do armar | entra com 0,05 s do clipe andado | `SlashFlow.CHAIN_ENTRY_SECONDS` | chute |
| Andar solta a recuperação | corte parado, após o acerto e o ponto de encadeamento, sem pedido novo | `UnarmedFighter._is_walk_cancel_ready` | cancelamento parcial (God of War) |

Já valia antes e agora tem teste: esquiva e escudo cortam o corte em qualquer quadro (`cancel()`).
O apertar guardado já era mantido do começo do golpe até o ponto de encadeamento (0,4 a 0,8 s, bem mais
que os 3 a 10 quadros de jogos de luta); não mudei. Hit-stop (0,07 s) e tremor ficaram como estavam.

Arquivos: `features/combat/slash_flow.gd` (novo), `unarmed_fighter.gd`, `features/player/weapon_hands.gd`
(`lunged`), `player_controller.gd` (uma linha; o arquivo está em exatos 500 linhas).

## Testes

- Novos: `tests/unit/test_sword_flow.gd`, 11/11 passam (distância do avanço por corte, janela, andando não
  avança, alcance, encadeamento antecipado, apertar guardado, cancelar andando, esquiva e escudo).
- Suíte unitária inteira: 1406 testes, 1403 passam, **3 falham, todos em `test_creature_balance.gd`**.
  gdformat e gdlint limpos.

## Simulações (lutas roteirizadas, `--fixed-fps 60`, mesma semente)

Antes = e0c89b5, depois = este branch. Vida perdida em % da barra; tempo em segundos.

| Luta | Antes | Depois |
|---|---|---|
| javali, espada, 1 | venceu, 28,6%, 3,75 s | venceu, 0%, 2,53 s |
| javali, espada, 2 | venceu, 27,6%, 4,30 s | venceu, 0%, 3,50 s |
| slime, espada, 1 | venceu, 0%, 1,97 s | venceu, 0%, 1,75 s |
| slime, espada, 5 | venceu, 16,0%, 4,82 s | venceu, 46,0%, 5,93 s |
| slime, escudo+esquiva, 5 | venceu, 35,2%, 8,33 s | **caiu**, 97,1%, 26,07 s |
| lobo, escudo+esquiva, 2 | venceu, 41,3%, 11,45 s | venceu, 15,9%, 10,48 s |
| lobo, escudo+esquiva, 4 | venceu, 59,7%, 26,23 s | venceu, 91,6%, 16,78 s |
| bandidos, espada, 3 | **caiu**, 98,6% | venceu, 39,9%, 10,30 s |
| bandidos, escudo, 3 | venceu, 30,5%, 19,57 s | venceu, 69,6%, 19,73 s |
| goblin, escudo, 1 | venceu, 10,1%, 10,23 s | venceu, 7,0%, 6,30 s |

Os 3 testes que falham são metas de dificuldade antigas, não regressão de lógica: javali x2 com espada
(esperava perder > 27%, perdeu 0%), slime em bando com escudo (esperava vencer com esforço, caiu) e
bando de bandidos contra espada simples (esperava cair, venceu). **Não retunei criatura nenhuma nem
inventei meta nova.** O piloto de teste nunca foi feito para o avanço do corpo, então parte do efeito
(escudo e esquiva piores, espada melhor) pode ser a tática roteirizada e não o jogo real. Decisão
sua: ajustar os valores acima, ou aceitar e atualizar as metas.

## Quadros de comparação

Não renderizei quadros: a sessão não tem placa de vídeo e o combo não foi gravado. Só se prova aqui
tempo de script e testes. Os clipes não foram mexidos (sem Blender); o avanço é por código, então o
corpo desliza enquanto o clipe segue parado nos pés. **Conferir no jogo se não patina** e se o
encadeamento 0,1 s mais cedo estala na troca de pose.

## O que ainda precisa do seu teste jogando

1. Avanço de 1 m: muito, pouco, patinando? (`LUNGE_METERS_BY_MOVE`)
2. Alcance 1,4: pega onde parece que a lâmina chega? (`STRIKE_REACH_BY_ATTACK`)
3. Combo sem tempo morto: `CHAIN_EARLY_SECONDS`, `CHAIN_ENTRY_SECONDS`, `SLASH_SPEED`.
4. Cancelar andando: a pose pula ao soltar a recuperação?
5. Decidir o que fazer com os 3 testes de balanceamento.
