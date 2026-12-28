# Combate do andar 1: vida, mana, estamina e os bichos

Pedido do dono (canon): javalis em volta da vila, mais longe slimes (o slime redondo é o normal e o
slime humanoide vira o slime forte, líder dos grupos mais afastados), mais longe lobos, mais longe
goblins (o goblin comum de tanguinha vem antes dos acampamentos organizados de goblin 2 com escudo);
barras de vida (vermelho), mana (azul) e estamina (verde). Números abaixo são **proposta** para
ajustar jogando. Só o andar 1: nada de camada genérica para andares futuros.

## Ligação com o que já existe

- Todo golpe e magia já passa por `Destruction.strike(impact, context)`, que chama
  `take_world_impact(impact, context)` em quem está no grupo `world_impact`. Bicho e jogador entram
  no grupo e medem a energia que chega ao corpo com `impact.energy_at(ponto mais perto)`.
- **Dano vem da energia que chega ao corpo**: igual à energia até 100; acima disso só 10% do que
  passa de 100 (a energia das magias racha montanha, no corpo de um bicho seria morte certa).
  Golpes: 30 (jab) a 110 (chute voador) → 30 a 101; espada 50/55/75/100. Bola de fogo 200 a 1600 →
  110 a 250; corte e explosão 300 a 3000 → 120 a 390. `context` é quem bateu: ninguém apanha do
  próprio golpe, e bicho não fere bicho da mesma espécie.
- O bicho bate pelo mesmo caminho (`Destruction.strike` com o golpe dele): racha cenário igual ao
  jogador e acerta o jogador sem código à parte.

## Jogador

| Atributo | Máximo | Volta sozinho | Observação |
|---|---|---|---|
| Vida | 200 | 2/s depois de 6 s sem apanhar | zera: cai, tela escurece, volta na praça da vila com tudo cheio |
| Mana | 100 | 4/s | sem mana a magia não abre a carga (roda mostra apagada) |
| Estamina | 100 | 30/s depois de 0,8 s sem gastar | zerou: sem correr nem golpear até voltar a 25 |

Esquiva: tecla própria (Alt), rola 3 m na direção do passo (ou para trás parado) com os clipes de
esquiva do KayKit (CC0); nos primeiros 0,35 s nada acerta; custa 20 de estamina.

Custos de estamina: correr 12/s; esquiva 20; soco 6; chute 10; chute voador 14; cortes 8/9/12; mergulho 16;
escudo erguido 0, mas segurar um golpe custa metade do dano que o escudo segurou.

Escudo: só de frente (cone de 120°), corta 80% do dano; o resto passa. Sem estamina para pagar, o
escudo cede e o golpe passa inteiro.

Defesa na hora (`features/player/timely_defence.gd`, 24/12, sem botão novo; números do Claude): o escudo
erguido até 0,2 s antes do golpe segura tudo, devolve 20 de estamina e desequilibra quem bateu (o chefe
perde 30% da postura, o bicho cambaleia); erguido de novo em menos de 0,7 s, a janela cai para 0,08 s. A
rolada começada até 0,24 s antes devolve 20 de estamina e freia o mundo por um piscar. Depois de qualquer
uma, o golpe do herói dói 35% mais por 1,8 s. Antes de cada golpe de chefe a arma brilha (0,42 s):
**dourado** se apara, **vermelho** pega em volta inteira e só se rola. Chefe de postura quebrada apanha 40%
a mais. Referências: aparar e contragolpe de Elden Ring, defletir de Sekiro, a esquiva de Bayonetta.

Custos de mana (pagos ao abrir a carga): bola de fogo 25; corte 35; explosão 100 (precisa da barra
cheia: é o golpe final).

Nível: XP dos bichos; cada nível pede 100 × nível de XP e dá 1 ponto de atributo (ganhos fixos por ponto:
`docs/review/atributos_referencias.md`). Sozinho, cada nível também soma 10% do dano inicial, 20 de vida,
3 de mana e 1 de estamina (`HeroLevel`; pedido do dono em 21/12, números do Claude).
Barra fina de XP embaixo das três.

## Bichos (anéis contados da borda da vila)

| Bicho | Anel (m da borda da vila) | Nível | Vida | Golpe (dano) | Velocidade passeio/caça (m/s) | Comportamento | XP |
|---|---|---|---|---|---|---|---|
| Javali | 15–90 | 1 | 120 | investida 58 | 1,0 / 6,5 | manso: pasta; apanhou, investe em linha reta, freia mal (0,9 s parado depois da investida), vira e investe de novo; com 20% de vida foge mancando por 6 s a 3,9 m/s (o trote do jogador alcança) e volta a investir sem ter sarado | 10 |
| Slime | 90–190 | 2 | 60 | pulo 17 | 1,5 / 3,0 (aos pulos) | modelo redondo (`slime_blob`); grupos de 3–5; viu a 10 m, persegue pulando; cai em cima (0,5 s parado depois) | 6 |
| Slime forte (`SLIME_BRUTE`) | 90–190 (com os slimes) | 3 | 160 | golpe 28 (alcance 1,6 m; aviso 0,55 s; 0,6 s parado depois) | 1,2 / 3,6 (andando, sem pular) | modelo humanoide (`slime`); líder que nasce junto de cada grupo de slimes, menos no local mais perto da vila; viu a 12 m, caça andando direto e bate de perto | 20 |
| Lobo | 190–300 | 4 | 130 | mordida 46 (um bote a cada 2,4 s por lobo) | 1,4 / 7,5 (mais rápido que o trote) | bandos de 3–4; viu a 22 m, cercam em roda e um de cada vez sai da roda, dá o bote pelo flanco e assenta (só então o próximo sai); assenta 0,8 s depois da mordida (a abertura) | 25 |
| Goblin comum (`GOBLIN_RAGGED`) | 230–320 | 5 | 90 | golpe 18 (alcance 1,7 m; aviso 0,5 s; 0,7 s parado depois) | 1,4 / 5,2 | sem armadura (tanguinha de trapos); grupos de 2–3 entre os lobos e os acampamentos de goblin 2; viu a 16 m, briga só de perto, sem arqueiro | 18 |
| Goblin 2 (`GOBLIN`) | 300–400 | 6 | 200 | porrete 36 / flecha 20 (25 m) | 1,3 / 5,0 | organizado, em grupo, com escudo; acampamento de 4 (2 porrete, 2 arco) em volta de uma fogueira; arqueiro mantém distância e, encurralado a menos de 2,5 m, briga de perto | 45 |

Porquê dos níveis: o primeiro grupo de slimes perto da vila apresenta só o slime redondo (fácil de
derrubar em grupo); nos bandos seguintes o slime humanoide forte entra como líder, forçando o jogador
a respeitar um golpe pesado (22) no meio da roda sem pular. Mais adiante, entre os lobos e os
acampamentos de goblin 2, o goblin comum de tanguinha apresenta a silhueta e a briga de perto em
grupos pequenos (2–3) antes de o jogador encarar o goblin 2 organizado com escudo e arqueiros.

Renascer: cada bando tem um lugar fixo no anel (sorteado pela semente do mundo, fora da água); nasce
quando o jogador chega a 130 m, some acima de 150 m e, morto inteiro, só volta 60 s depois. A vila
tem uns 100 m de meia largura, por isso o anel conta da borda dela (lavouras e ruínas inclusas).
Teto: no máximo 48 bichos vivos ao mesmo tempo de dia e 60 de noite, rebanhos inclusos (fps: medir antes e depois).

Alvo de dificuldade (conferido pelo piloto roteirizado de `tests/shots/creature_fight.tscn`, placar
de todas as lutas em `tools_src/creature_balance.sh`, metas travadas em
`tests/unit/test_creature_balance.gd`; estado em `docs/combate_andar1_status.md`):
- javali: fácil, 3 cortes ou 4 socos, a investida se esquiva rolando ou saindo do caminho;
- slime: fácil sozinho, cansativo em grupo (estamina acaba);
- lobo: como está no jogo (o dono não pediu meta para ele; a de "2 lobos só com espada custam 75%" foi
  inventada por um agente e saiu em 07/12);
- goblin 2: corpo a corpo contra 4 perde; bola de fogo no acampamento ou puxar um de cada vez ganha.

## Ficha das interações

| Campo | Decisão |
|---|---|
| Intenção | bater no bicho, sobreviver, gastar recurso na hora certa; descobre vendo a barra do bicho e as próprias |
| Regras | golpe custa estamina, magia custa mana; dano = energia; escudo de frente corta 80% |
| Entrada | as de sempre (botões de golpe, Q das magias, botão direito do escudo) |
| Estados | barra cheia / gastando / vazia (cinza piscando) / voltando; bicho manso / alerta / caçando / atacando / fugindo / apanhando / morto |
| Retorno | número de dano subindo do bicho, flash branco e tranco no bicho, barra de vida sobre a cabeça só depois do primeiro golpe, parada no golpe (`HitStop`), tela com borda vermelha com pouca vida |
| Aceite | jogador entende em 1 luta que o javali foi provocado, que a estamina acabou e por que a magia não saiu |

## HUD

Embaixo à esquerda, três barras empilhadas (vida, mana, estamina) e a de XP fina embaixo; a parte que
acabou de sair fica um instante mais clara antes de encolher. Sobre o bicho: barra curta de vida e o
nível, só depois do primeiro golpe e por 6 s.

## Protótipo antes dos modelos

Cápsula colorida por bicho (javali marrom, slime verde-limão, slime forte verde-escuro, lobo cinza,
goblin comum verde-oliva claro, goblin 2 verde-oliva escuro com anel vermelho no arqueiro), trocada
pelo modelo final quando chegar.

## Conferência

| Item | Estado |
|---|---|
| Barras vida/mana/estamina + XP | desenho confirmado |
| Dano por energia e escudo | desenho confirmado |
| Javali, slime, lobo, goblin (IA) | desenho confirmado |
| Modelos finais | faltando (Tripo, validação do dono) |
| Morte e volta na vila | desenho confirmado |
| Esquiva (Alt, rolamento KayKit) | desenho confirmado |

## Ajuste de 2026-12-07 (simulação reproduzível)
Com as lutas do `test_creature_balance` reproduzíveis (bicho com sorteio próprio e semente fixa, cada luta num processo
com `--fixed-fps 60`), 5 das 17 erravam a meta. As metas ficaram; os números subiram, escolhidos por varredura das 17
lutas a cada combinação: investida do javali 35 → 58 (a dupla custava 18%, a meta pede mais de 27%), pulo do slime
12 → 17 (dois bandos de 5 com escudo tinham de derrubar o jogador), golpe do slime forte 22 → 28 (segue 1,5× o slime),
mordida do lobo 24 → 46 (dois lobos contra a espada sem escudo tinham de custar 75%), goblin 2 com 200 de vida
(era 170) e porrete 36 (era 30), e flecha 15 → 20 (o acampamento duplo vencia na magia graças à regeneração).
O corte do bandido subiu de 26 para 34: três bandidos contra escudo custavam 31%, raspando no mínimo da faixa
(30–80%); com 34 custam 40%.

## Golpes que variam e se ligam (2026-12-24, ordem do dono)

"Ataques de mobs e chefes dinâmicos e rápidos, no estilo de Genshin Impact, Devil May Cry e Elden Ring, com
bastante variação de ataque e um ligando no outro." O desenho abaixo é do Claude.

Antes, cada bicho tinha um golpe só (e uma versão lenta dele). Agora cada espécie tem um livro de golpes em
`features/mobs/arts/` (o formato está em `art_book.gd`), e quem luta por ela é o `CreatureArtist`:

- **escolhe** pela distância, pelo peso e pelo que o herói faz; nunca o mesmo golpe duas vezes seguidas. Quem
  está nas costas atrai o giro, quem segura o escudo atrai o golpe que quebra a guarda, quem foge ou cura atrai
  o que persegue;
- **liga** o golpe seguinte direto do acerto, sem voltar à guarda;
- **varia o ritmo** (±10%, e às vezes a arma fica um instante presa no alto), para não se decorar o tempo;
- para de virar 0,16 s antes do acerto: sair de lado na hora certa sempre funciona;
- **em bando**, um por vez (`PackHunt`): os outros rodeiam, ameaçam e entram 0,25 a 0,8 s depois do fim da
  cadeia do primeiro.

| Bicho | Golpes | Cadeia mais longa |
|---|---|---|
| Lobo, javali | 7 | 3 |
| Goblin / esfarrapado / arqueiro | 9 / 6 / 6 | 3 / 4 / 3 |
| Slime / slime grande | 5 / 11 | 3 / 4 |
| Bandido / chefe do bando | 10 / 8 | 3 / 4 |
| Armadura viva / assassina / besta / maga | 7 / 6 / 5 / 5 | 3 / 4 / 3 / 3 |
| Debulhador | 7 | 4 |
| Linkmite (e a rolagem) / Shelltick (e o salto que gruda) | 5 / 5 | 3 |
| Lockjaw (o baú que morde) | 9 | 4 |
| Gloamwing (a mariposa da mina) | 6 | 4 |
| Brinebell (a medusa do templo) | 7 | 4 |
| Delvemaw (o verme do pomar) | 7 | 4 |
| Hoarskull (o frio na caveira) | 7 | 4 |
| Murkcap (o cogumelo que anda) | 7 | 4 |

Como são mais golpes por minuto, cada um tira menos (`power`, a parte da força da espécie que o livro usa), até
as lutas voltarem às metas de `test_creature_balance`. As poses de lobo, javali, goblin e slime são assadas por
`tools_src/bake_creature_arts.gd` em `art/creatures/arts/`: mexeu em `SmallClips` ou nas poses dos chefes de
mesmo esqueleto, asse de novo (`test_creature_arts` acusa). Prancha de todos os golpes de um bicho:
`tests/shots/creature_arts.tscn -- --species=wolf --out=x.png`.

**O slime grande não é um slime que cresceu** (24/12, pedido do dono: "ele fica só pulando indo pra frente, igual
um slime normal"). Era verdade: a corrida que veio no modelo é um pulo de pés juntos. Agora o corpo é dele
(`SlimeClips`): anda pesado, com o peso caindo num pé de cada vez; com pressa, finca os braços de lodo no chão à
frente e se puxa por eles; rodeando, vai de braços abertos. E cinco golpes são só dele: a varrida de braço
esticado, os dois punhos, o moinho de quatro batidas, a poça (derrete, escorrega até 8 m e sobe com os dois
braços) e o naco da barriga que ele joga, com o anel no chão. O Mire, da mesma família, anda igual.

**Bicho caça bicho** (`CreatureFeud`, pedido do dono): o slime grande que passeia sente um lobo ou um javali a até
26 m e vai atrás; a presa e o bando dela brigam de volta. Vencida, ele recobra 35% da vida e fica farto por 45 a
110 s. Quem apanha do herói larga a briga e se vira para ele. O que um bicho mata não dá experiência nem saque.
Quem caça quem está em `QUARRY_BY_SPECIES`.

**O arqueiro goblin** tem arco, aljava e flecha de verdade (`GoblinBow`, `ArcheryKit`; antes segurava a cimitarra e
o escudo) e atira de quatro jeitos: o tiro mirado, o rápido, o leque de três e o tiro no salto para trás; encurralado,
fura com a flecha na mão ou bate com o arco.

**Riscos no ar** (`BlowRibbons`): a arma, as garras, a cauda, as presas, o pé ou o braço de lodo deixam um risco
claro de 0,14 s antes do acerto a 0,1 s depois, na cor de cada chefe, para o olho achar de onde o golpe veio.

**Armas de prêmio**: cada chefe deixa uma arma com modelo próprio, com a cara de quem a usava
(`tools_src/build_prize_weapons.py`); as pegadas e a ponta são as da arma da loja do mesmo tipo.

## O herói golpeia com o corpo todo (2026-12-25, ordem do dono)

Exemplo do dono: combos de espada do Genshin Impact, vistos quadro a quadro, com o Genshin e o Zelda
Breath of the Wild para a movimentação. Só o ritmo e a ideia, nada copiado.

- **O golpe leva o corpo** (`BlowTravel`): com uma direção apertada o corpo segue no golpe, na
  velocidade pedida até o acerto e perdendo-a até o seguinte poder sair; para a 1,25 m do inimigo.
  Solto o ataque, as pernas voltam ao passo. Parado e sem trava, o golpe fica no lugar.
- **Pés no chão** (`Footwork`): cada pé fica onde pisou no mundo e dá o próprio passo quando a pose o
  deixa para trás; vale para toda arma e pegada, na freada e no giro parado. O quadril afunda no
  passo comprido.
- **Ritmo** (`ComboRhythm.LINK_SHARE`): o golpe já pedido sai na metade da pose segurada. No
  exemplo um corte segue o outro em 0,27 a 0,4 s; o nosso levava uns 0,65 s.
- O combo fica no chão e de frente (o dono: "não precisa pular no combo"): do exemplo vale a
  qualidade técnica (ritmo, peso, ligação), não os movimentos.
- **Ramos sem botão novo**: apertar depois de uma pausa (0,35 s) pula para o último golpe, girando;
  a rolada não perde o combo; o golpe depois de uma defesa na hora sai girando; travado, direção
  para trás golpeia e recua, para o lado corta rodeando.
- **Travado, anda de frente para o alvo** (`StrideTurn`): o quadril vai no rumo do passo e o peito
  fica no alvo; para trás, o passo roda ao contrário. Na disparada corre de frente para onde vai.
- Arco da lâmina mais largo e que dura 0,22 s; poeira no passo da corrida, na terra e na grama.

O alcance e o instante do acerto de cada golpe são os de antes; o golpe emendado leva 88% da força
(`ComboRhythm.LINKED_FORCE`), para o combo mais rápido não encurtar as lutas. Números do Claude, o dono não
os escolheu.

## Atordoamento (2026-12-07, pedido do dono)
Bicho pequeno e fraco que apanha (golpe que não foi segurado no escudo) perde o ataque que armava e fica parado
um instante se recuperando antes de voltar a atacar ou fugir (`CreatureStats.STUN_BY_SPECIES`): javali 0,55 s,
slime 0,5, lobo 0,3 (larga a vez do bote do bando), goblin comum 0,5, goblin 2 0,35, bandido 0,3. O slime forte
não se atordoa: bicho grande aguenta o golpe. Depois de um atordoamento o bicho fica 1,2 s sem cambalear de novo
(`Creature.STUN_GUARD_SECONDS`; sem isso um bando de 5 slimes não custava nada); o golpe que deixa o javali com
pouca vida cambaleia sempre 1,1 s (`BREAK_STUN_SECONDS`) antes da fuga.

Com o atordoamento os golpes dos bichos foram refeitos (varredura no Colab, 17 lutas por combinação): javali 62,
slime 32 (27 desde 28/12), slime forte 50 (segue mais de 1,5× o slime), lobo 46, goblin comum 18, goblin 2 36, bandido 34. A meta "2 lobos
só com espada custam mais de 75%" foi inventada por um agente e saiu (o dono: "eu nunca disse isso"); hoje 2 lobos
custam 33% à espada sem escudo.

Fora de luta a corrida não gasta estamina (pedido do dono): só gasta com um bicho caçando o jogador ou com um
golpe recebido nos últimos 5 s (`PlayerCombat.FIGHT_HOLD_SECONDS`). Dentro dos muros da vila ninguém luta: a
espada volta à bainha, golpes e magias não saem, nenhum golpe fere e os bichos desistem (`PlayerCombat.town`).

Os bichos de duas pernas (bandido, líder, armadura viva, espantalho, goblins e o slime grande) usam
os mesmos pés do herói enquanto golpeiam (`features/mobs/arts/creature_feet.gd`): o avanço do golpe
vira passo, e nos 0,13 s antes do acerto os dois pés vão juntos para a posição do clipe, para o golpe
cair com o peso na perna da frente. Dano, alcance e tempo não mudaram.

## O bando de slimes cerca (2026-12-28)
Com a arrancada do herói mais solta (#293) ele chega ao bando com o escudo já pronto, e os 5 slimes, que vinham
todos de frente num monte só, batiam no escudo e caíam juntos em dois combos: 4 vitórias em 21 custavam 10% da
vida ou menos. Agora o slime pequeno abre para o lado com espaço ao chegar perto e entre um golpe e outro
(`PackSpread`), e o golpe dele caiu de 32 para 27, porque metade agora vem de lado ou por trás. Em 24 sementes
com escudo: 17 vitórias, a mais barata custou 23%; só com a espada, 14 em 14, em média 27% (era 35%); dois bandos
derrubam sempre. Números do Claude, o dono não os escolheu.
