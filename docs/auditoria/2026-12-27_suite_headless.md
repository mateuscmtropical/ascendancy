# Suíte CPU da main de 27/12/2026

Base: `5f2333ad5a889173b7a28a9d72812e79be0bcf6c`. Godot `4.7.2.stable.official.ed1daf0bf`, GUT 9.7.1, Linux, renderer e áudio dummy. O projeto foi importado antes de executar os testes. Os 439 arquivos `tests/unit/test_*.gd` são executados sem filtros de caso, um processo por arquivo, com diretórios de dados de usuário independentes. A suíte ainda está em andamento neste checkpoint; ele **não** afirma que está verde.

Doze trilhas foram substituídas só no checkout de teste por silêncio local (um segundo de Ogg Vorbis, com os mesmos caminhos e parâmetros de importação). O áudio original e a duração das músicas não foram verificados. Nenhuma trilha ou substituição é distribuída neste ramo. Não houve GPU, avaliação visual, medida de FPS ou de VRAM.

## Escudo e esquiva contra cinco slimes

Comando de uma luta: `godot --headless --audio-driver Dummy --fixed-fps 60 --path . res://tests/shots/creature_fight.tscn -- --creature=slime --tactic=guard --pack=5 --seed=4000`.

As seis sementes oficiais (1000–6000, passo 1000) vencem na base; as perdas arredondadas são 30%, 30%, 62%, **8%**, 44% e 47%. A asserção que falha exige que **cada** vitória custe mais de 15%. Identificar variabilidade não autoriza trocar a semente ou reduzir a meta.

Na 4000 a main anterior ao #293 (`3b548e57`) sofreu dez contatos: sete bloqueios e três fora do ângulo da guarda; 45,184/200 de vida perdida (22,592%), cinco derrotados em 6,35 s. Na base atual houve nove tentativas de contato: uma ficou fora do alcance e as outras oito encontraram o escudo pressionado, ativo e virado para o agressor. Foram bloqueios comuns, não aparos perfeitos nem esquivas. Somaram 15,616/200 (7,808%) em 7 s. O primeiro corte do jogador atingiu cinco slimes agrupados, o segundo atingiu três. Instrumentar as cenas localmente reproduziu os placares sem mudar os resultados. Nenhum limiar de teste, semente, dano, alcance ou defesa foi modificado.

## Tipografia

A base reproduziu `test_level_point_rows::test_the_label_fits_the_plan_up_to_the_top`: texto “99 → 100” com 164 px para uma coluna de 112 px. Investigação e reteste em andamento.
