---
name: game-design
description: Desenhar mecânica, missão, andar/capítulo, história, diálogo, menu, HUD ou tela de inventário/personagens antes de implementar. Ficha completa de cada interação, história em causa e efeito, plano por andar com o que cada um precisa, cores de protótipo e conferência item a item. Use antes de escrever código de uma mecânica ou tela nova.
---

# Game design

Mecânica e apresentação se desenham juntas e se implementam separadas: interface → mecânica (dona das regras e do estado) → motor. A interface nunca guarda uma segunda cópia do estado do jogo.

## Ficha de cada interação
| Campo | Decisão |
|---|---|
| Intenção | o que o jogador quer e como descobre que pode |
| Regras | pré-requisitos, custo, resultado |
| Entrada | gatilho, mira, confirmar, cancelar, interromper |
| Estados | indisponível, pronto, ativo, sucesso, falha, volta |
| Retorno | sinal no mundo, HUD, câmera, animação, som, efeito em cada troca de estado (skill `game-feel`) |
| Aceite | como um jogador entende, completa e repete |
- Todo botão faz algo; toda informação na tela vem de um estado ou evento real. Definir o estado desligado e o de erro.
- Retorno no mundo ou na tela: escolher de propósito. Nada de painel de depuração na tela do jogador.

## História (missões, andares, personagens)
- Material do dono é canon: preservar; o que eu inventar vai marcado como proposta.
- Encadear: preparação → complicação → descoberta/decisão → consequência → recompensa. Cada passo com motivo para o próximo.
- Por cena: quando e onde; quem está, o que sabe e quer; o que o jogador **faz** (não só assiste); o que muda (saber, item, relação, mundo); como é mostrado (jogo, fala, ambiente, cena curta); o que libera a próxima e o que acontece na falha.
- Exposição vira ação, objeto ou observação sempre que der. Nada de personagem, lugar ou cena sem uso no jogo e sem custo de asset contado.
- Falas de verdade nas conversas importantes: frases curtas, vozes diferentes (jogo em inglês, skill `creative-tools`). Escolha muda um resultado dito; escolha só cosmética fica marcada como cosmética.
- Guardar um registro curto: personagens e objetivos, relações, regras do mundo, fatos que já aconteceram, pontas soltas.

## Plano por andar ou capítulo
| Campo | Decisão |
|---|---|
| Objetivo | o que o jogador tenta fazer |
| Passos | em ordem: preparação, ações, descoberta, recompensa |
| Mecânicas | novas ou reusadas, curva de dificuldade |
| Entrada/saída | o que precisa ter feito e o que libera (chefe vencido sobe o grupo) |
| Falha | ponto de volta e o que se mantém; repetir não duplica recompensa |
| Tempo | minutos de jogo estimados (separado da hora dentro da história) |
| Precisa | personagens, lugares, props, animações, sons, efeitos, telas |
- Detalhar só o próximo andar; os seguintes ficam em esboço, mas com a lista do que vão precisar.
- Alternar ação, exploração e respiro.
- Cada asset tem um id, primeiro uso, caminho (script, kit CC0, gerar, reusar), variações (porta aberta/fechada, dia/noite) e aceite. Asset compartilhado se define uma vez.
- Ordem: desenho → assets e regras → interface ligada → montagem → jogar e conferir. Jogar um laço completo antes de detalhar o resto.

## Cores de protótipo (blocos antes da arte)
- Cor chapada por função que muda decisão (recurso × construção, inimigo leve × pesado, dano físico × elemental); cenário sem função em cor neutra apagada.
- Poucos tons bem separados, sempre com um segundo sinal (forma, ícone, texto). Canais separados: função no corpo, dono em anel/bandeira, estado passageiro em contorno, seleção no seu destaque.
- Escrever a legenda antes; mesma cor no mundo e nas telas. Nunca revelar por cor o que o jogador não deveria saber.
- Troca pela arte final mantendo os sinais importantes.

## Telas
- RPG de ação com câmera atrás: mundo dominante, centro livre, vida/itens embaixo à esquerda, magias embaixo à direita, barra do chefe só no encontro.
- Título: cena do mundo ao fundo com continuar, novo jogo e opções; nada de formulário de login em jogo de um jogador.
- Personagens e inventário: lista, modelo e atributos ligados pelo mesmo id; enquadrar bicho grande, montaria e voador do jeito deles (não em retrato humano); estados de busca vazia, bloqueado, incompatível e sem modelo; atributo base × efetivo com unidade; comparar só a mesma vaga do mesmo dono (ganho nem sempre é melhor); ver, comparar, equipar, comprar e liberar são ações separadas.
- Conferir foco do teclado/controle, texto legível na resolução real, nada sobrepondo.

## Conferência item a item
Listar requisitos, andares, assets, telas e tarefas e marcar cada linha: confirmado, faltando ou não se aplica (com motivo). Nunca "está tudo coberto" no lugar da lista. Desenho confirmado ≠ implementado ≠ testado jogando. Mudou a história: reabrir o que dependia dela.
