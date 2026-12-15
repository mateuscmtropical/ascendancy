# Bastão — Gráficos (frente "graficos/fable")

Status: começando. Pedido do dono (15/12): "melhorar o gráfico do jogo", sem perder fps e sem perda visual.

## Estado
- Prints do ANTES (PC do dono, 15/12) em `docs/review/graficos/antes_*.jpg`: vila (avenida, gramado, spawn),
  acampamento (dentro e mundo), herói de couro.
- Plano anterior do agente Neon (14/12), lido mas não executado: `docs/review/graficos/plano_neon_2026-12-14.md`.
  Há um WIP dele no ramo `graficos/neon` (commit 14c658f0) — leia antes, aproveite o que valer.
- `tools_src/shot.sh` e `tools_src/fps_bench.sh` aceitam `GODOT=<caminho>` (para rodar fora da pasta com `tools/`).
- Nenhuma mudança visual feita ainda; nenhum alvo escolhido.

## Próximo passo
1. Comparar os prints do antes com o estilo de referência do jogo (cel estilizado: faixas de cel, sombras coloridas,
   grama cheia, névoa quente/roxa — ver memória de qualidade visual no CLAUDE.md/docs) e com jogos de referência
   (Genshin, Zelda BotW/TotK, Elden Ring). Escolher 3 alvos de maior ganho visual com custo de fps ~zero
   (ex.: cor/tonemap/névoa/céu, sombreamento cel do terreno e da grama, contorno), escrever no bastão com a referência.
2. Implementar um alvo por vez em commits pequenos, com teste GUT quando houver lógica.
3. Na nuvem não há tela: deixar a cena/comando de print pronto e marcar "falta print + fps no PC do dono".

## Armadilhas
- fps só vale medido no PC do dono (bench padrão em tela cheia); na nuvem, só contagem de desenhos/tempo de script.
- Sem perda visual e sem custo de fps: qualquer efeito novo precisa de número de custo no bastão.
- Números escolhidos levam "número do Claude, dono não escolheu".

## Registro das rodadas
- 15/12 (PC): Fable turno 1 tirou os prints do antes; parado pelo dono antes de escolher alvos. Bastão escrito pelo
  orquestrador.
