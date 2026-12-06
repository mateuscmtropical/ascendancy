# Inventário e HUD — status (ramo `ui/inventario`)

## Feito (2026-12-06)
- Suíte inteira no ramo: 1128 de 1131. As 3 falhas são as conhecidas que vêm do main (`test_fireball_trail` ×2 e `test_render_waits`), corrigidas no PR #164. Nenhuma outra.
- Abas do trilho: símbolos desenhados (espada na diagonal, cristal lapidado) no lugar do render 3D de um item; a aba escolhida é um círculo creme com o símbolo escuro.
- Cartões: contorno fino com o mouse em cima, contorno cheio no escolhido; foco do teclado (setas andam pela grade e escolhem; Tab/Shift+Tab trocam de aba; ao abrir, o cartão escolhido já tem o foco).
- Aba vazia: aviso no lugar da grade ("Nenhum material ainda...") e painel escondido.
- Embaixo, "Qualidade: maior/menor primeiro" inverte a ordem pela raridade (mesma raridade: ordem do catálogo), mantendo o item escolhido. Nada de moeda ou capacidade falsa.
- HUD: vida do herói verde como no Genshin (antes vermelha).
- Presa de javali refeita em `tools_src/build_loot_items.py` (`swept_tusk`): curva, afinando até a ponta, raiz marrom-escura e faixa amarelada; antes lia como pena branca.
- Palco leve de prints `tests/shots/inventory_shots.tscn`; `--loot=0` também no `sword_shots`.
- Prints de revisão em `revisao/noite`, pasta `revisao/inventario/`. PR em rascunho: #167.

## Pendências e dúvidas para o dono
- Não deu para abrir prints de referência do Genshin: a rede da nuvem só alcança o GitHub (wiki e sites de imagem bloqueados). A comparação foi de memória. Conferir com print real:
  - No Genshin as abas do inventário ficam numa fileira no topo, não num trilho à esquerda (eu acho, não confirmei). Mantive o trilho.
  - O anel da estamina do Genshin pode ser amarelo, não verde. Não mexi.
- Arma no Genshin mostra "Lv." no rodapé do cartão; aqui mostra a quantidade porque arma ainda não tem nível.
