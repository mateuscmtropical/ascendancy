# As capas e os dois conjuntos do armeiro

## Com o que comparar

| Versão | Conteúdo |
| --- | --- |
| `cc0cc040` | Capas anteriores, ferro com aba e lança comum |
| `88ebe2fe` | Capas refeitas em `2e76e151`, Floodwatch e Tidewake em `48fe7901` |
| `117d6f7b` e `4c13acf7` | Coalward e Kilnfall nos mesmos espaços de couro e machado |
| `c0ad2630` | Dobra do pano entre as costas e o chão na rolagem |

## Tecido

O pano azul de Aldric e dos dois corpos do jogador tinha sete ilhas de triângulos. A construção de `tools_src/cape_panels.py` liga a gola à barra em uma única malha, com as pregas distribuídas por colunas. Na capa de Grashnak a parte alta segue o peito e a coluna. As fileiras de baixo evitam a perna que ficou para trás.

Na rolagem armada do herói a bacia quase toca o solo no quadro 40 do clipe a 60 Hz. O ponto mais baixo passa da barra para a região lombar. Acompanhar só os cinco ossos da barra deixa passar o defeito. Ao vestir a capa, `CapeDrape.line_back` separa os vínculos da coluna que influenciam o pano. Cada vínculo recebe uma caixa contendo os vértices que ele move. Quando a caixa toca o chão, só o forro sobe. A animação do corpo segue intacta.

O teste de regressão em `tests/unit/test_cape_drape.gd` mede a malha deformada no sinal `skeleton_updated`, entre os quadros 30 e 52 nos dois corpos. As medidas usam o espaço local do esqueleto. Também verifica se tirar e vestir a capa reutiliza os ossos.

## Ferro e água

A cintura estreita e as placas sobrepostas vêm do estudo da [armadura de campo de Nuremberg](https://www.metmuseum.org/art/collection/search/35778). O [elmo de Maximiliano I](https://www.metmuseum.org/art/collection/search/23213) orientou o encaixe lateral da viseira. O ferro de Floodwatch marca a altura das enchentes que os guardiões contiveram.

Tidewake é a vara de sondagem que uma guardiã perdeu sob a Corrente. O ferreiro vende a lança normal e a arma nova. O ataque rápido mantém a sequência de estocadas. Segurar o ataque abre um leque no contato. O mergulho espera a aterrissagem. O segundo arco e os espigões são visuais e não aplicam dano adicional.

Estudei o [registro de Messmer’s Assault em Elden Ring](https://static0.fextralifeimages.com/file/eldenring/0/06/Messmers-assault-anim.gif) antes de trabalhar o movimento. No trecho de 0,90 a 2,70 s a arma acende antes do giro. De 3,00 a 5,10 s o avanço muda para uma descida. A onda chega a 5,40 s, antes das pontas de 6,00 a 6,60 s. No jogo, o movimento do jogador separa avanço e salto.

## Couro e brasa

O forno de Old Barrow se partiu quando a colina andou. Os três riscos lembram as crianças que levaram as brasas. O capuz, as placas recortadas de aventais e a cabeça do machado repetem a marca. Estudei as amarrações e as abas da [armadura lamelar de couro do Met](https://www.metmuseum.org/art/collection/search/26612). A camada extra fica no ombro esquerdo. Os dedos mantêm a malha articulada.

Kilnfall usa o identificador `machado`, as duas pegadas, a família de golpes e os valores anteriores. Em [Godfrey, Elden Ring](https://www.youtube.com/watch?v=bhIZ6z8b_Yg&t=34s), estudei a mão acima da cabeça de 33,80 a 34,55 s, a descida de 34,80 a 35,55 s, a recuperação baixa de 35,80 a 37,05 s e a sequência de rachaduras e detritos de 38,05 a 39,55 s. A versão do jogador alterna descida, corte lateral, subida e corte alto. O tronco se arma até 48% do preparo e começa a soltar a 65%. A duração do golpe continua sendo a do clipe.

A lâmina usa `coal_heel` e `coal_tip` para desenhar o rastro. Os marcadores de alcance são independentes. O último corte, o carregado e o mergulho acendem a fenda no evento de contato. A normal do piso orienta o desenho. A segunda leva de carvão salta 0,14 s depois. O efeito termina em 0,67 s. Os sons de preparo, corte e impacto vêm da síntese de `tools_src/kilnfall_sounds.py`. Os estudos de terceiros ficam fora do projeto.

## Como conferir as tomadas

A cena `tests/shots/arsenal_review.tscn` filma com a câmera do estúdio e salva os JPEGs antes da montagem. No Kaggle, passar `arsenal_review` ao modo `film` de `tools_src/kaggle_film.sh`, com GPU, limite de tempo, 1920x1080 e 30 quadros por segundo. Cada linha `RANGE` do log traz o primeiro quadro e o limite exclusivo da tomada. O relógio de `CUE` conta em sessenta avos de segundo. Na comparação, usar a mesma cena nos dois commits.

| Opção | O que conferir |
| --- | --- |
| `--only-capes` | Quatro movimentos por personagem nas tomadas 0 a 11, frente e distância de luta nas 12 a 17, heroína nas 18 e 19 |
| `--roll` | Costas e barra nos dois corpos durante a cambalhota |
| `--only-gear` | Ferro e Tidewake, ou a lança comum com `--old` |
| `--only-gear --coalward` | Couro e machado. O mesmo identificador seleciona o desenho da versão carregada |
| `--indices=2,3,4,20` | Sequência, carregado, mergulho e acerto em alvo |
| `--indices=10,11,12,13,14,15,16,17,18,19` | Frente e costas dos dois corpos, cabeça, arma, distância de luta e vistas com arma equipada |
| `--out=PASTA` | Destino dos JPEGs. Por padrão usa `/tmp/astra_stills` |

Para repetir os testes de contato, dar ao nó do lutador o nome `UnarmedFighter` da cena do jogador. A arma procura esse filho ao entrar na mão. Sem ele, um teste de cancelamento dá falso positivo porque o emissor nunca foi instalado. Conferir também o caso positivo, a duração da fenda e o sumiço depois da troca.
