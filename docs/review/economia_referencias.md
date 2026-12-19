# Economia do andar 1: referências antes do código

Pesquisa feita em 2026-12-07 para os bichos deixarem coisas, as lojas da praça, a subida de nível e as vozes dos lojistas. As referências servem só de inspiração: nada de arte, nome, som ou texto delas entra no jogo. O que cada loja tem dentro da casa já está em `docs/research/shops.md`; aqui fica só o que muda a regra.

## 1. O que os bichos deixam: dinheiro ou material?

| Referência | Como faz | O que eu levo |
|---|---|---|
| Monster Hunter (World) | O monstro não solta zenny. O dinheiro vem da recompensa da missão e da venda das sobras; os guias mandam vender só o excedente, porque o material vira equipamento ([Shacknews](https://www.shacknews.com/article/103799/how-to-make-money--zenny-fast-in-monster-hunter-world), [Game8](https://game8.co/games/Monster-Hunter-World/archives/306027)). | O material tem dois usos, vender agora ou forjar depois, e isso dá peso à escolha. |
| Ragnarok Online | O zeny vem de vender ao NPC o que os bichos soltam ([iRO Wiki: Zeny](https://irowiki.org/wiki/Zeny)). No oficial, o NPC paga metade do preço de compra ([The Ragnarok Classic: Sell Pricing](https://the-ragnarok-classic-1.gitbook.io/wiki/custom-implementation/sell-pricing), [GodRO: Selling Price](https://ro0-4.gitbook.io/godro/custom-modifications/selling-price)). | A venda paga **50% do valor**. Todo lojista compra qualquer item. |
| Stardew Valley | O bicho solta "Monster Loot" (o slime solta Slime, 5g, até 2 por morte), vendida na guilda ou na caixa de envio, e nunca ouro ([Slime](https://stardewvalleywiki.com/Slime), [Monster Loot](https://stardewvalleywiki.com/Monster_Loot)). | Material barato e repetido para o bicho fraco, raro e caro para o forte. |
| Valheim | Bicho não solta moeda; as moedas vêm de baú e de vender valiosos ao Haldor por preço fixo (âmbar 5, rubi 20, colar de prata 30). A venda fica num botão **Sell** dentro da mesma tela de compra ([Haldor](https://valheim.fandom.com/wiki/Haldor), [Game8](https://game8.co/games/Valheim/archives/320890), [PC Gamer](https://www.pcgamer.com/how-to-easily-find-the-trader-in-valheim)). | Preço fixo por item. Comprar e vender na mesma tela, em duas abas. |
| Elden Ring | As runas são dinheiro e XP ao mesmo tempo, soltas por todo inimigo e perdidas na morte ([Fextralife: Held Runes](https://eldenring.wiki.fextralife.com/Held+Runes)). | O contraexemplo: aqui XP e dinheiro já são coisas separadas (`PlayerCombat.earn_xp`), e juntar as duas mudaria a luta inteira. |
| Black Desert / Albion | O bicho solta prata direto **e** lixo para vender ao NPC ([wiki oficial BDO](https://www.naeu.playblackdesert.com/en-US/Wiki?wikiNo=80)). No Albion, a prata do bicho paga o Mercado Negro ([Albion Database](https://www.albiondatabase.com/guides/black-market)). | Modelo de MMO com dois canais. Para um jogo de um jogador, é complexidade sem ganho. |

**Decisão: o bicho deixa material, sem moeda crua. O material se vende por moedas em qualquer loja.** Quatro das seis referências (Monster Hunter, Ragnarok, Stardew, Valheim) fazem assim. As outras duas misturam dinheiro com XP (Elden Ring) ou servem a um mercado de MMO (BDO, Albion). Vender dá motivo para voltar à vila e falar com os lojistas, deixa o material pronto para uma forja futura (como no Monster Hunter) e segura a inflação: o dinheiro só entra quando o jogador escolhe vender.

- A coleta é automática, como já era (`Creature._die`), com um aviso na tela, ícone, "+1 Boar Tusk" e som de coleta. É o aviso de coleta do Genshin e do Valheim, no lado direito do meio da tela, que não cobre as barras. Não há objeto no chão para catar: a luta não para para catar.
- Cada espécie deixa um tipo de material, como já estava em `CreatureLoot.LOOT_BY_SPECIES`. O valor sobe com a força do bicho (javali 12, slime 16, lobo 30, goblin 50), no jeito do Stardew. O bandido continua deixando a espada curta.

## 2. Lojas da praça

| Referência | Como faz | O que eu levo |
|---|---|---|
| Genshin Impact | Cada vendedor da cidade tem uma linha de produtos. O ferreiro (Wagner) vende as armas básicas por Mora. A tela é uma grade de cartões com o preço e o painel do item à direita ([Fextralife: Wagner](https://genshinimpact.wiki.fextralife.com/Wagner), [SegmentNext: vendedores](https://segmentnext.com/genshin-impact-vendors/)). | A tela da loja usa o mesmo visual do nosso inventário (cartões, painel, fundo borrado), com o preço no rodapé do cartão. |
| Valheim (Haldor) | Uma tela só, Buy com botão Sell. Saldo de moedas sempre à vista. Saudação falada ao chegar perto ([Haldor](https://valheim.fandom.com/wiki/Haldor), [allthings.how](https://allthings.how/valheim-how-to-find-haldor-the-trader-in-the-black-forest/)). | Abas **Buy / Sell** e saldo no topo. O lojista fala ao abrir e ao fechar. |
| Ragnarok Online | Lojas por tipo (Tool Dealer com poções, Weapon Dealer, Armor Dealer); todo NPC compra tudo pela metade ([iRO Wiki: Commerce](https://irowiki.org/wiki/Commerce)). | Uma vitrine por prédio e a mesma aba de venda em todos. |
| Monster Hunter | Item Shop com poções e consumíveis; o ferreiro faz armas e armaduras ([Game8](https://game8.co/games/Monster-Hunter-World/archives/306027)). | O ferreiro vende as armas e o escudo; o alquimista vende as poções. |
| `docs/research/shops.md` | A pesquisa da casa: o que cada loja da praça tem dentro (ferreiro, armeiro, magia, alquimia, taverna, loja geral). | A vitrine de cada loja segue o que a casa já mostra dentro. |

> **Atualizado (2026-12-07):** as vitrines abaixo valeram até a chegada do equipamento. Hoje cada loja vende só o do ofício, nenhum item em duas lojas, e o armeiro e o alfaiate abriram: veja `equipamento_referencias.md` §6.

Vitrines (preço = valor do item; a venda paga metade, arredondada para baixo):

| Prédio | Quem atende | Vende | Por quê |
|---|---|---|---|
| Ferreiro (Shop00Smith) | Shopkeeper00 | espada curta 80, clava 45, lança 120, broquel 60 | Ferreiro do Genshin e do Monster Hunter. As três armas já têm modelo e pegada na mão (`build_starter_weapons.py`); o broquel é a "armadura" que existe hoje. |
| Taverna/estalagem (Shop04Tavern) | Shopkeeper04Innkeeper | pão 8, carne assada 24, poção de vida 30 | Comida que cura, como a do Genshin e a do Valheim; a estalagem também vende poção, como o lead pediu. |
| Magia (Shop02Magic) | Shopkeeper02 | poção de mana 35, cristal de mana 70 | Pedras de mana e frascos, como em `shops.md` §2.3. |
| Alquimia (Shop05Alchemy) | Shopkeeper05 | poção de vida 30, poção de mana 35 | Tool Dealer do Ragnarok e Item Shop do Monster Hunter. |
| Loja geral (Shop06General) | Shopkeeper06 | pão 8, poção de vida 30 | A loja "padrão" de RPG (`shops.md` §2.5). |

- Moedas no começo: 50 (dá para um pão e uma poção). Matar 10 javalis rende 60 moedas, perto de 2 poções, e o primeiro nível sai com 100 XP, ou seja, 10 javalis.
- O item equipado não se vende (no Genshin, a arma em uso não vai para a venda). Só vendem as cópias extras.
- Interação: a tecla `interact` (F) perto do lojista, com o aviso "F: Talk" em cima dele, igual à mula e à passagem secreta (`InputHints.prompt`).
- A loja pausa o jogo como o inventário pausa (é o jogador quem decide abrir, dentro da vila). Com a loja aberta, E e Esc não abrem nada por cima.
- Ficaram sem loja: o armeiro (Shop01Armor), porque armadura pede um lugar novo no corpo, um atributo de defesa e modelo no personagem, e o lead mandou adiar; o alfaiate (roupa não existe no jogo); a guilda (missões ainda não existem); e a biblioteca, a escola, a sala de leitura, o seminário e o vestíbulo, que são do orfanato e não vendem.

## 3. Subida de nível

| Referência | Como faz | O que eu levo |
|---|---|---|
| Genshin Impact | Subir o Adventure Rank não interrompe nada: aparece uma marca de "há recompensa" e a recompensa (Mora e materiais) se pega depois, na hora que o jogador quiser ([Game8](https://game8.co/games/Genshin-Impact/archives/305932), [Prima](https://primagames.com/gaming/genshin-impact-adventure-ranks-adventurers-guild-and-handbook-guide)). | Um selo pequeno no HUD, sem pausar e sem pegar o foco. A tela abre quando o jogador quiser, e abrir apaga o selo. |
| Stardew Valley | Subiu de nível no meio do dia: só um aviso curto. Os detalhes (receitas, profissão) aparecem na tela do fim do dia ([Skills](https://stardewvalleywiki.com/Skills), [Professions](https://stardewvalleywiki.com/Professions)). | O aviso na hora é mínimo; a lista do que ganhou fica para a tela. |
| Ragnarok Online | Cada nível dá pontos de atributo, `floor(nível/5) + 3` no clássico ([iRO Wiki classic: STR](https://irowiki.org/classic/DEX)). | Mostrar os números exatos ganhos ("Max Health 200 → 220"). Pontos para gastar ficaram de fora: ainda não há atributo onde gastar. |
| Diablo I/II | Subir de nível enche vida e mana ("Level Up Fill Up", [TV Tropes](https://tvtropes.org/pmwiki/pmwiki.php/Main/LevelUpFillUp)). | **Regra de referência: subir de nível enche vida, mana e estamina até o máximo novo**, como no Diablo e na maioria dos ARPGs. Feito em `PlayerCombat.earn_xp`: depois do `scale_maximums` (que já arredonda o máximo, sem o 221/220), cada barra recebe `Vitals.restore(pool, máximo - valor)`, antes do sinal `leveled_up`. Quem está morto não é curado (o `restore` ignora). |
| Elden Ring | Sobe de nível no Site of Grace, fora da luta. | Reforça que a luta nunca para por causa do nível. |

O que cada nível dá:
- Os máximos de vida, mana e estamina já sobem 10% (`PlayerCombat.LEVEL_GROWTH`, pelo `Vitals.scale_maximums`). A tela só **mostra** essa subida (antes → depois), sem somar outra.
- **Moedas: 20 × o nível novo** (nível 2 dá 40), como a Mora da recompensa de rank do Genshin. Entram pelo `Inventory.add_coins`.
- Vários níveis num golpe só (o `earn_xp` em laço) viram um selo com o número de níveis, e a tela soma tudo desde a última vez que foi aberta.
- Tecla **L** (nova ação `level_up`) ou clique no selo, se o mouse estiver solto. A tela **não pausa**: é um quadro por cima que fecha com L ou Esc, e a luta continua atrás.
- **Subir de nível enche as três barras** até o máximo novo (regra da linha do Diablo acima).
- **A música do mundo para** enquanto o quadro "Congratulations" está aberto (`Soundscape.hold_music`, o mesmo gancho da loja) e volta quando a fanfarra acaba ou o quadro fecha, o que vier primeiro.
- **Selo e aviso de coleta não se cobrem**: o selo fica no canto de cima à esquerda, sob as barras, e a pilha do aviso fica à direita do centro. `LevelUpNotice.badge_rect_for` e `LootToast.stack_rect_for` dão os retângulos para qualquer tela, e o teste garante que nunca se cruzam (de 4:3 a ultrawide).
- **Loja, aba Buy**: o cartão de um item que o jogador já tem leva "Owned xN" (faixa azul) em vez de "Equipped", que num balcão de compra confunde. "Equipped" (verde) fica na aba Sell e no inventário.

## 4. Vozes e sons

| Referência | Como faz | O que eu levo |
|---|---|---|
| Valheim (Haldor) | Falas curtas de comerciante ao chegar e ao comprar ("Oh! A customer!") ([allthings.how](https://allthings.how/valheim-how-to-find-haldor-the-trader-in-the-black-forest/)). | Frases de 1 a 2 segundos: saudação, despedida, compra, venda e "sem dinheiro". |
| Genshin / Skyrim | Lojista fala uma frase ao abrir a loja, e cada lojista tem a própria voz. | Uma voz fixa por lojista (`reference_id`). As vozes são modelos privados da Fish Audio feitos de locutores anônimos do corpus VCTK (CC BY 4.0, gravado para TTS), com sotaques britânicos e irlandeses que cabem numa vila: ferreiro escocês, estalajadeiro irlandês, boticário do norte da Inglaterra, vendedora de magia escocesa, lojista inglesa. Nunca clone de pessoa famosa. Catálogo em `tools_src/voices/voice_catalog.json`, fluxo na skill `npc-voices`. |
| `creative-tools` (skill da casa) | Som mecânico vem de gravação livre; sintetizar só o que é fantasia. | A moeda vem de gravação CC0. A subida de nível e a coleta (fantasia) são sintetizadas no estilo do `compose_sounds.py`. |

Fanfarra de nível com música de IA: fica para o lead (Google Flow). O jogo usa por enquanto o acorde sintetizado `level_up.wav`.
