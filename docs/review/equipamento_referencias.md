# Equipamento do andar 1: referências antes do código

Pesquisa de 2026-12-07 para o pedido do dono: armaduras e roupas com status (capa e sobretudo valendo como armadura), mais armas, lojas por ofício e o dinheiro à vista no inventário. As referências são só inspiração: nenhuma arte, nome, número exato ou texto delas entra no jogo. Cada fonte foi aberta, a não ser as marcadas com [só busca], que vieram do resumo de uma busca. "Não confirmado" quer dizer que a página bloqueou a leitura e o dado ficou de fora das decisões.

## 1. Lugares do corpo (slots)

| Jogo | Lugares | Fonte |
|---|---|---|
| Elden Ring | 4 de armadura: elmo, peito, manoplas, pernas. Armas, escudos e talismãs ficam à parte. | https://eldenring.wiki.fextralife.com/Armor , https://eldenring.wiki.gg/wiki/Inventory |
| Dark Souls 3 | 4: elmo, peito, manoplas, perneiras. | https://darksouls3.wiki.fextralife.com/Armor |
| Bloodborne | 4: cabeça, peito, mãos, pernas. Só existem roupas. | https://bloodborne.wiki.fextralife.com/Armor |
| Monster Hunter World | 5: cabeça, peito, braços, cintura, pernas. | https://monsterhunterworld.wiki.fextralife.com/Armor |
| Diablo IV | 5 de armadura (elmo, peito, luvas, calças, botas), mais amuleto, 2 anéis e as armas. | https://diablo4.wiki.fextralife.com/Wardrobe , [só busca] https://segmentnext.com/diablo-4/mechanics/item-slot-types |
| Genshin | 5 artefatos por personagem (flor, pluma, ampulheta, cálice, coroa). | https://keqingmains.com/misc/artifacts/ |

**Decisão:** sete lugares. Arma e escudo (já existiam) e cinco de roupa: cabeça, corpo, capa, mãos e pernas. São os quatro do Souls e do Bloodborne mais a capa, que o dono pediu nominalmente ("capas, sobretudo, etc."). Cintura (MH) e joias (Diablo) ficaram de fora: o andar 1 não tem peças para eles.

**Revisto pelo dono (22/12, P59):** sem lugar de capa e com colar e anel. São oito lugares: as duas mãos, cabeça, corpo, mãos, pernas, colar e anel. A capa faz parte da peça do peito (`"cape"` no cartão), como no Elden Ring; colar e anel só dão bônus (`features/inventory/jewels.gd`), como os talismãs do Elden Ring e os anéis do Dark Souls. Os sobretudos passaram para o corpo, como no Bloodborne.

## 2. Roupa que defende como armadura

| Jogo | Como faz | Fonte |
|---|---|---|
| Bloodborne | O jogo só tem roupas, e elas dão toda a defesa. O sobretudo (peça do peito) é a peça mais forte de cada set. Defesa física do peito: Yharnam Hunter Garb 110, Gehrman's Hunter Garb 100, Black Church Garb 90, Cainhurst Armor 120. Um casaco de caçador fica a 10% da armadura de cavaleiro. | https://bloodborne.wiki.fextralife.com/Yharnam+Hunter+Set , https://bloodborne.wiki.fextralife.com/Gehrman's+Hunter+Set , https://bloodborne.wiki.fextralife.com/Black+Church+Set , https://bloodborne.wiki.fextralife.com/Cainhurst+Set |
| Elden Ring | Negação física do peito / peso. Manto de tecido (Alberich's Robe) 5.3 / 4.1. Armaduras médias leves e boas: Black Knife 11.4 / 9.2, Raging Wolf 13.2 / 10.1. Pesadas: Banished Knight 18.7 / 17.5, Bull-Goat 20.4 / 26.5. As peças de chefe e de elite chegam perto da placa pesando metade. | https://eldenring.wiki.fextralife.com/Chest+Armor , https://eldenring.wiki.fextralife.com/Raging+Wolf+Set |
| Monster Hunter World | A armadura em camadas (layered) troca só a aparência; os status ficam os da peça vestida. | https://monsterhunterworld.wiki.fextralife.com/Layered+Armor |

**Decisão (revista com o dono):** tudo se veste, e a proteção não depende do tipo da peça: vem da **origem** e da **raridade** (§3). Capa, chapéu, luva ou sobretudo podem proteger tanto quanto a placa se saírem com muitas estrelas. Do Bloodborne fica a ideia de que o casaco é a armadura; do Elden Ring, a de que a peça de elite é leve e boa. O peso continua sendo do tipo (o estilo): o sobretudo do chefe pesa 3 e o peitoral de ferro 10.

**Fórmula do dano:** o dano que passa é `100 / (100 + defesa)` (`Vitals.passing_share`). Defesa 0 deixa tudo passar, então o herói, que começa sem roupa por cima, apanha exatamente o mesmo de antes. 30 deixa 77%; o ferro inteiro da loja (66) deixa 60%; cinco peças lendárias (cerca de 180) deixam 36%. A fórmula não é nossa: é o multiplicador de dano físico do League of Legends, `100 / (100 + armadura)` ([Armor, League of Legends Wiki](https://wiki.leagueoflegends.com/en-us/Armor)). Lá, 100 de armadura corta o dano pela metade, e cada ponto soma a mesma vida efetiva (1% da vida a mais por ponto), então o dano nunca chega a zero. Como `Vitals.DEFENSE_SCALE` é 100, a escala é a mesma do LoL: 100 de defesa deixa passar metade do dano. Visto como fração cortada, cada ponto corta menos que o anterior, como a negação do Souls e a armadura do Diablo. O escudo corta antes, e a defesa age sobre o que passou dele.

## 3. Raridade

| Jogo | Como faz | Fonte |
|---|---|---|
| Diablo IV | Normal (branco), Mágico (azul), Raro (amarelo), Lendário (laranja), Único (dourado) e, acima, o Único Mítico. | https://charlieintel.com/diablo/diablo-4-rarity-system-all-rarity-colors-explained-256002 , https://maxroll.gg/d4/resources/equipment |
| Genshin | 1 a 5 estrelas; a raridade decide o teto de nível e quantos atributos extras a peça tem. | https://keqingmains.com/misc/artifacts/ |
| Monster Hunter World | Raridade 1 a 12 por conjunto; [só busca] 1-4 baixo, 5-8 alto, 9-12 mestre. | https://monsterhunterworld.wiki.fextralife.com/Armor |

**Raridade sorteada (pesquisa de 2026-12-07, feita depois do pedido do dono).** Muitas páginas bloquearam a leitura; [só busca] marca o que veio só do resumo da busca.

| Jogo | Como sorteia | Fonte |
|---|---|---|
| Diablo II | Qualidades normal, magic, rare, set e unique, sorteadas nesta ordem: unique, set, rare, magic. O nível do monstro vira o nível do item: normal é o nível da área, campeão +2, chefe +3. Chance aproximada (comunidade): monstro normal dá rare 2,5% e magic 10%; campeão, rare 20% e magic garantido; chefe, rare 100% no primeiro item. A defesa da armadura sai numa faixa por base (Plate Mail 108–116, Chain Mail 72–75), e a raridade soma afixos por cima. | https://almarsguides.com/computer/games/diablo2/farming/magicfind/ , https://wikiwiki.jp/diablo2-lrdo/Tips , https://classic.battle.net/diablo2exp/items/normal/armor.shtml , https://classic.battle.net/Diablo2exp/items/magic.shtml |
| Diablo IV | Common (0 afixos), Magic (1), Rare (3 a 5), Legendary (4 + aspecto) e Unique (afixos fixos em faixas, por exemplo +424–457 de vida). Elites e chefes dão drops melhores; Andariel e Duriel, o dobro de chance de mítico [só busca]. | https://www.ginx.tv/en/item-rarity-quality , https://news.blizzard.com/en-us/article/24244465/vanquish-the-lesser-evils-in-season-of-divine-intervention |
| Path of Exile | Normal, magic (até 2 mods), rare (até 6) e unique. Cada mod tem tiers com faixas fixas. No PoE2 0.2.0g o chefe não deixa mais item normal e o chefe único garante um rare na primeira morte. | https://poedb.tw/us/Rarities , https://www.pcgamesn.com/path-of-exile-2/update-020g-patch-notes |
| Borderlands 2 | Pesos relativos numa lista (dos arquivos do jogo): muito comum 200, comum 100, incomum 10, raro 1, muito raro 0,1, lendário 0,01; a chance é peso / soma. Chefes têm drop dedicado. | https://github-wiki-see.page/m/BLCM/BLCMods/wiki/Understanding-Borderlands-Weight-and-Probability-Values |
| The Division 2 | O loot dirigido é garantido do chefe nomeado, e qualquer inimigo ou baú tem chance menor. | https://www.ubisoft.com/en-us/game/the-division/the-division-2/news-updates/6uOlQXZAsGfBJQNG7T811Q/target-specific-loot-in-title-update-6 |

Padrões que pegamos:
- a chance de qualidade sobe com o tipo de inimigo (D2: comum < campeão < chefe);
- o chefe garante o alto e tem peça própria (D2, PoE2, Borderlands, Division);
- o status sai sorteado numa faixa fixa por tier (D2, PoE, D4);
- o tier sai de pesos relativos numa lista (Borderlands).

O que não copiamos: no Diablo a base ainda depende do tipo (placa > malha), e o dono pediu justamente o contrário. Aqui a faixa é a mesma em qualquer lugar do corpo.

**Decisão:** as 1 a 5 estrelas e as cores do Genshin que o inventário já usa (`GearRoll`, `features/inventory/gear_roll.gd`).

Defesa por estrelas, sorteada dentro da faixa (qualquer peça):

| Estrelas | Defesa | Vida/estamina do tipo × | Valor |
|---|---|---|---|
| 1 (comum) | 2–6 | 1 | 40 |
| 2 (incomum) | 6–12 | 1,5 | 100 |
| 3 (rara) | 12–20 | 2 | 220 |
| 4 (épica) | 20–30 | 3 | 400 |
| 5 (lendária) | 30–42 | 4 | 650 |

Tabelas por origem (chance de cair roupa a cada morte e pesos de 1 a 5 estrelas):

| Origem | Bichos | Chance | Pesos 1/2/3/4/5 | Que roupa |
|---|---|---|---|---|
| Bicho comum | javali, slime, slime bruto, lobo | 8% | 60/30/9/1/0 | qualquer uma |
| Ladrão | goblin maltrapilho, goblin, bandido | 20% | 25/35/27/10/3 | qualquer uma |
| Chefe | (nenhum no andar 1 ainda: a entrada está pronta) | 100% | 0/0/0/60/40 | o Nightwatch Overcoat |

- **Como sorteia.** O bicho, ao morrer, tira um único número do gerador dele (como antes, então as lutas sementadas do teste de balanço não mudam). Esse número vira a semente de um gerador local, que sorteia em ordem:
  1. se cai roupa;
  2. qual tipo;
  3. as estrelas, por pesos (`rand_weighted`);
  4. o ponto dentro da faixa de defesa.
  
  A mesma semente dá a mesma peça.
- **O id da peça.** A peça sorteada vira o id `<tipo>~<estrelas>~<0-100>`. Ela empilha, se veste e se vende como qualquer item.
- **Ladrão pode deixar o sobretudo preto.** Como "qualquer roupa" inclui o sobretudo preto, o bandido ainda deixa às vezes o Nightwatch Overcoat (cerca de 1,8% das mortes, 20% × 1/11, de qualquer estrela). Ele só sai garantido em 4 ou 5 estrelas do chefe.
- **Lojas.** A loja vende o tipo com a defesa dele:
  - o alfaiate tem só peças de 1 estrela (defesa 3 a 6);
  - o armeiro tem ferro de 3 estrelas (defesa 14 a 20), uma opção média sólida, mas nunca o único jeito de se proteger bem.
  
  Uma luva lendária (30+) defende mais que o peitoral da loja (20).

## 4. Peso

- **Elden Ring:** carga até 29,9% é leve, até 69,9% média e até 99,9% pesada. A pesada rola pior, e a estamina volta cerca de 20% mais devagar ([Equip Load](https://eldenring.wiki.fextralife.com/Equip+Load)).
- **Decisão:** cada peça tem peso. A soma de tudo o que está vestido e empunhado passa de leve a pesada acima de 30 (`PlayerOutfit.LOAD_LIMIT`). Pesada, a estamina volta 20% mais devagar. O herói inicial carrega 5 (espada 3 + broquel 2). O ferro completo com espada longa e broquel passa de 30. A rolagem não muda, porque o arquivo da esquiva é de outro ajudante.

## 5. Dinheiro no inventário

- **Valheim:** o saldo fica sempre à vista na tela do mercador ([Haldor](https://valheim.fandom.com/wiki/Haldor), já usado em `economia_referencias.md`). A nossa loja já fazia assim.
- **Genshin, Zelda, Skyrim, Diablo:** não consegui confirmar a posição do dinheiro (as páginas bloquearam o acesso).
- **Decisão:** a mesma moeda dourada com o saldo que a loja usa (`InventoryStyle.coin_badge`). Ela fica no topo do inventário, à esquerda da contagem da aba e longe do X, e atualiza a cada `coins_changed`.

## 6. Lojas por ofício

| Jogo | Como faz | Fonte |
|---|---|---|
| Dragon Quest | Loja de armas, loja de armaduras (corpo, escudo, elmo) e loja de itens (ervas, asas) separadas. Só na vila de uma loja só a loja vende de tudo. | https://dragon-quest.org/wiki/Armor_shop , https://dragon-quest.org/wiki/Item_shop |
| Monster Hunter World | A Smithy forja armas e armaduras com material de monstro. | https://monsterhunterworld.wiki.fextralife.com/Smithy |
| Skyrim | Radiant Raiment, em Solitude, é a loja de roupas (de duas irmãs alfaiates). | [só busca] https://en.uesp.net/wiki/Skyrim:Radiant_Raiment |
| Ragnarok | Weapon Dealer, Armor Dealer e Tool Dealer (citado em `economia_referencias.md`). | https://irowiki.org/wiki/Commerce |

**Decisão:** cada loja vende só o do ofício, e nenhum item aparece em duas vitrines (o teste `test_no_item_is_sold_in_two_shops` garante). A praça já tinha os prédios do armeiro (Shop01Armor) e do alfaiate (Shop03Tailor), cada um com o seu lojista, então os dois abriram:

| Loja | Vende |
|---|---|
| Ferreiro | espada curta, adaga, clava, machado, maça, espada longa, lança, broquel |
| Armeiro (novo, Shopkeeper01) | elmo de ferro, manoplas, grevas, peitoral |
| Alfaiate (novo, Shopkeeper03) | só peças comuns (1 estrela): luvas e botas de couro, capuz, capa de viagem, gibão, casaco de couro |
| Estalagem | carne assada, ensopado (novo) |
| Alquimista | poção de vida, tônico de estamina (novo) |
| Magia | poção e cristal de mana |
| Loja geral | pão, atadura (nova) |

- A poção de vida saiu da estalagem e da loja geral, e o pão saiu da estalagem. Isso desfaz o "a estalagem também vende poção, como o lead pediu" de `economia_referencias.md`: o pedido novo do dono ("muitos NPCs vendem a mesma coisa, mesmo sem ser da especialidade deles") manda mais.
- Ficou no lugar o que é do ofício: refeição na estalagem, remédio na loja geral e tônico no alquimista.
- O armeiro fala com a voz `town_guard` e o alfaiate com `village_man`, do mesmo catálogo de vozes.

### O que cada loja compra, e quantos de uma vez

Pedido do dono: cada loja só compra o que faz sentido para ela. Em Dragon Quest e Ragnarok qualquer loja compra tudo; aqui o ofício vale também na venda, como nos jogos de ofício (Monster Hunter: o material vai para quem trabalha com ele). Cada item tem uma categoria (`ShopCatalog.TRADE_BY_ITEM`) e cada loja diz quais compra (`"buys"`); a aba Sell só lista o que aquela loja compra. O teste `test_every_item_has_a_trade_and_a_shop_that_buys_it` garante que nada fica sem comprador.

| Loja | Compra |
|---|---|
| Ferreiro | armas, peças de ferro, osso (presa do javali) |
| Armeiro | peças de ferro |
| Alfaiate | roupa (inclusive o sobretudo preto), couro e pele |
| Estalagem | comida (pão, carnes, ensopado) |
| Loja geral | comida e remédio (atadura) |
| Alquimista | poções, reagentes (geleia de slime), remédio |
| Magia | amuleto, poção e cristal de mana |

Comprar e vender pedem a quantidade (−, +, Max): de 1 até o que as moedas pagam, na compra, ou até o que sobra fora da mão, na venda. O botão mostra preço x quantidade = total, como o seletor de quantidade das lojas de Genshin e Stardew Valley (Shift-clique compra 5, Ctrl-Shift 25).

### O javali

Morto, o javali deixa a carne crua (sempre) e às vezes a presa (15%). Morto pelo fogo (bola de fogo ou explosão), a carne já sai assada: cura 80 em vez de 20 e vale 30 em vez de 10. A estalagem compra as duas carnes; o ferreiro, a presa. O sorteio usa o mesmo número da morte (`Creature._random`), então a simulação de balanceamento não muda.

## 7. Armas

Todas usam os mesmos golpes da espada. O que muda são três números do corte (`UnarmedFighter.weapon_*`): a força, que multiplica a energia; o alcance a mais (o negativo também encolhe o raio, para a adaga não acertar atrás do corpo); e a velocidade, que multiplica a do clipe. Quem bate mais forte bate mais devagar, como as classes de arma do Souls (adaga rápida e fraca, maça lenta e pesada).

| Arma | Força | Velocidade | Alcance | Peso | Estrelas | Preço |
|---|---|---|---|---|---|---|
| Espada curta (inicial) | 100% | 100% | +0 | 3 | 2 | 80 |
| Adaga | 70% | 130% | −0,2 m | 1 | 2 | 60 |
| Clava | 110% | 90% | −0,1 m | 4 | 1 | 45 |
| Machado | 130% | 85% | +0 | 5 | 3 | 130 |
| Maça | 135% | 80% | −0,05 m | 6 | 3 | 140 |
| Espada longa | 120% | 90% | +0,3 m | 5 | 3 | 180 |
| Lança | 95% | 95% | +0,6 m | 4 | 3 | 120 |

## 8. O drop do chefe

O Nightwatch Overcoat é a peça própria do chefe (`GearRoll.DROPS[Source.BOSS]`). O chefe ainda não existe no andar 1, mas a tabela já está pronta: ele deixa o sobretudo sempre, com 4 estrelas (60%) ou 5 (40%), e defesa de 20 a 42, tanto quanto o peitoral de ferro (20) ou mais. Até o chefe chegar, o sobretudo cai às vezes do bandido e dos goblins, em qualquer estrela (§3).

## 9. No corpo, sem pesar no quadro

Toda peça é uma malha skinada no mesmo esqueleto de 65 ossos do herói, como as roupas do Quaternius. Não há osso novo, shader novo nem física de pano, e o material é opaco simples. Cada peça custa uma malha a mais no skinning, e só enquanto está vestida. Trocar de roupa refaz as malhas uma vez; nada roda por quadro. Peças:

- **Do próprio corpo** (cascas copiadas das malhas do herói, herdando os pesos): peitoral, gibão, mangas do casaco, luvas, manoplas, grevas e botas.
- **Feitas à mão** (de primitivas): saia do sobretudo (as abas seguem as coxas), gola, capa (presa no peito, solta para baixo) e elmo de aba larga.
- **Do pacote CC0:** o capuz.

Cada peça sai em versão de homem e de mulher.

Ficou de fora: pano que balança (física de capa) e camadas de aparência separadas do status, como o layered armor do MH.
