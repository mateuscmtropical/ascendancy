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

## 2. Roupa que defende como armadura

| Jogo | Como faz | Fonte |
|---|---|---|
| Bloodborne | O jogo só tem roupas, e elas dão toda a defesa. O sobretudo (peça do peito) é a peça mais forte de cada set. Defesa física do peito: Yharnam Hunter Garb 110, Gehrman's Hunter Garb 100, Black Church Garb 90, Cainhurst Armor 120. Um casaco de caçador fica a 10% da armadura de cavaleiro. | https://bloodborne.wiki.fextralife.com/Yharnam+Hunter+Set , https://bloodborne.wiki.fextralife.com/Gehrman's+Hunter+Set , https://bloodborne.wiki.fextralife.com/Black+Church+Set , https://bloodborne.wiki.fextralife.com/Cainhurst+Set |
| Elden Ring | Negação física do peito / peso. Manto de tecido (Alberich's Robe) 5.3 / 4.1. Armaduras médias leves e boas: Black Knife 11.4 / 9.2, Raging Wolf 13.2 / 10.1. Pesadas: Banished Knight 18.7 / 17.5, Bull-Goat 20.4 / 26.5. As peças de chefe e de elite chegam perto da placa pesando metade. | https://eldenring.wiki.fextralife.com/Chest+Armor , https://eldenring.wiki.fextralife.com/Raging+Wolf+Set |
| Monster Hunter World | A armadura em camadas (layered) troca só a aparência; os status ficam os da peça vestida. | https://monsterhunterworld.wiki.fextralife.com/Layered+Armor |

**Decisão:** a defesa é da peça, não do material. O sobretudo raro tem a defesa do peitoral de ferro (30) com um terço do peso (3 contra 10), mais vida e estamina. É o caso do Bloodborne (o casaco é a armadura) com o preço do Elden Ring (a peça de elite é a média boa e leve). Os casacos de loja ficam abaixo: casaco de couro 14, capa de viagem 6.

**Fórmula do dano:** o dano que passa é `100 / (100 + defesa)` (`Vitals.passing_share`). Defesa 0 deixa tudo passar, então o herói, que começa sem roupa por cima, apanha exatamente o mesmo de antes. 30 deixa 77%; o conjunto de ferro inteiro (65) deixa 61%. A fórmula não é nossa: é o multiplicador de dano físico do League of Legends, `100 / (100 + armadura)` ([Armor, League of Legends Wiki](https://wiki.leagueoflegends.com/en-us/Armor)). Lá, 100 de armadura corta o dano pela metade, e cada ponto soma a mesma vida efetiva (1% da vida a mais por ponto), então o dano nunca chega a zero. Como `Vitals.DEFENSE_SCALE` é 100, a escala é a mesma do LoL: 100 de defesa deixa passar metade do dano. Visto como fração cortada, cada ponto corta menos que o anterior, como a negação do Souls e a armadura do Diablo. O escudo corta antes, e a defesa age sobre o que passou dele.

## 3. Raridade

| Jogo | Como faz | Fonte |
|---|---|---|
| Diablo IV | Normal (branco), Mágico (azul), Raro (amarelo), Lendário (laranja), Único (dourado) e, acima, o Único Mítico. | https://charlieintel.com/diablo/diablo-4-rarity-system-all-rarity-colors-explained-256002 , https://maxroll.gg/d4/resources/equipment |
| Genshin | 1 a 5 estrelas; a raridade decide o teto de nível e quantos atributos extras a peça tem. | https://keqingmains.com/misc/artifacts/ |
| Monster Hunter World | Raridade 1 a 12 por conjunto; [só busca] 1-4 baixo, 5-8 alto, 9-12 mestre. | https://monsterhunterworld.wiki.fextralife.com/Armor |

**Decisão:** as 1 a 5 estrelas e as cores do Genshin que o inventário já usa. Loja até 3 estrelas; a 5 estrelas (dourada) só cai do bicho.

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
| Alfaiate (novo, Shopkeeper03) | luvas e botas de couro, capuz, capa de viagem, gibão, casaco de couro |
| Estalagem | carne assada, ensopado (novo) |
| Alquimista | poção de vida, tônico de estamina (novo) |
| Magia | poção e cristal de mana |
| Loja geral | pão, atadura (nova) |

- A poção de vida saiu da estalagem e da loja geral, e o pão saiu da estalagem. Isso desfaz o "a estalagem também vende poção, como o lead pediu" de `economia_referencias.md`: o pedido novo do dono ("muitos NPCs vendem a mesma coisa, mesmo sem ser da especialidade deles") manda mais.
- Ficou no lugar o que é do ofício: refeição na estalagem, remédio na loja geral e tônico no alquimista.
- O armeiro fala com a voz `town_guard` e o alfaiate com `village_man`, do mesmo catálogo de vozes.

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

## 8. O drop raro

O bandido, às vezes, era o capitão do bando: em 6% das mortes deixa o **Nightwatch Overcoat**, 5 estrelas, que não se vende em loja (`ItemCatalog.RARE_LOOT_BY_SPECIES`). O sorteio usa o gerador do próprio bicho, então as lutas sementadas do teste de balanço continuam iguais.

## 9. No corpo, sem pesar no quadro

Toda peça é uma malha skinada no mesmo esqueleto de 65 ossos do herói, como as roupas do Quaternius. Não há osso novo, shader novo nem física de pano, e o material é opaco simples. Cada peça custa uma malha a mais no skinning, e só enquanto está vestida. Trocar de roupa refaz as malhas uma vez; nada roda por quadro. Peças:

- **Do próprio corpo** (cascas copiadas das malhas do herói, herdando os pesos): peitoral, gibão, mangas do casaco, luvas, manoplas, grevas e botas.
- **Feitas à mão** (de primitivas): saia do sobretudo (as abas seguem as coxas), gola, capa (presa no peito, solta para baixo) e elmo de aba larga.
- **Do pacote CC0:** o capuz.

Cada peça sai em versão de homem e de mulher.

Ficou de fora: pano que balança (física de capa) e camadas de aparência separadas do status, como o layered armor do MH.
